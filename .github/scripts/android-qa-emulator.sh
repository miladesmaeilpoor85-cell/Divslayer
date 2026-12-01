#!/usr/bin/env bash
# Run Android emulator QA under Bash explicitly. The emulator-runner action
# invokes its script through /usr/bin/sh, so keep functions in this file and
# invoke it with "bash ..." from the action's single-line script field.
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
# The first-run Zabol title scene builds its procedural map on a software
# renderer. Allow it to finish and require Godot's own main-loop-start marker;
# a live process plus a splash screenshot is not an accepted launch.
sleep 45
wait_for_adb

main_loop_started=0
for attempt in $(seq 1 24); do
  timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt
  if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
    echo "::error::Android runtime reported a fatal or Godot script error."
    exit 1
  fi
  if grep -F 'OnGodotMainLoopStarted' build/android/emulator-logcat.txt; then
    main_loop_started=1
    break
  fi
  sleep 5
done
if [[ "$main_loop_started" -ne 1 ]]; then
  echo "::error::Godot main loop did not start within 165 seconds after launching Divslayer."
  tail -n 120 build/android/emulator-logcat.txt || true
  exit 1
fi
# Let the title menu finish its first visible frame after the main loop marker.
sleep 5

timeout 30s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error."
  exit 1
fi
grep -F 'Godot Engine v4.7.2.stable.official' build/android/emulator-logcat.txt
grep -F 'OpenGL API OpenGL ES' build/android/emulator-logcat.txt

app_pid=""
for attempt in 1 2 3 4 5; do
  app_pid="$(timeout 20s adb shell pidof com.example.divslayer.qa 2>/dev/null | tr -d '\r' || true)"
  if [[ -n "$app_pid" ]]; then
    break
  fi
  sleep 2
done
test -n "$app_pid"
echo "Divslayer Android process is alive: $app_pid"

timeout 30s adb shell dumpsys activity activities > build/android/emulator-activity.txt
foreground="$(grep -E 'topResumedActivity|ResumedActivity' build/android/emulator-activity.txt | grep -F 'com.example.divslayer.qa/' || true)"
test -n "$foreground"
printf '%s\n' "$foreground"

window_dump="$(timeout 30s adb shell dumpsys window)"
focus_lines="$(printf '%s\n' "$window_dump" | grep -E 'mCurrentFocus=|mFocusedApp=' || true)"
if ! printf '%s\n' "$focus_lines" | grep -Fq 'com.example.divslayer.qa/'; then
  echo "::error::Android global window focus is not Divslayer."
  printf '%s\n' "$window_dump" | grep -Ei 'mCurrentFocus|mFocusedApp|Application Not Responding|ANR' || true
  exit 1
fi
printf '%s\n' "$window_dump" > build/android/emulator-window.txt

if timeout 30s adb shell screencap -p /sdcard/divslayer-qa-launch.png \
  && timeout 30s adb pull /sdcard/divslayer-qa-launch.png build/android/emulator-launch.png \
  && test -s build/android/emulator-launch.png; then
  echo "Captured Android QA launch screenshot."
else
  echo "::warning::Screenshot capture unavailable; app launch and foreground checks passed."
fi

echo 'Divslayer Godot setup completed and the QA app remained in the foreground.'
