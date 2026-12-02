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
  local attempt state boot_completed max_attempts="${1:-90}"
  for attempt in $(seq 1 "$max_attempts"); do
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

# ADB can briefly drop its transport while Android finishes first-run setup or
# Godot opens its first GLES surface. Retry bounded commands instead of letting
# one transient device-offline response abort the entire QA run.
adb_retry() {
  local attempt status max_attempts=3
  for attempt in $(seq 1 "$max_attempts"); do
    if "$@"; then
      return 0
    else
      status=$?
    fi
    echo "::warning::ADB command failed (attempt \${attempt}/\${max_attempts}, exit=\${status}): $*" >&2
    adb start-server >/dev/null 2>&1 || true
    adb reconnect offline >/dev/null 2>&1 || true
    wait_for_adb 20 || sleep 2
  done
  echo "::error::ADB command failed after \${max_attempts} attempts (exit=\${status}): $*" >&2
  return "$status"
}

assert_game_window() {
  local activity_dump window_dump current_focus focused_app resolution raw_width raw_height screen_width screen_height tap_x tap_y attempt
  adb_retry timeout 30s adb shell dumpsys activity activities > build/android/emulator-activity.txt
  activity_dump="$(grep -E 'topResumedActivity|ResumedActivity' build/android/emulator-activity.txt | grep -F 'com.example.divslayer.qa/' || true)"
  if [[ -z "$activity_dump" ]]; then
    echo "::error::Divslayer is not the resumed Android activity."
    return 1
  fi
  printf '%s\n' "$activity_dump"

  # mFocusedApp can remain Divslayer while an ANR dialog from Pixel Launcher
  # owns the actual input window. Only mCurrentFocus proves where a tap lands.
  for attempt in 1 2 3; do
    window_dump="$(adb_retry timeout 30s adb shell dumpsys window)"
    current_focus="$(printf '%s\n' "$window_dump" | grep -E 'mCurrentFocus=' || true)"
    focused_app="$(printf '%s\n' "$window_dump" | grep -E 'mFocusedApp=' || true)"
    if printf '%s\n' "$current_focus" | grep -Fq 'com.example.divslayer.qa/'; then
      break
    fi

    if printf '%s\n' "$window_dump" | grep -Fq 'Application Not Responding' \
       && printf '%s\n' "$window_dump" | grep -Fq 'com.google.android.apps.nexuslauncher'; then
      # The Android ANR dialog offers "Wait" below "Close app". Tap Wait using
      # the active landscape display dimensions so the overlay stops intercepting
      # the game touch. Never treat mFocusedApp alone as a successful focus check.
      resolution="$(adb_retry timeout 15s adb shell wm size | grep -E 'Physical size|Override size' | tail -n 1)"
      resolution="\${resolution##*: }"
      raw_width="\${resolution%x*}"
      raw_height="\${resolution#*x}"
      if [[ ! "$raw_width" =~ ^[0-9]+$ || ! "$raw_height" =~ ^[0-9]+$ ]]; then
        echo "::error::Could not determine Android display dimensions to dismiss the launcher ANR dialog."
        printf '%s\n' "$window_dump" | grep -Ei 'mCurrentFocus|mFocusedApp|Application Not Responding|ANR' || true
        return 1
      fi
      if (( raw_width >= raw_height )); then
        screen_width="$raw_width"
        screen_height="$raw_height"
      else
        screen_width="$raw_height"
        screen_height="$raw_width"
      fi
      tap_x=$((screen_width * 50 / 100))
      tap_y=$((screen_height * 62 / 100))
      echo "::warning::Pixel Launcher ANR overlay owns mCurrentFocus; tapping Wait at \${tap_x},\${tap_y} (attempt \${attempt}/3)."
      adb_retry timeout 15s adb shell input tap "$tap_x" "$tap_y"
      sleep 3
    else
      break
    fi
  done

  printf '%s\n' "$current_focus"
  printf '%s\n' "$focused_app"
  if ! printf '%s\n' "$current_focus" | grep -Fq 'com.example.divslayer.qa/'; then
    echo "::error::Android input focus is not Divslayer (mCurrentFocus)."
    printf '%s\n' "$window_dump" | grep -Ei 'mCurrentFocus|mFocusedApp|Application Not Responding|ANR' || true
    return 1
  fi
  printf '%s\n' "$window_dump" > build/android/emulator-window.txt
}

echo "ANDROID_QA_STAGE=install"
echo "Installing Divslayer QA APK"
wait_for_adb
adb shell settings put secure immersive_mode_confirmations confirmed || true
adb logcat -c
adb_retry timeout 240s adb install -r build/android/Divslayer-QA.apk
adb_retry adb shell pm path com.example.divslayer.qa | grep -F 'package:'

launcher="$(adb_retry timeout 30s adb shell cmd package resolve-activity --brief --user 0 -a android.intent.action.MAIN -c android.intent.category.LAUNCHER com.example.divslayer.qa | tr -d '\r')"
printf '%s\n' "$launcher" | grep -F 'com.example.divslayer.qa/'

adb_retry timeout 60s adb shell monkey -p com.example.divslayer.qa 1
# The title scene builds the procedural Zabol village behind the menu.
echo "ANDROID_QA_STAGE=launch_wait_for_title_menu"
sleep 45
wait_for_adb 45
echo "ANDROID_QA_STAGE=title_menu_ready"

adb_retry timeout 45s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error before touch."
  exit 1
fi
echo "ANDROID_QA_STAGE=verify_godot_logcat"
grep -F 'Godot Engine v4.7.2.stable.official' build/android/emulator-logcat.txt
grep -F 'OpenGL API OpenGL ES' build/android/emulator-logcat.txt
app_pid="$(timeout 20s adb shell pidof com.example.divslayer.qa 2>/dev/null | tr -d '\r' || true)"
test -n "$app_pid"
echo "Divslayer process is alive before touch: $app_pid"
assert_game_window

echo "ANDROID_QA_STAGE=capture_title_menu"
# Save the actual title menu before sending input.
adb_retry timeout 30s adb shell screencap -p /sdcard/divslayer-qa-title-menu.png
adb_retry timeout 30s adb pull /sdcard/divslayer-qa-title-menu.png build/android/emulator-title-menu.png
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
echo "ANDROID_QA_STAGE=send_new_game_touch"
echo "Sending Android ADB touch to New Game at ${tap_x},${tap_y} on ${screen_width}x${screen_height}"
adb_retry timeout 15s adb shell input tap "$tap_x" "$tap_y"
sleep 8
wait_for_adb

adb_retry timeout 45s adb logcat -d -v time > build/android/emulator-logcat.txt
if grep -E 'FATAL EXCEPTION|Fatal signal|SIGSEGV|SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' build/android/emulator-logcat.txt; then
  echo "::error::Android runtime reported a fatal or Godot script error after the touch event."
  exit 1
fi
app_pid="$(timeout 20s adb shell pidof com.example.divslayer.qa 2>/dev/null | tr -d '\r' || true)"
test -n "$app_pid"
assert_game_window

adb_retry timeout 30s adb shell screencap -p /sdcard/divslayer-qa-after-touch.png
adb_retry timeout 30s adb pull /sdcard/divslayer-qa-after-touch.png build/android/emulator-launch.png
test -s build/android/emulator-launch.png

echo "ANDROID_QA_STAGE=capture_class_selection"
# Assert the tap advanced from the title menu to the class-selection screen.
# The class-selection "Begin the adventure" button is in the bottom footer:
# 20–44% screen width and 86–97% screen height. The old 63–78% band scanned
# the class-card body and could never prove that the footer button appeared.
python3 - <<'PY'
from pathlib import Path
import struct
import zlib

PNG = b"\x89PNG\r\n\x1a\n"

def decode_rgba(path):
    data = Path(path).read_bytes()
    if data[:8] != PNG:
        raise SystemExit(f"{path}: invalid PNG signature")
    pos = 8
    width = height = bit_depth = color_type = interlace = None
    compressed = bytearray()
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        payload = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, bit_depth, color_type, compression, filtering, interlace = struct.unpack(">IIBBBBB", payload)
        elif kind == b"IDAT":
            compressed.extend(payload)
        elif kind == b"IEND":
            break
    if bit_depth != 8 or color_type not in (2, 6) or interlace != 0:
        raise SystemExit(f"{path}: unsupported screenshot PNG format")
    channels = 4 if color_type == 6 else 3
    stride = width * channels
    raw = zlib.decompress(compressed)
    previous = bytearray(stride)
    rows = []
    offset = 0

    def paeth(a, b, c):
        p = a + b - c
        pa, pb, pc = abs(p-a), abs(p-b), abs(p-c)
        return a if pa <= pb and pa <= pc else b if pb <= pc else c

    for _ in range(height):
        filter_type = raw[offset]
        row = bytearray(raw[offset + 1:offset + 1 + stride])
        offset += stride + 1
        for i in range(stride):
            left = row[i - channels] if i >= channels else 0
            up = previous[i]
            upper_left = previous[i - channels] if i >= channels else 0
            if filter_type == 1:
                row[i] = (row[i] + left) & 255
            elif filter_type == 2:
                row[i] = (row[i] + up) & 255
            elif filter_type == 3:
                row[i] = (row[i] + ((left + up) // 2)) & 255
            elif filter_type == 4:
                row[i] = (row[i] + paeth(left, up, upper_left)) & 255
            elif filter_type != 0:
                raise SystemExit(f"{path}: unknown PNG filter {filter_type}")
        rows.append(row)
        previous = row
    return width, height, channels, rows

def gold_ratio(path):
    width, height, channels, rows = decode_rgba(path)
    x1, x2 = int(width * 0.20), int(width * 0.44)
    # The class picker action lives in the bottom footer, not in the class-card
    # body. Keep the visual assertion on the actual Begin Adventure button row.
    y1, y2 = int(height * 0.86), int(height * 0.97)
    count = 0
    for y in range(y1, y2):
        row = rows[y]
        for x in range(x1, x2):
            i = x * channels
            r, g, b = row[i], row[i+1], row[i+2]
            if r > 170 and g > 110 and b < 150 and r > g > b:
                count += 1
    area = (x2-x1) * (y2-y1)
    return count, count / area

before_count, before_ratio = gold_ratio("build/android/emulator-title-menu.png")
after_count, after_ratio = gold_ratio("build/android/emulator-launch.png")
print(f"ANDROID_CLASS_SELECT_GOLD_PIXELS before={before_count} ({before_ratio:.4%}) after={after_count} ({after_ratio:.4%})")
if before_ratio >= 0.005:
    raise SystemExit("Title-menu baseline unexpectedly contains the class-selection gold button.")
if after_ratio < 0.015:
    raise SystemExit("Touch did not reveal the class-selection Start Adventure button.")
print("DIVSLAYER_CLASS_SELECT_VISUAL_PASS")
PY

sha256sum build/android/emulator-title-menu.png build/android/emulator-launch.png | tee build/android/screenshot-sha256.txt
echo "ANDROID_QA_STAGE=complete"
echo "DIVSLAYER_ANDROID_TOUCH_INPUT_SENT"
echo 'Divslayer launched, accepted an Android ADB touch event, and remained the focused Android app.'
