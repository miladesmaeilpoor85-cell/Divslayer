#!/usr/bin/env bash
set -euo pipefail

output_dir="${DIVSLAYER_ANDROID_QA_OUTPUT_DIR:?Android QA output directory is required}"
baseline_apk="${DIVSLAYER_ANDROID_QA_BASELINE_APK:?Baseline Android APK path is required}"
limboai_apk="${DIVSLAYER_ANDROID_QA_LIMBOAI_APK:?LimboAI Android APK path is required}"
package="${DIVSLAYER_ANDROID_QA_PACKAGE:-com.example.divslayer.limboaitrial}"

: "$output_dir" "$baseline_apk" "$limboai_apk"
mkdir -p "$output_dir"
test -s "$baseline_apk"
test -s "$limboai_apk"

adb_retry() {
  local timeout_value="$1"
  shift
  local attempt
  for attempt in 1 2 3; do
    if timeout "$timeout_value" adb "$@"; then
      return 0
    fi
    echo "ADB command failed (attempt $attempt/3): adb $*" \
      >> "$output_dir/adb-retry-diagnostics.txt"
    adb start-server >/dev/null 2>&1 || true
    adb reconnect offline >/dev/null 2>&1 || true
    timeout 30s adb wait-for-device >/dev/null 2>&1 || true
    sleep $((attempt * 2))
  done
  echo "ADB command failed after three retries: adb $*" >&2
  return 1
}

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

run_variant() {
  local mode="$1"
  local apk="$2"
  local log="$output_dir/$mode-logcat.txt"
  local screenshot="$output_dir/$mode-screenshot.png"
  local pass=0

  adb_retry 30s shell am force-stop "$package" >/dev/null 2>&1 || true
  adb_retry 30s logcat -c
  adb_retry 240s install -r "$apk"
  adb_retry 45s shell pm clear "$package" >/dev/null
  adb_retry 30s shell pm path "$package" | grep -F 'package:'
  adb_retry 30s shell settings put secure immersive_mode_confirmations confirmed || true
  adb_retry 30s shell settings put system accelerometer_rotation 0
  adb_retry 30s shell settings put system user_rotation 1
  sleep 1
  adb_retry 60s shell am start -W -n "$package/com.godot.game.GodotAppLauncher"

  # A cold install of the full 170+ MiB Divslayer QA build can take longer
  # than a small Godot sample. Poll for up to 90 seconds and treat transient
  # ADB/logcat disconnects as diagnostics, not as an unlabelled shell exit 255.
  for attempt in $(seq 1 180); do
    if ! adb get-state >/dev/null 2>&1; then
      echo "ADB temporarily unavailable while waiting for $mode (attempt $attempt)." \
        >> "$output_dir/$mode-adb-reconnect.txt"
      adb start-server >/dev/null 2>&1 || true
      adb reconnect offline >/dev/null 2>&1 || true
      timeout 20s adb wait-for-device >/dev/null 2>&1 || true
    fi

    if [ $((attempt % 4)) -eq 1 ]; then
      if timeout 15s adb logcat -d -v time > "$log" 2>"$output_dir/$mode-logcat-stderr.txt"; then
        :
      else
        logcat_status=$?
        echo "ADB logcat snapshot failed at attempt $attempt (exit $logcat_status)." \
          >> "$output_dir/$mode-adb-reconnect.txt"
        adb start-server >/dev/null 2>&1 || true
        adb reconnect offline >/dev/null 2>&1 || true
      fi

      if grep -Fq "LIMBOAI_ENEMY_TRIAL_PASS mode=$mode" "$log"; then
        pass=1
        break
      fi
      if grep -E "LIMBOAI_ENEMY_TRIAL_FAIL|FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|Failed to load GDExtension" "$log"; then
        break
      fi
    fi
    sleep 0.5
  done

  if [ "$pass" -ne 1 ]; then
    echo "Android $mode real-enemy trial did not pass within 90 seconds." >&2
    adb devices -l > "$output_dir/$mode-adb-devices.txt" 2>&1 || true
    adb shell pidof "$package" > "$output_dir/$mode-app-pid.txt" 2>&1 || true
    adb shell dumpsys activity activities \
      | grep -E "$package|mResumedActivity|topResumedActivity" \
      > "$output_dir/$mode-activity.txt" 2>&1 || true
    adb logcat -d -v time > "$log" 2>"$output_dir/$mode-final-logcat-stderr.txt" || true
    echo "--- $mode ADB devices ---" >&2
    cat "$output_dir/$mode-adb-devices.txt" >&2 || true
    echo "--- $mode app PID ---" >&2
    cat "$output_dir/$mode-app-pid.txt" >&2 || true
    echo "--- $mode activity ---" >&2
    cat "$output_dir/$mode-activity.txt" >&2 || true
    echo "--- $mode Godot/runtime log matches ---" >&2
    grep -E "LIMBOAI|Godot|FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|Failed to load GDExtension" "$log" | tail -100 >&2 || true
    return 1
  fi

  # Confirm the Android-specific branch returned without quitting the app.
  # The trial waits 2s after PASS, then emits HOLD_OPEN and remains interactive.
  hold_open=0
  for attempt in $(seq 1 80); do
    adb_retry 30s logcat -d -v time > "$log"
    if grep -Fq "LIMBOAI_ENEMY_TRIAL_ANDROID_HOLD_OPEN" "$log"; then
      hold_open=1
      break
    fi
    current_pid="$(adb shell pidof "$package" 2>/dev/null | tr -d '\r' || true)"
    if [ -z "$current_pid" ]; then
      echo "Android $mode process exited before the hold-open assertion." >&2
      break
    fi
    sleep 0.25
  done
  if [ "$hold_open" -ne 1 ]; then
    echo "Android $mode did not emit LIMBOAI_ENEMY_TRIAL_ANDROID_HOLD_OPEN." >&2
    adb logcat -d -v time > "$log"
    return 1
  fi
  current_pid="$(adb shell pidof "$package" 2>/dev/null | tr -d '\r' || true)"
  if [ -z "$current_pid" ]; then
    echo "Android $mode process exited after the hold-open assertion." >&2
    return 1
  fi
  echo "ANDROID_REAL_ENEMY_APP_REMAINS_OPEN mode=$mode pid=$current_pid"

  # Capture the still-running game after both PASS and HOLD_OPEN are confirmed.
  adb_retry 30s shell screencap -p "/sdcard/divslayer-limboai-enemy-$mode.png"
  adb_retry 60s pull "/sdcard/divslayer-limboai-enemy-$mode.png" "$screenshot" >/dev/null
  test -s "$screenshot"
  adb_retry 30s logcat -d -v time > "$log"
  if grep -E "FATAL EXCEPTION|Fatal signal|SIGSEGV|LIMBOAI_ENEMY_TRIAL_FAIL|SCRIPT ERROR:|Parse Error:|Failed to load GDExtension" "$log"; then
    echo "Android $mode emitted a fatal or Godot runtime error." >&2
    return 1
  fi
  grep -F "LIMBOAI_ENEMY_TRIAL_PASS mode=$mode" "$log"
  echo "ANDROID_REAL_ENEMY_TRIAL_PASS mode=$mode screenshot=$screenshot"
}

# Desktop baseline/LimboAI parity is already verified in a matched process run.
# Keep Android focused on the LimboAI-enabled app to avoid exhausting this
# shared emulator with two full-size APK installs in one session.
run_variant limboai "$limboai_apk"

echo "ANDROID_LIMBOAI_REAL_ENEMY_RUNTIME_PASS"
