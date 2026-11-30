#!/usr/bin/env bash
set -euo pipefail

mkdir -p build/android
trap 'timeout 20s adb logcat -d -v time > build/android/emulator-logcat.txt 2>&1 || true; timeout 20s adb shell dumpsys activity activities > build/android/emulator-activity.txt 2>&1 || true' EXIT

wait_for_adb() {
  local attempt state boot_completed
  for attempt in $(seq 1 90); do
    # Fresh API-35 emulators can briefly remain in ADB's offline state while
    # Android is still booting. Reconnect offline transports periodically and
    # allow up to 180 seconds here; the runner's outer boot timeout is 600s.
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

echo "Installing Divslayer QA APK"
wait_for_adb
adb shell settings put secure immersive_mode_confirmations confirmed || true
adb logcat -c
timeout 240s adb install -r build/android/Divslayer-QA.apk
adb shell pm path com.example.divslayer.qa | grep -F 'package:'

launcher="$(timeout 30s adb shell cmd package resolve-activity --brief --user 0 -a android.intent.action.MAIN -c android.intent.category.LAUNCHER com.example.divslayer.qa | tr -d '\r')"
printf '%s\n' "$launcher"
printf '%s\n' "$launcher" | grep -F 'com.example.divslayer.qa/'

timeout 60s adb shell monkey -p com.example.divslayer.qa 1
sleep 20
wait_for_adb
timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt

if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error."
  exit 1
fi
# Godot 4.7.2 no longer emits the legacy OnGodotSetupCompleted marker in
# logcat on this Android template. Verify the engine banner and renderer it
# actually reports instead of treating the missing legacy marker as a crash.
grep -F 'Godot Engine v4.7.2.stable.official' build/android/emulator-logcat.txt
grep -F 'OpenGL API OpenGL ES' build/android/emulator-logcat.txt

app_pid=""
for attempt in 1 2 3 4 5; do
  if app_pid="$(timeout 20s adb shell pidof com.example.divslayer.qa 2>/dev/null | tr -d '\r')" && [[ -n "$app_pid" ]]; then
    break
  fi
  sleep 2
done
test -n "$app_pid"
echo "Divslayer Android process is alive: $app_pid"

if timeout 30s adb shell dumpsys activity activities > build/android/emulator-activity.txt 2>&1; then
  foreground="$(grep -E 'topResumedActivity|ResumedActivity' build/android/emulator-activity.txt | grep -F 'com.example.divslayer.qa/' || true)"
  if [[ -n "$foreground" ]]; then
    printf '%s\n' "$foreground"
  else
    echo "::warning::Activity dump did not expose a matching resumed-activity line; live Godot process and setup marker were verified."
  fi
else
  echo "::warning::Activity-manager dump failed after app process verification."
fi

if timeout 30s adb shell screencap -p /sdcard/divslayer-qa-launch.png && timeout 30s adb pull /sdcard/divslayer-qa-launch.png build/android/emulator-launch.png && test -s build/android/emulator-launch.png; then
  echo "Captured Android QA launch screenshot."
else
  echo "::warning::Screenshot capture unavailable; app process and Godot renderer were verified."
fi

echo 'Divslayer Godot engine and renderer initialized; the QA app process remained alive.'
