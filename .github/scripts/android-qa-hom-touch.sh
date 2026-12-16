#!/usr/bin/env bash
# Hom review: real Android touchscreen swipe on a disposable .qa emulator only.
set -euo pipefail
if [[ "${1:-}" == --ci-observe ]]; then
  [[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == Linux ]]
  out=build/android/hom-swipe
  mkdir -p "$out"
  result=UNVERIFIED
  if [[ -z "${DIVSLAYER_HOM_FIXTURE_DIR:-}" ]]; then
    echo "Hom fixture was unavailable; swipe was not attempted." | tee "$out/run.txt"
  elif serial=$(timeout 10s adb get-serialno | tr -d '\r'); then
    if DIVSLAYER_DISPOSABLE_QA=1 bash "$0" "$serial" "$DIVSLAYER_HOM_FIXTURE_DIR" "$out" .github/scripts/android-qa-image.py 2>&1 | tee "$out/run.txt" \
      && grep -Fxq 'DIVSLAYER_ANDROID_HOM_SWIPE_PASS' "$out/run.txt"; then
      result=PASS
    fi
  else
    echo "No reachable Android emulator; swipe was not attempted." | tee "$out/run.txt"
  fi
  printf 'Hom Android swipe: %s\n' "$result" | tee "$out/result.txt"
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then cat "$out/result.txt" >> "$GITHUB_STEP_SUMMARY"; fi
  if [[ "$result" != PASS ]]; then echo "::warning::Hom swipe is unverified. Review the separate evidence artifact."; fi
  exit 0
fi
[[ "${DIVSLAYER_DISPOSABLE_QA:-}" == 1 ]] || { echo "Refusing: not explicitly an isolated QA emulator" >&2; exit 2; }
serial=${1:?emulator serial}; fixture=${2:?generated fixture directory}
out=${3:?output directory}; image_reader=${4:?path to existing android-qa-image.py}
[[ "$serial" =~ ^emulator-[0-9]+$ ]]
dir="$(cd "$(dirname "$0")" && pwd)"
package=com.example.divslayer.qa
test -s "$fixture/save.json"; test -s "$fixture/settings.json"; test -s "$image_reader"
adbqa() { timeout 25s adb -s "$serial" "$@"; }
[[ "$(adbqa shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]]
[[ "$(adbqa shell getprop sys.boot_completed | tr -d '\r')" == 1 ]]
adbqa shell pm path "$package" | grep -q '^package:'
adbqa shell -T "run-as $package id" | grep -q '^uid='
mkdir -p "$out"
# Limit all writes to the known debuggable package on this isolated emulator.
adbqa shell am force-stop "$package"
adbqa shell pm clear "$package" | tr -d '\r' | grep -Fx Success
adbqa shell -T "run-as $package sh -c 'mkdir -p files && test ! -e files/save.json && test ! -e files/save.json.bak'"
for file in save.json settings.json; do
  adbqa shell -T "run-as $package sh -c 'cat > files/$file'" < "$fixture/$file"
  adbqa exec-out run-as "$package" cat "files/$file" | cmp "$fixture/$file" -
done
adbqa shell monkey -p "$package" 1
has_focus() {
  local focus
  focus="$(adbqa shell dumpsys window | grep -E 'mCurrentFocus=' | head -1)"
  [[ "$focus" == *"$package/"* ]]
}
shot() {
  has_focus
  adbqa exec-out screencap -p > "$out/$1.png"
  test -s "$out/$1.png"
}
ready=0
for unused in {1..9}; do
  if shot title && python3 "$image_reader" continue "$out/title.png"; then
    ready=1
    break
  fi
  sleep 2
done
[[ "$ready" == 1 ]] || { echo "QA Continue screen was not found" >&2; exit 1; }
read -r w h < <(python3 "$image_reader" size "$out/title.png")
(( w * 9 >= 19 * h ))
has_focus
adbqa shell input touchscreen tap "$((w*760/1000))" "$((h*605/1000))"
sleep 2
has_focus
adbqa shell input touchscreen tap "$((w*689/1000))" "$((h*483/1000))"
sleep 1
shot before-swipe
# A validated phase guard prevents falsely interpreting a swipe on a wrong screen.
python3 "$dir/verify_hom_swipe.py" --png-reader "$image_reader" --before-only "$out/before-swipe.png"
has_focus
adbqa shell input touchscreen swipe "$((w*500/1000))" "$((h*463/1000))" "$((w*500/1000))" "$((h*237/1000))" 400
sleep 1
shot after-swipe
python3 "$dir/verify_hom_swipe.py" --png-reader "$image_reader" "$out/before-swipe.png" "$out/after-swipe.png"
adbqa logcat -d -v time > "$out/logcat.txt"
! grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:' "$out/logcat.txt"
echo DIVSLAYER_ANDROID_HOM_SWIPE_PASS
