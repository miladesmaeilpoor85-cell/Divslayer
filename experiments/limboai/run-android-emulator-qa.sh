#!/usr/bin/env bash
set -euo pipefail

output_dir="${1:?diagnostic output directory is required}"
apk="${2:?APK path is required}"

mkdir -p "$output_dir"
test -w "$output_dir"
test -r "$apk"
test -s "$apk"
ls -l "$apk"

capture_emulator_diagnostics() {
  local result=$?
  set +e
  printf 'EMULATOR_SCRIPT_EXIT=%s\\n' "$result" > "$output_dir/emulator-exit.txt"
  timeout 20s adb devices -l > "$output_dir/adb-devices.txt" 2>&1
  timeout 20s adb shell dumpsys activity activities > "$output_dir/activity-activities.txt" 2>&1
  timeout 20s adb shell dumpsys window windows > "$output_dir/window-windows.txt" 2>&1
  timeout 20s adb shell pidof com.example.divslayer.limboaiqa > "$output_dir/app-pid.txt" 2>&1
  timeout 20s adb logcat -d -v time > "$output_dir/emulator-logcat.txt" 2>&1
  timeout 20s adb shell screencap -p /sdcard/limboai-qa.png >/dev/null 2>&1
  timeout 20s adb pull /sdcard/limboai-qa.png "$output_dir/emulator-limboai.png" >/dev/null 2>&1
}
trap capture_emulator_diagnostics EXIT

adb start-server
timeout 120s adb wait-for-device
booted=0
for attempt in $(seq 1 180); do
  boot_state="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\\r' || true)"
  if [ "$boot_state" = "1" ]; then
    booted=1
    break
  fi
  sleep 2
done
if [ "$booted" -ne 1 ]; then
  adb devices -l || true
  echo "Android emulator did not finish booting." >&2
  exit 1
fi

adb logcat -c
timeout 240s adb install -r "$apk"
adb shell pm path com.example.divslayer.limboaiqa | grep -F 'package:'

# Android 15/16 can show a system "Viewing full screen" confirmation
# the first time an immersive application launches. Suppress it and also
# dismiss the Pixel 6 landscape confirmation dialog defensively.
adb shell settings put secure immersive_mode_confirmations confirmed || true
timeout 30s adb shell monkey -p com.example.divslayer.limboaiqa 1

# Wait for Godot's actual Activity window before sending the first touch.
# On the Pixel 6 profile, native startup can take >6 seconds; a fixed 2-second
# delay sends the tap to the splash screen before Android draws its modal.
foreground=0
for attempt in $(seq 1 30); do
  focus="$(adb shell dumpsys window 2>/dev/null | tr -d '\\r' | grep -E 'mCurrentFocus=.*com\\.example\\.divslayer\\.limboaiqa' || true)"
  if [ -n "$focus" ]; then
    foreground=1
    printf '%s\\n' "$focus" | tee "$output_dir/app-window-focus.txt"
    break
  fi
  sleep 1
done
if [ "$foreground" -ne 1 ]; then
  echo "Godot activity never became the focused window." >&2
  adb shell dumpsys activity activities >&2 || true
  exit 1
fi
sleep 4
# Dismiss Android's first-run immersive-mode confirmation after it is visible.
# Use both the positive-button location and Enter as independent fallbacks.
timeout 15s adb shell input tap 1960 460 >/dev/null 2>&1 || true
sleep 1
timeout 15s adb shell input keyevent 66 >/dev/null 2>&1 || true
sleep 1
timeout 15s adb shell input tap 1960 460 >/dev/null 2>&1 || true
sleep 10
timeout 30s adb logcat -d -v time > "$output_dir/emulator-logcat.txt"
grep -F "LIMBOAI_SMOKE_PASS" "$output_dir/emulator-logcat.txt"
if grep -E "FATAL EXCEPTION|Fatal signal|SIGSEGV|LIMBOAI_SMOKE_FAIL|SCRIPT ERROR:|Parse Error:|Failed to load GDExtension" "$output_dir/emulator-logcat.txt"; then
  echo "LimboAI Android runtime reported a fatal or extension-load error." >&2
  exit 1
fi
timeout 30s adb shell screencap -p /sdcard/limboai-qa.png
timeout 30s adb pull /sdcard/limboai-qa.png "$output_dir/emulator-limboai.png"
test -s "$output_dir/emulator-limboai.png"
