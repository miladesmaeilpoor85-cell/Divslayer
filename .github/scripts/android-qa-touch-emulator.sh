#!/usr/bin/env bash
# Full Android QA with one bounded touch on the title-screen New Game button.
# The emulator-runner shell is sh; it must invoke this file through bash.
set -euo pipefail

capture_diagnostics() {
  timeout 20s adb logcat -d -v time > build/android/emulator-logcat.txt 2>&1 || true
  timeout 20s adb shell dumpsys activity activities > build/android/emulator-activity.txt 2>&1 || true
  timeout 20s adb shell dumpsys window > build/android/emulator-window.txt 2>&1 || true
}
wait_for_adb() {
  local attempt state boot_completed
  for attempt in $(seq 1 90); do
    if (( attempt == 1 || attempt % 15 == 0 )); then
      adb start-server >/dev/null 2>&1 || true
      adb reconnect offline >/dev/null 2>&1 || true
    fi
    state="$(timeout 10s adb get-state 2>/dev/null | tr -d '\r' || true)"
    if [[ "$state" == "device" ]]; then
      boot_completed="$(timeout 15s adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
      if [[ "$boot_completed" == "1" ]]; then
        return 0
      fi
    fi
    sleep 2
  done
  echo "::error::Android emulator ADB did not become ready within 180 seconds."
  adb devices -l || true
  return 1
}

assert_game_window() {
  local allow_recovery="${1:-no}" recovered=no attempt activity_dump window_dump focus
  for attempt in 1 2 3 4 5 6; do
    # mFocusedApp can already say Divslayer while an ANR dialog owns the input.
    # Require the actual focused window, not the nominal focused app.
    window_dump="$(timeout 10s adb shell dumpsys window 2>/dev/null || true)"
    focus="$(awk '/^[[:space:]]*mCurrentFocus=/{print; exit}' <<< "$window_dump" | tr -d '\r')"
    printf '%s\n' "$window_dump" > build/android/emulator-window.txt
    if [[ "$focus" == *'mCurrentFocus=Window{'* && "$focus" == *' com.example.divslayer.qa/'* \
          && "$focus" != *'Application Not Responding'* ]]; then
      timeout 10s adb shell dumpsys activity activities > build/android/emulator-activity.txt 2>&1 || true
      activity_dump="$(grep -E 'topResumedActivity|ResumedActivity' build/android/emulator-activity.txt | grep -F 'com.example.divslayer.qa/' || true)"
      if [[ -n "$activity_dump" ]]; then
        printf '%s\n' "$activity_dump" "$focus"
        return 0
      fi
    elif [[ "$allow_recovery" == yes && "$recovered" == no \
           && "$focus" == *'Application Not Responding: com.google.android.apps.nexuslauncher}' ]]; then
      recovered=yes
      echo "::warning::Pixel Launcher ANR owns the test emulator window; restarting the QA activity once."
      timeout 15s adb shell am force-stop com.google.android.apps.nexuslauncher || true
      timeout 25s adb shell monkey -p com.example.divslayer.qa 1 || true
    fi
    if (( attempt < 6 )); then sleep 2; fi
  done
  echo "::error::Divslayer does not own the active Android window; input will not be sent."
  printf '%s\n' "$window_dump" | grep -Ei 'mCurrentFocus|mFocusedApp|Application Not Responding|ANR' || true
  return 1
}

# Read an already-recorded frame, not a new screenshot. Transfer trouble
# must never replay the Dodge tap or change the original sampling times.
pull_dodge_frame() {
  local validator="$1" remote="$2" out="$3" width="$4" height="$5"
  local partial="$out.partial" attempt
  rm -f -- "$out" "$partial"
  for attempt in 1 2 3; do
    if timeout 20s adb pull "$remote" "$partial" && [[ -s "$partial" ]] \
        && python3 "$validator" validate-frame "$partial" "$width" "$height"; then
      mv -- "$partial" "$out"
      return 0
    fi
    echo "Dodge frame ${remote##*/} transfer $attempt/3 was missing or invalid; not replaying input." >&2
    rm -f -- "$partial"
    if (( attempt < 3 )); then sleep 1; fi
  done
  return 1
}

capture_dodge_sequence() {
  local validator="$1" x="$2" y="$3" width="$4" height="$5"
  local scratch remote steps='' n=0 delay out status i
  for i in 1 2 3 4 5 6 7; do
    out="build/android/emulator-matriarch-dodge-$i.png"
    rm -f -- "$out" "$out.partial" || return 1
  done
  scratch="$(mktemp -d /tmp/divslayer-dodge.XXXXXXXX)" || return 1
  remote="/data/local/tmp/${scratch##*/}"
  rmdir -- "$scratch" || return 1
  # The host-created name is safe to interpolate into a remote shell and
  # mkdir (not mkdir -p) ensures no files from a previous touch can be read.
  [[ "$remote" =~ ^/data/local/tmp/divslayer-dodge\.[A-Za-z0-9]+$ ]] || return 1
  timeout 15s adb shell -T "mkdir $remote" || return 1
  for delay in 0.12 0.20 0.35 0.60 1.10 2.40 3.00; do
    n=$((n + 1))
    steps+=" && sleep $delay && screencap -p $remote/frame-$n.png && test -s $remote/frame-$n.png"
  done
  if timeout 45s adb shell -T "input tap $x $y$steps"; then
    :
  else
    status=$?
    echo "Dodge sequence did not finish writing seven frames on the emulator (exit $status)." >&2
    return "$status"
  fi
  for n in 1 2 3 4 5 6 7; do
    out="build/android/emulator-matriarch-dodge-$n.png"
    pull_dodge_frame "$validator" "$remote/frame-$n.png" "$out" "$width" "$height" || return 1
  done
}

# Allow the helpers to be sourced by local regression tests without running QA.
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then return 0; fi

mkdir -p build/android
set -E
trap 'printf "DIVSLAYER_ANDROID_COMMAND_FAILED rc=%s line=%s\n" "$?" "$LINENO" >&2' ERR
trap capture_diagnostics EXIT

echo "Installing Divslayer QA APK"
wait_for_adb
adb shell settings put secure immersive_mode_confirmations confirmed || true
adb logcat -c
timeout 240s adb install -r build/android/Divslayer-QA.apk
adb shell pm path com.example.divslayer.qa | grep -F 'package:'

launcher="$(timeout 30s adb shell cmd package resolve-activity --brief --user 0 -a android.intent.action.MAIN -c android.intent.category.LAUNCHER com.example.divslayer.qa | tr -d '\r')"
printf '%s\n' "$launcher" | grep -F 'com.example.divslayer.qa/'

timeout 60s adb shell monkey -p com.example.divslayer.qa 1
# The title scene builds the procedural Zabol village behind the menu.
sleep 45
wait_for_adb

timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error before touch."
  exit 1
fi
grep -F 'Godot Engine v4.7.2.stable.official' build/android/emulator-logcat.txt
grep -F 'OpenGL API OpenGL ES' build/android/emulator-logcat.txt
app_pid="$(timeout 20s adb shell pidof com.example.divslayer.qa 2>/dev/null | tr -d '\r' || true)"
test -n "$app_pid"
echo "Divslayer process is alive before touch: $app_pid"
assert_game_window yes

# Save the actual title menu before sending input.
timeout 30s adb shell screencap -p /sdcard/divslayer-qa-title-menu.png
timeout 30s adb pull /sdcard/divslayer-qa-title-menu.png build/android/emulator-title-menu.png
test -s build/android/emulator-title-menu.png

read -r screen_width screen_height < <(python3 - <<'PY'
from pathlib import Path
import struct
data = Path("build/android/emulator-title-menu.png").read_bytes()
if data[:8] != b"\x89PNG\r\n\x1a\n":
    raise SystemExit("The Android title-menu capture is not a PNG image.")
width, height = struct.unpack(">II", data[16:24])
print(width, height)
PY
)
test "$screen_width" -gt 0
test "$screen_height" -gt 0

# Verified from the captured title menu: New Game button is at ~76% width,
# ~68.5% height. (Previous 54.1% Y coordinate landed above the button.)
tap_x=$((screen_width * 767 / 1000))
tap_y=$((screen_height * 685 / 1000))
# Recheck after the screenshot: a dialog may have taken focus in the interim.
assert_game_window
echo "Sending Android ADB touch to New Game at ${tap_x},${tap_y} on ${screen_width}x${screen_height}"
timeout 15s adb shell input tap "$tap_x" "$tap_y"
sleep 8
wait_for_adb

timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error after the touch event."
  exit 1
fi
app_pid="$(timeout 20s adb shell pidof com.example.divslayer.qa 2>/dev/null | tr -d '\r' || true)"
test -n "$app_pid"
assert_game_window

timeout 30s adb shell screencap -p /sdcard/divslayer-qa-after-touch.png
timeout 30s adb pull /sdcard/divslayer-qa-after-touch.png build/android/emulator-launch.png
test -s build/android/emulator-launch.png

# Assert the tap advanced from the title menu to the class-selection screen.
# The class-selection "Start Adventure" button is a large gold control at 20–44%
# screen width and 63–78% screen height; this region is empty on the title menu.
python3 .github/scripts/android-qa-image.py class-select build/android/emulator-title-menu.png build/android/emulator-launch.png

sha256sum build/android/emulator-title-menu.png build/android/emulator-launch.png | tee build/android/screenshot-sha256.txt
echo "DIVSLAYER_ANDROID_TOUCH_INPUT_SENT"
echo 'Divslayer launched, accepted an Android ADB touch event, and remained the focused Android app.'

# Separate encounter check: only the freshly installed .qa copy on the CI emulator.
# Production gameplay and player saves are not involved.
fixture=${DIVSLAYER_ANDROID_FIXTURE_DIR:?set by the Android QA workflow}
package=com.example.divslayer.qa
img=.github/scripts/android-qa-image.py
test "${GITHUB_ACTIONS:-}" = true
test -s "$fixture/save.json"
test -s "$fixture/settings.json"
serial="$(timeout 10s adb get-serialno | tr -d '\r')"
case "$serial" in
  emulator-*) ;;
  *) echo "::error::Checkpoint injection is limited to the disposable CI emulator."; exit 1 ;;
esac
wait_for_adb
timeout 15s adb shell am force-stop "$package"
timeout 20s adb shell -T "run-as $package sh -c 'mkdir -p files && test ! -e files/save.json && test ! -e files/save.json.bak'"
for file in save.json settings.json; do
  timeout 20s adb shell -T "run-as $package sh -c 'cat > files/$file'" < "$fixture/$file"
  timeout 20s adb exec-out run-as "$package" cat "files/$file" | cmp "$fixture/$file" -
done
echo "DIVSLAYER_ANDROID_SYNTHETIC_CHECKPOINT_INSTALLED"

timeout 25s adb shell monkey -p "$package" 1
sleep 14
wait_for_adb
assert_game_window yes

capture_checkpoint_frame() {
  local name="$1"
  timeout 30s adb exec-out screencap -p > "build/android/$name.png"
  test -s "build/android/$name.png"
}
title_checkpoint=build/android/emulator-checkpoint-title.png
boss_checkpoint=build/android/emulator-matriarch-encounter.png
checkpoint_ready=false
for attempt in 1 2 3 4 5; do
  capture_checkpoint_frame emulator-checkpoint-title
  if python3 "$img" continue "$title_checkpoint"; then
    checkpoint_ready=true
    break
  fi
  sleep 2
done
if [[ "$checkpoint_ready" != true ]]; then
  echo "::error::The disposable QA save did not produce the expected Continue button."
  exit 1
fi

read -r checkpoint_width checkpoint_height < <(python3 "$img" size "$title_checkpoint")
assert_game_window
echo "Sending Android ADB touch to Continue on the synthetic Shadowfen checkpoint."
timeout 15s adb shell input tap "$((checkpoint_width * 760 / 1000))" "$((checkpoint_height * 605 / 1000))"

# The encounter's title card can briefly cover the live HUD. Try bounded
# captures, and require a positive change relative to the Continue screen.
sleep 5
visible=false
for attempt in 1 2 3 4 5 6; do
  capture_checkpoint_frame emulator-matriarch-encounter
  if python3 "$img" boss "$title_checkpoint" "$boss_checkpoint"; then
    visible=true
    break
  fi
  sleep 1
done
if [[ "$visible" != true ]]; then
  echo "::error::Continue did not reach a visible live boss HUD on the checkpoint."
  exit 1
fi
assert_game_window
timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error during the checkpoint."
  exit 1
fi
sha256sum "$title_checkpoint" "$boss_checkpoint" >> build/android/screenshot-sha256.txt
echo "DIVSLAYER_ANDROID_MATRIARCH_CONTINUE_PASS"

# Touch once and sample the response at increasing times on the device.
# A slow rendering frame may miss the first two samples. Require a later
# recovery in the same captured sequence, without a second touch.
read -r battle_width battle_height < <(python3 "$img" size "$boss_checkpoint")
assert_game_window
dodge_x=$((battle_width * 806 / 1000))
dodge_y=$((battle_height * 890 / 1000))
echo "Sending Android ADB touch to Dodge at ${dodge_x},${dodge_y}."
capture_dodge_sequence "$img" "$dodge_x" "$dodge_y" "$battle_width" "$battle_height"
frames=()
for n in 1 2 3 4 5 6 7; do
  frames+=("build/android/emulator-matriarch-dodge-$n.png")
done
assert_game_window
python3 "$img" boss "$title_checkpoint" "${frames[6]}"
python3 "$img" roll "$boss_checkpoint" "${frames[@]}"
sha256sum "${frames[@]}" >> build/android/screenshot-sha256.txt

# A separate save and independent Continue tap after the Shadowfen gates.
# Use the same already-verified disposable .qa emulator; never reset a user's app.
rostam_fixture=${DIVSLAYER_ROSTAM_FIXTURE_DIR:?set by the Android QA workflow}
test -s "$rostam_fixture/save.json"
test -s "$rostam_fixture/settings.json"
[[ "$serial" =~ ^emulator-[0-9]+$ ]]
[[ "$(timeout 10s adb get-serialno | tr -d '\r')" == "$serial" ]]
wait_for_adb
timeout 15s adb shell am force-stop "$package"
timeout 20s adb shell pm clear "$package" | tr -d '\r' | grep -Fx Success
timeout 20s adb shell -T "run-as $package sh -c 'mkdir -p files && test ! -e files/save.json && test ! -e files/save.json.bak'"
for file in save.json settings.json; do
  timeout 20s adb shell -T "run-as $package sh -c 'cat > files/$file'" < "$rostam_fixture/$file"
  timeout 20s adb exec-out run-as "$package" cat "files/$file" | cmp "$rostam_fixture/$file" -
done
timeout 25s adb shell monkey -p "$package" 1
sleep 12
wait_for_adb
assert_game_window yes
rostam_title=build/android/emulator-rostam-title.png
rostam_ready=false
for attempt in 1 2 3 4 5; do
  capture_checkpoint_frame emulator-rostam-title
  if python3 "$img" continue "$rostam_title"; then
    rostam_ready=true
    break
  fi
  sleep 2
done
if [[ "$rostam_ready" != true ]]; then
  echo '::error::The disposable Rostam fixture did not produce the expected Continue button.'
  exit 1
fi
read -r rostam_width rostam_height < <(python3 "$img" size "$rostam_title")
assert_game_window
timeout 15s adb shell input tap "$((rostam_width * 760 / 1000))" "$((rostam_height * 605 / 1000))"
sleep 2
rostam_visible=false
for attempt in {1..10}; do
  capture_checkpoint_frame "emulator-rostam-lane-$attempt"
  if python3 "$img" rostam-lane "build/android/emulator-rostam-lane-$attempt.png"; then
    rostam_visible=true
    break
  fi
  sleep 0.23
done
if [[ "$rostam_visible" != true ]]; then
  echo '::error::Continue did not reveal the resumed charge lane in Rostam’s yard.'
  exit 1
fi
assert_game_window
timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo '::error::Android runtime reported a fatal or Godot script error during Rostam’s checkpoint.'
  exit 1
fi
sha256sum "$rostam_title" build/android/emulator-rostam-lane-*.png >> build/android/screenshot-sha256.txt
echo 'DIVSLAYER_ANDROID_ROSTAM_CONTINUE_LANE_PASS'
