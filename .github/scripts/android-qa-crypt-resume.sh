#!/usr/bin/env bash
# End-to-end pause/stop/relaunch using the debuggable package on one disposable emulator.
set -euo pipefail
dir="$(cd "$(dirname "$0")" && pwd)"
if [[ "${1:-}" == --ci-observe ]]; then
  [[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == Linux ]]
  out=build/android/crypt-resume
  mkdir -p "$out"
  result=UNVERIFIED
  if [[ -z "${DIVSLAYER_CRYPT_FIXTURE_DIR:-}" ]]; then
    echo "Crypt fixture unavailable; no Android restart was attempted." | tee "$out/run.txt"
  elif serial=$(timeout 10s adb get-serialno | tr -d '\r'); then
    if DIVSLAYER_DISPOSABLE_QA=1 bash "$0" "$serial" "$DIVSLAYER_CRYPT_FIXTURE_DIR" "$out" 2>&1 | tee "$out/run.txt" \
      && grep -Fxq DIVSLAYER_ANDROID_CRYPT_RESUME_PASS "$out/run.txt"; then
      result=PASS
    fi
  else
    echo "No reachable Android QA emulator." | tee "$out/run.txt"
  fi
  printf 'Crypt Android resume: %s\n' "$result" | tee "$out/result.txt"
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then cat "$out/result.txt" >> "$GITHUB_STEP_SUMMARY"; fi
  if [[ "$result" != PASS ]]; then echo "::warning::Crypt resume is unverified. Review the separate evidence artifact."; fi
  exit 0
fi
[[ "${DIVSLAYER_DISPOSABLE_QA:-}" == 1 ]] || { echo "Refusing: not explicitly an isolated QA emulator" >&2; exit 2; }
serial=${1:?emulator serial}; fixture=${2:?generated fixture directory}; out=${3:?output directory}
[[ "$serial" =~ ^emulator-[0-9]+$ ]]
package=com.example.divslayer.qa
img="$dir/android-qa-image.py"
verify="$dir/verify_crypt_resume.py"
adbqa() { timeout 25s adb -s "$serial" "$@"; }
[[ "$(adbqa shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]]
[[ "$(adbqa shell getprop sys.boot_completed | tr -d '\r')" == 1 ]]
adbqa shell pm path "$package" | grep -q '^package:'
adbqa shell -T "run-as $package id" | grep -q '^uid='
test -s "$fixture/save.json"; test -s "$fixture/settings.json"
python3 "$verify" --save "$fixture/save.json" --state initial
mkdir -p "$out"
trap 'status=$?; adbqa logcat -d -v time > "$out/logcat.txt" || true; exit "$status"' EXIT
adbqa logcat -c
adbqa shell am force-stop "$package"
adbqa shell pm clear "$package" | tr -d '\r' | grep -Fx Success
adbqa shell -T "run-as $package sh -c 'mkdir -p files && test ! -e files/save.json && test ! -e files/save.json.bak'"
for file in save.json settings.json; do
  adbqa shell -T "run-as $package sh -c 'cat > files/$file'" < "$fixture/$file"
  adbqa exec-out run-as "$package" cat "files/$file" | cmp "$fixture/$file" -
done
has_focus() {
  local focus
  focus="$(adbqa shell dumpsys window | grep -m1 'mCurrentFocus=')"
  [[ "$focus" == *"$package/"* ]]
}
shot() {
  has_focus
  adbqa exec-out screencap -p > "$out/$1.png"
  test -s "$out/$1.png"
}
start_title() {
  adbqa shell monkey -p "$package" 1
  for unused in {1..30}; do
    if shot "$1" && python3 "$img" continue "$out/$1.png"; then return 0; fi
    sleep 2
  done
  echo "Android Continue screen was not found." >&2
  return 1
}
tap() {
  has_focus
  adbqa shell input touchscreen tap "$((w*$1/1000))" "$((h*$2/1000))"
}
state() {
  adbqa exec-out run-as "$package" cat files/save.json > "$out/$1.json"
  python3 "$verify" --save "$out/$1.json" --state "$1"
}
# A tap during the typewriter only finishes that page. Wait for its
# rendered advance arrow before tapping, then independently verify the save.
await_ready() {
  local name=$1 mode=${2:---ready-image}
  for unused in {1..28}; do
    if shot "$name" && python3 "$verify" "$mode" "$out/$name.png"; then return 0; fi
    sleep 1
  done
  echo "No completed dialogue arrow: $name" >&2
  return 1
}
# The first screencap after a tap may still show the first page's ready
# arrow. Only accept readiness and a changed page from the SAME captured
# frame. Never re-send input while waiting.
await_distinct_ready() {
  local attempt first=$1 name=$2 first_post=0
  local last="$out/$name-last.png" timeline="$out/$name-observations.txt"
  : >"$timeline"
  for attempt in {1..14}; do
    printf 'CRYPT_ANDROID_PAGE_PROBE attempt=%s\n' "$attempt" >>"$timeline"
    if shot "$name-last"; then
      if [[ "$first_post" == 0 ]]; then
        cp "$last" "$out/$name-first-post.png"
        first_post=1
      fi
      if python3 "$verify" --ready-image "$last" >>"$timeline" 2>&1 &&
         python3 "$verify" --distinct-pages "$out/$first.png" "$last" >>"$timeline" 2>&1; then
        cp "$last" "$out/$name.png"
        tail -2 "$timeline"
        return 0
      fi
    else
      echo 'No focused screenshot' >>"$timeline"
    fi
    sleep 1
  done
  cat "$timeline" >&2
  echo 'No ready, distinct second page after one native tap; HOME not sent.' >&2
  return 1
}
await_state() {
  local stage=$1
  for unused in {1..22}; do
    if state "$stage" >"$out/check-$stage.txt" 2>&1; then cat "$out/check-$stage.txt"; return 0; fi
    sleep 1
  done
  cat "$out/check-$stage.txt" >&2
  return 1
}

await_focused_frame() {
  local name=$1
  for unused in {1..30}; do
    if shot "$name"; then return 0; fi
    sleep 1
  done
  echo "No focused frame: $name" >&2
  return 1
}

start_title first-title
read -r w h < <(python3 "$img" size "$out/first-title.png")
(( w * 9 >= 19 * h ))
tap 760 605
sleep 6
await_focused_frame before-inscription
tap 730 550
await_state opened
await_ready first-page
tap 500 830
await_distinct_ready first-page counter-before-restart
pid_before="$(adbqa shell pidof "$package" | tr -d '\r')"
[[ "$pid_before" =~ ^[0-9]+$ ]]
printf "%s\n" "$pid_before" >"$out/pid-before.txt"
adbqa shell input keyevent KEYCODE_HOME
# The game snapshots the current page during application pause, not on
# every Next tap. Wait for the observed persisted second page before stop.
await_state paused
adbqa shell am force-stop "$package"
if adbqa shell pidof "$package" | grep -q '[0-9]'; then echo "Package did not stop"; exit 1; fi
start_title second-title
pid_after="$(adbqa shell pidof "$package" | tr -d '\r')"
[[ "$pid_after" =~ ^[0-9]+$ ]]
printf "%s\n" "$pid_after" >"$out/pid-after.txt"
[[ "$pid_before" != "$pid_after" ]]
tap 760 605
await_ready counter-after-restart --ready-image-resumed
python3 "$verify" "$out/first-page.png" "$out/counter-before-restart.png" "$out/counter-after-restart.png"
state paused
tap 500 830
await_state completed
adbqa logcat -d -v time > "$out/logcat.txt"
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:' "$out/logcat.txt"; then
  echo "Fatal or script error during Android Crypt restart" >&2
  exit 1
fi
echo DIVSLAYER_ANDROID_CRYPT_RESUME_PASS
