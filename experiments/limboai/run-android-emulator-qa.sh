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
sleep 2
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
