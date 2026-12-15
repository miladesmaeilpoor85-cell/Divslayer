#!/usr/bin/env bash
# Deterministically check the workflow recovery entry point without a device.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/scripts"
cp "$repo/.github/scripts/android-qa-touch-with-recovery.sh" "$tmp/scripts/"
cat > "$tmp/scripts/android-qa-touch-emulator.sh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
n=$(wc -l < "$CALLS")
if grep -q '^run$' "$CALLS"; then
  test -n "${ANDROID_SERIAL:-}"
  test -f reset-complete
  test -f build/android/transport-first-evidence/emulator-title-menu.png
  test ! -e build/android/emulator-title-menu.png
  echo run >> "$CALLS"
  if [[ "$CASE" == retry_fails ]]; then
    echo 'error: device offline' >&2
    exit 255
  fi
  printf 'fresh\n' > build/android/emulator-title-menu.png
  printf 'CLASS_SELECT_PASS\nCONTINUE_PASS\nDODGE_PASS\n'
  exit 0
fi
test "$n" -eq 0
echo run >> "$CALLS"
printf 'partial\n' > build/android/emulator-title-menu.png
case "$CASE" in
  normal) printf 'CLASS_SELECT_PASS\nCONTINUE_PASS\nDODGE_PASS\n'; exit 0 ;;
  offline|permanent|retry_fails|physical|nonci|bad_clear)
    echo 'error: device offline' >&2; exit 255 ;;
  offline_state|unknown) exit 255 ;;
  visual) echo 'Touch did not reveal the class-selection Start Adventure button.' >&2; exit 1 ;;
  runtime) echo 'SCRIPT ERROR: mock game error' >&2; echo 'error: device offline' >&2; exit 1 ;;
esac
exit 9
STUB
cat > "$tmp/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$CALLS"
case "$*" in
  get-state)
    if [[ ! -f reconnected && ( "$CASE" == offline_state || "$CASE" == visual ) ]]; then
      echo 'error: device offline' >&2; exit 1
    fi
    echo device ;;
  'reconnect offline') touch reconnected ;;
  wait-for-device) [[ "$CASE" != permanent ]] ;;
  get-serialno)
    if [[ "$CASE" == physical ]]; then echo PHYSICAL-PHONE; else echo emulator-5554; fi ;;
  'shell am force-stop com.example.divslayer.qa') test "${ANDROID_SERIAL:-}" = emulator-5554 ;;
  'shell pm clear com.example.divslayer.qa')
    test "${ANDROID_SERIAL:-}" = emulator-5554
    if [[ "$CASE" == bad_clear ]]; then echo Failed; exit 1; fi
    touch reset-complete
    echo Success ;;
  *) exit 99 ;;
esac
ADB
chmod +x "$tmp/bin/adb"
export PATH="$tmp/bin:$PATH"
expect() {
  local scenario="$1" expected="$2" runs="$3" clears="$4" rc=0 seen_runs seen_clears ga=true
  local cwd="$tmp/$scenario"
  mkdir -p "$cwd"
  export CASE="$scenario" CALLS="$cwd/calls"
  : > "$CALLS"
  if [[ "$scenario" == nonci ]]; then ga=false; fi
  (cd "$cwd" && GITHUB_ACTIONS="$ga" bash "$tmp/scripts/android-qa-touch-with-recovery.sh") > "$cwd/out.log" 2>&1 || rc=$?
  seen_runs="$(grep -c '^run$' "$CALLS" || true)"
  seen_clears="$(grep -c '^shell pm clear ' "$CALLS" || true)"
  if [[ "$rc" != "$expected" || "$seen_runs" != "$runs" || "$seen_clears" != "$clears" ]]; then
    printf 'FAIL %s exit=%s attempts=%s resets=%s\n' "$scenario" "$rc" "$seen_runs" "$seen_clears"
    cat "$cwd/out.log" "$CALLS"
    return 1
  fi
  if [[ "$expected" == 0 ]]; then
    for marker in CLASS_SELECT_PASS CONTINUE_PASS DODGE_PASS; do
      grep -Fxq "$marker" "$cwd/build/android/transport-attempt-$runs.log"
    done
    if [[ "$runs" == 2 ]]; then
      grep -Fxq partial "$cwd/build/android/transport-first-evidence/emulator-title-menu.png"
      grep -Fxq fresh "$cwd/build/android/emulator-title-menu.png"
    fi
  fi
  printf 'PASS %s exit=%s attempts=%s resets=%s\n' "$scenario" "$rc" "$seen_runs" "$seen_clears"
}
expect normal 0 1 0
expect offline 0 2 1
expect offline_state 0 2 1
expect permanent 255 1 0
expect retry_fails 255 2 1
expect physical 255 1 0
expect nonci 255 1 0
expect bad_clear 1 1 1
expect unknown 255 1 0
expect visual 1 1 0
expect runtime 1 1 0
