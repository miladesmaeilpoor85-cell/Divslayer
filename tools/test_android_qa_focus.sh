#!/usr/bin/env bash
# Deterministic regression of the QA focus guard, with no Android device access.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
focus_script="${1:-$repo/.github/scripts/android-qa-touch-emulator.sh}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p bin build/android
cat > bin/adb <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$CALLS"
case "$*" in
  'get-serialno') printf '%s\n' "${MOCK_SERIAL:-emulator-5554}" ;;
  'shell dumpsys window')
    case "$CASE" in
      normal) label='com.example.divslayer.qa/com.godot.game.GodotAppLauncher' ;;
      launcher)
        if [[ -f "$RECOVERED" ]]; then
          label='com.example.divslayer.qa/com.godot.game.GodotAppLauncher'
        else
          label='Application Not Responding: com.google.android.apps.nexuslauncher'
        fi ;;
      system) label='com.android.systemui/VolumeDialog' ;;
      game_anr) label='Application Not Responding: com.example.divslayer.qa' ;;
      stale) label='com.example.divslayer.qa/com.godot.game.GodotAppLauncher' ;;
    esac
    printf '  mCurrentFocus=Window{d00d u0 %s}\n' "$label"
    # This falsely looked like focus under the old guard, for every scenario.
    echo '  mFocusedApp=ActivityRecord{cafe u0 com.example.divslayer.qa/com.godot.game.GodotAppLauncher t8}'
    ;;
  'shell dumpsys activity activities')
    if [[ "$CASE" == stale ]]; then
      echo '  topResumedActivity=ActivityRecord{cafe u0 com.android.systemui/Elsewhere t7}'
    else
      echo '  topResumedActivity=ActivityRecord{cafe u0 com.example.divslayer.qa/com.godot.game.GodotAppLauncher t8}'
    fi ;;
  'shell am force-stop com.google.android.apps.nexuslauncher')
    [[ "${ANDROID_SERIAL:-}" == emulator-5554 ]]
    touch "$RECOVERED"
    ;;
  'shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.example.divslayer.qa')
    [[ "${ANDROID_SERIAL:-}" == emulator-5554 ]]
    ;;
  *) exit 99 ;;
esac
ADB
printf '#!/usr/bin/env bash\nexit 0\n' > bin/sleep
chmod +x bin/adb bin/sleep
export PATH="$tmp/bin:$PATH" CALLS="$tmp/calls" RECOVERED="$tmp/recovered"
# shellcheck source=/dev/null
source "$focus_script"
# Make recovery eligibility deterministic; this runner exclusively uses the fake ADB above.
unset ANDROID_SERIAL MOCK_SERIAL
export GITHUB_ACTIONS=true

failures=0
expect() {
  local scenario="$1" allow="$2" expected="$3" recoveries="$4" status=ok stop_count launch_count
  export CASE="$scenario"
  rm -f "$RECOVERED"
  : > "$CALLS"
  assert_game_window "$allow" > "$tmp/output" 2>&1 || status=blocked
  stop_count="$(grep -c '^shell am force-stop' "$CALLS" || true)"
  launch_count="$(grep -c '^shell am start -W' "$CALLS" || true)"
  if [[ "$status" == "$expected" && "$stop_count" == "$recoveries" && "$launch_count" == "$recoveries" ]]; then
    printf 'PASS %s/%s returned %s recovery=%s\n' "$scenario" "$allow" "$status" "$recoveries"
  else
    printf 'FAIL %s/%s returned %s (wanted %s) stop=%s launch=%s\n' "$scenario" "$allow" "$status" "$expected" "$stop_count" "$launch_count"
    failures=$((failures+1))
  fi
}
expect normal yes ok 0
expect launcher yes ok 1
expect launcher no blocked 0
expect system yes blocked 0
expect game_anr yes blocked 0
expect stale yes blocked 0
export MOCK_SERIAL=physical-device
expect launcher yes blocked 0
unset MOCK_SERIAL GITHUB_ACTIONS
expect launcher yes blocked 0
test "$failures" -eq 0
