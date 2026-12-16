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

  # Use global dumpsys window: API 35 images omit current focus from "windows".
  window_dump="$(timeout 30s adb shell dumpsys window)"
  focus_lines="$(printf '%s\n' "$window_dump" | grep -E 'mCurrentFocus=|mFocusedApp=' || true)"
  if printf '%s\n' "$focus_lines" | grep -Fq 'Application Not Responding' || ! printf '%s\n' "$focus_lines" | grep -Fq 'com.example.divslayer.qa/'; then
    local anr_attempt component
component="$(printf '%s\n' "${launcher:-}" | grep -F 'com.example.divslayer.qa/' | tail -n1 | tr -d '\r' || true)"
if printf '%s\n' "$window_dump" | grep -Fq 'Application Not Responding' && printf '%s\n' "$window_dump" | grep -Fq 'com.google.android.apps.nexuslauncher'; then
  echo "::warning::Dismissing Pixel Launcher ANR overlay before checking game window focus."
  adb shell am force-stop com.google.android.apps.nexuslauncher || true
fi
  for anr_attempt in $(seq 1 5); do
if ! printf '%s\n' "$focus_lines" | grep -Fq 'Application Not Responding'; then
break
fi
echo "::warning::ANR dialog detected (attempt ${anr_attempt}/5); dismissing and refocusing Divslayer."
if (( anr_attempt == 1 )); then
adb shell input keyevent KEYCODE_DPAD_DOWN || true
adb shell input keyevent KEYCODE_ENTER || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS || true
else
adb shell input keyevent KEYCODE_DPAD_DOWN || true
adb shell input keyevent KEYCODE_DPAD_DOWN || true
adb shell input keyevent KEYCODE_ENTER || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS || true
if [[ -n "$component" ]]; then
adb shell am start -n "$component" >/dev/null 2>&1 || true
else
adb shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.example.divslayer.qa >/dev/null 2>&1 || true
fi
fi
sleep 2
window_dump="$(timeout 30s adb shell dumpsys window)"
focus_lines="$(printf '%s\n' "$window_dump" | grep -E 'mCurrentFocus=|mFocusedApp=' || true)"
done
  fi
  printf '%s\n' "$focus_lines"
  if printf '%s\n' "$focus_lines" | grep -Fq 'Application Not Responding' ||  ! printf '%s\n' "$focus_lines" | grep -Fq 'com.example.divslayer.qa/'; then
    echo "::error::Android window focus is not Divslayer."
    printf '%s\n' "$window_dump" | grep -Ei 'mCurrentFocus|mFocusedApp|Application Not Responding|ANR' || true
    return 1
  fi
  printf '%s\n' "$window_dump" > build/android/emulator-window.txt
}

echo "ANDROID_QA_STAGE=install"
echo "Installing Divslayer QA APK"
# Read an already-recorded frame, not a new screenshot. Transfer trouble
# must never replay the Dodge tap or change the original sampling times.
pull_dodge_frame() {
  local validator="$1" remote="$2" out="$3" width="$4" height="$5"
  local partial="$out.partial" attempt
  rm -f -- "$out" "$partial"
  for attempt in 1 2 3; do
    if timeout 20s adb pull "$remote" "$partial" && [[ -s "$partial" ]] \
        && python3 "$validator" validate-frame "$partial" "$width" "$height"; then
      mv -- "$partial" "$out"
      return 0
    fi
    echo "Dodge frame ${remote##*/} transfer $attempt/3 was missing or invalid; not replaying input." >&2
    rm -f -- "$partial"
    if (( attempt < 3 )); then sleep 1; fi
  done
  return 1
}

capture_dodge_sequence() {
  local validator="$1" x="$2" y="$3" width="$4" height="$5"
  local scratch remote steps='' n=0 delay out status i
  for i in 1 2 3 4 5 6 7; do
    out="build/android/emulator-matriarch-dodge-$i.png"
    rm -f -- "$out" "$out.partial" || return 1
  done
  scratch="$(mktemp -d /tmp/divslayer-dodge.XXXXXXXX)" || return 1
  remote="/data/local/tmp/${scratch##*/}"
  rmdir -- "$scratch" || return 1
  # The host-created name is safe to interpolate into a remote shell and
  # mkdir (not mkdir -p) ensures no files from a previous touch can be read.
  [[ "$remote" =~ ^/data/local/tmp/divslayer-dodge\.[A-Za-z0-9]+$ ]] || return 1
  timeout 15s adb shell -T "mkdir $remote" || return 1
  for delay in 0.12 0.20 0.35 0.60 1.10 2.40 3.00; do
    n=$((n + 1))
    steps+=" && sleep $delay && screencap -p $remote/frame-$n.png && test -s $remote/frame-$n.png"
  done
  if timeout 45s adb shell -T "input tap $x $y$steps"; then
    :
  else
    status=$?
    echo "Dodge sequence did not finish writing seven frames on the emulator (exit $status)." >&2
    return "$status"
  fi
  for n in 1 2 3 4 5 6 7; do
    out="build/android/emulator-matriarch-dodge-$n.png"
    pull_dodge_frame "$validator" "$remote/frame-$n.png" "$out" "$width" "$height" || return 1
  done
}
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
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
fi
