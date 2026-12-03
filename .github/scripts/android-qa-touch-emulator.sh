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

# Allow the focus guard to be sourced by the local regression test without using ADB.
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then return 0; fi

mkdir -p build/android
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

# Deliver the touch through Android, at the Dodge control rendered by the
# known QA profile. Take two device-side captures before stamina regeneration.
read -r battle_width battle_height < <(python3 "$img" size "$boss_checkpoint")
assert_game_window
dodge_x=$((battle_width * 806 / 1000))
dodge_y=$((battle_height * 890 / 1000))
echo "Sending Android ADB touch to Dodge at ${dodge_x},${dodge_y}."
timeout 20s adb shell -T "input tap $dodge_x $dodge_y && sleep 0.12 && screencap -p /data/local/tmp/divslayer-dodge-first.png && sleep 0.18 && screencap -p /data/local/tmp/divslayer-dodge-second.png"
sleep 2
capture_checkpoint_frame emulator-matriarch-dodge-recovered
for frame in first second; do
  timeout 20s adb exec-out cat "/data/local/tmp/divslayer-dodge-$frame.png" > "build/android/emulator-matriarch-dodge-$frame.png"
done
assert_game_window
python3 "$img" boss "$title_checkpoint" build/android/emulator-matriarch-dodge-recovered.png
python3 "$img" roll "$boss_checkpoint" build/android/emulator-matriarch-dodge-first.png \
  build/android/emulator-matriarch-dodge-second.png build/android/emulator-matriarch-dodge-recovered.png
sha256sum build/android/emulator-matriarch-dodge-{first,second,recovered}.png >> build/android/screenshot-sha256.txt
