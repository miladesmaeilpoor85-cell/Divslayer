#!/usr/bin/env bash
# Full Android QA with one bounded touch on the title-screen New Game button.
# The emulator-runner shell is sh; it must invoke this file through bash.
set -euo pipefail

mkdir -p build/android

capture_diagnostics() {
  timeout 20s adb logcat -d -v time > build/android/emulator-logcat.txt 2>&1 || true
  timeout 20s adb shell dumpsys activity activities > build/android/emulator-activity.txt 2>&1 || true
  timeout 20s adb shell dumpsys window > build/android/emulator-window.txt 2>&1 || true
}
trap capture_diagnostics EXIT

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
  local activity_dump window_dump focus_lines
  timeout 30s adb shell dumpsys activity activities > build/android/emulator-activity.txt
  activity_dump="$(grep -E 'topResumedActivity|ResumedActivity' build/android/emulator-activity.txt | grep -F 'com.example.divslayer.qa/' || true)"
  if [[ -z "$activity_dump" ]]; then
    echo "::error::Divslayer is not the resumed Android activity."
    return 1
  fi
  printf '%s\n' "$activity_dump"

  # Use global dumpsys window: API 35 images omit current focus from "windows".
  window_dump="$(timeout 30s adb shell dumpsys window)"
  focus_lines="$(printf '%s\n' "$window_dump" | grep -E 'mCurrentFocus=|mFocusedApp=' || true)"
  if ! printf '%s\n' "$focus_lines" | grep -Fq 'com.example.divslayer.qa/'; then
    if printf '%s\n' "$window_dump" | grep -Fq 'Application Not Responding' \
       && printf '%s\n' "$window_dump" | grep -Fq 'com.google.android.apps.nexuslauncher'; then
      echo "::warning::Dismissing Pixel Launcher ANR overlay before checking game window focus."
      adb shell input keyevent KEYCODE_BACK || true
      sleep 3
      window_dump="$(timeout 30s adb shell dumpsys window)"
      focus_lines="$(printf '%s\n' "$window_dump" | grep -E 'mCurrentFocus=|mFocusedApp=' || true)"
    fi
  fi
  printf '%s\n' "$focus_lines"
  if ! printf '%s\n' "$focus_lines" | grep -Fq 'com.example.divslayer.qa/'; then
    echo "::error::Android window focus is not Divslayer."
    printf '%s\n' "$window_dump" | grep -Ei 'mCurrentFocus|mFocusedApp|Application Not Responding|ANR' || true
    return 1
  fi
  printf '%s\n' "$window_dump" > build/android/emulator-window.txt
}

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
assert_game_window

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
sha256sum build/android/emulator-title-menu.png build/android/emulator-launch.png | tee build/android/screenshot-sha256.txt
echo "DIVSLAYER_ANDROID_TOUCH_INPUT_SENT"
echo 'Divslayer launched, accepted an Android ADB touch event, and remained the focused Android app.'
