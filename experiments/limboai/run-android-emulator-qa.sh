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
  printf 'EMULATOR_SCRIPT_EXIT=%s\n' "$result" > "$output_dir/emulator-exit.txt"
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
  boot_state="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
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

# Android's first-run immersive confirmation is suppressed before launch. The
# Pixel 6 profile is landscape for the game, so rotate before creating the
# Godot Activity; otherwise Android can recreate the Activity mid-initialization.
adb shell settings put secure immersive_mode_confirmations confirmed || true
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 3

timeout 45s adb shell am start -W -n com.example.divslayer.limboaiqa/com.godot.game.GodotAppLauncher
foreground=0
for attempt in $(seq 1 60); do
  focus="$(adb shell dumpsys window 2>/dev/null | tr -d '\r' | grep -E 'mCurrentFocus=.*com\.example\.divslayer\.limboaiqa' || true)"
  pid="$(adb shell pidof com.example.divslayer.limboaiqa 2>/dev/null | tr -d '\r' || true)"
  if [ -n "$focus" ] && [ -n "$pid" ]; then
    foreground=1
    printf '%s\n' "$focus" | tee "$output_dir/app-window-focus.txt"
    printf '%s\n' "$pid" > "$output_dir/app-pid-start.txt"
    break
  fi
  sleep 1
done
if [ "$foreground" -ne 1 ]; then
  echo "Godot activity/process did not remain in the foreground." >&2
  adb shell dumpsys activity activities >&2 || true
  exit 1
fi

# Do not inject arbitrary taps during native startup. With the emulator already
# landscape and the immersive dialog suppressed, observe the exported game loop.
pass=0
for attempt in $(seq 1 60); do
  adb logcat -d -v time > "$output_dir/emulator-logcat.txt"
  if grep -Fq "LIMBOAI_SMOKE_PASS" "$output_dir/emulator-logcat.txt"; then
    pass=1
    break
  fi
  current_pid="$(adb shell pidof com.example.divslayer.limboaiqa 2>/dev/null | tr -d '\r' || true)"
  if [ -z "$current_pid" ]; then
    echo "Godot process exited before the LimboAI runtime assertion." >&2
    break
  fi
  sleep 1
done
test "$pass" -eq 1
grep -F "LIMBOAI_SMOKE_PASS" "$output_dir/emulator-logcat.txt"
if grep -E "FATAL EXCEPTION|Fatal signal|SIGSEGV|LIMBOAI_SMOKE_FAIL|SCRIPT ERROR:|Parse Error:|Failed to load GDExtension" "$output_dir/emulator-logcat.txt"; then
  echo "LimboAI Android runtime reported a fatal or extension-load error." >&2
  exit 1
fi
timeout 30s adb shell screencap -p /sdcard/limboai-qa.png
timeout 30s adb pull /sdcard/limboai-qa.png "$output_dir/emulator-limboai.png"
test -s "$output_dir/emulator-limboai.png"
