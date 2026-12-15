#!/usr/bin/env bash
set -euo pipefail
mkdir -p build/android

capture_diagnostics() {
  timeout 20s adb logcat -d -v time > build/android/mage-cast-logcat.txt 2>&1 || true
  timeout 20s adb shell dumpsys activity activities > build/android/mage-cast-activity.txt 2>&1 || true
  timeout 20s adb shell dumpsys window > build/android/mage-cast-window.txt 2>&1 || true
}

logcat_pid=""
cleanup() {
  if [[ -n "$logcat_pid" ]]; then
    kill "$logcat_pid" >/dev/null 2>&1 || true
    wait "$logcat_pid" 2>/dev/null || true
    logcat_pid=""
  fi
  capture_diagnostics
}
trap cleanup EXIT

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
      if [[ "$boot_completed" == "1" ]]; then return 0; fi
    fi
    sleep 2
  done
  echo '::error::Android emulator ADB did not become ready within 180 seconds.'
  adb devices -l || true
  return 1
}

echo 'Installing Mage cast runtime QA APK'
wait_for_adb
adb shell settings put secure immersive_mode_confirmations confirmed || true
adb logcat -c

# Stream only the Godot tags once. Repeatedly dumping the complete Android logcat
# buffer on every poll caused large ADB transfers and missed markers that were
# demonstrably present in the final diagnostic dump.
live_log="build/android/mage-cast-live-logcat.txt"
: > "$live_log"
adb logcat -v time -s godot:I Godot:V AndroidRuntime:E > "$live_log" 2>&1 &
logcat_pid=$!
sleep 1

timeout 240s adb install -r build/android/Divslayer-MageCast-QA.apk
adb shell pm path com.example.divslayer.magecast.qa | grep -F 'package:'
timeout 60s adb shell am start -W -n com.example.divslayer.magecast.qa/com.godot.game.GodotAppLauncher

success=0
for attempt in $(seq 1 90); do
  if grep -Fq 'MAGE_CAST_FRONT_RUNTIME_FAIL' "$live_log"; then
    tail -n 160 "$live_log"
    echo '::error::Mage cast runtime test reported an assertion failure.'
    exit 1
  fi
  if grep -Eiq 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' "$live_log"; then
    tail -n 160 "$live_log"
    echo '::error::Android runtime reported a fatal or Godot script error.'
    exit 1
  fi
  if grep -Fq 'MAGE_CAST_FRONT_ALL_FRAMES_PASS sequence=0,1,2,3,4,5,6,7,8,9,10,11 total=12' "$live_log" \
     && grep -Fq 'MAGE_CAST_FRONT_AUTO_FINISH_PASS' "$live_log" \
     && grep -Fq 'MAGE_CAST_FRONT_CANCEL_PASS' "$live_log"; then
    success=1
    break
  fi
  if ! kill -0 "$logcat_pid" 2>/dev/null; then
    echo '::error::Android logcat stream exited before the Mage runtime checks completed.'
    tail -n 160 "$live_log"
    exit 1
  fi
  sleep 1
done

test "$success" -eq 1 || {
  tail -n 200 "$live_log"
  echo '::error::Timed out waiting for all 12 Mage cast frames and completion/cancel markers.'
  exit 1
}

grep -F 'MAGE_CAST_FRONT_ALL_FRAMES_PASS sequence=0,1,2,3,4,5,6,7,8,9,10,11 total=12' "$live_log"
grep -F 'MAGE_CAST_FRONT_AUTO_FINISH_PASS' "$live_log"
grep -F 'MAGE_CAST_FRONT_CANCEL_PASS' "$live_log"
timeout 30s adb shell run-as com.example.divslayer.magecast.qa ls -l files/mage-cast-front-active.png
timeout 30s adb exec-out run-as com.example.divslayer.magecast.qa cat files/mage-cast-front-active.png > build/android/mage-cast-front-active.png
test -s build/android/mage-cast-front-active.png
timeout 30s adb shell dumpsys activity activities > build/android/mage-cast-activity.txt
foreground="$(grep -E 'topResumedActivity|ResumedActivity' build/android/mage-cast-activity.txt | grep -F 'com.example.divslayer.magecast.qa/' || true)"
test -n "$foreground"
printf '%s\n' "$foreground"
sha256sum build/android/mage-cast-front-active.png | tee build/android/mage-cast-front-active.png.sha256
echo 'Mage Starter cast-front runtime: all 12 frames, natural finish and movement cancellation passed.'
