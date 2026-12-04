#!/usr/bin/env bash
# Test retries with real PNG validation and a stand-in ADB transport.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
qa="$repo/.github/scripts/android-qa-touch-emulator.sh"
img="$repo/.github/scripts/android-qa-image.py"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
python3 - "$tmp" <<'PY'
from pathlib import Path
import struct
import sys
import zlib

out = Path(sys.argv[1])
def chunk(kind, payload):
    return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload))
def frame(width, height):
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress((b"\x00" + bytes([90, 150, 210]) * width) * height)) + chunk(b"IEND", b""))
good = frame(2, 2)
(out / "valid.png").write_bytes(good)
(out / "truncated.png").write_bytes(good[:-7])
bad_crc = bytearray(good)
bad_crc[48] ^= 0x40
(out / "bad-crc.png").write_bytes(bad_crc)
(out / "wrong-dimensions.png").write_bytes(frame(1, 2))
PY
cat > "$tmp/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$1" == shell && "$2" == -T ]]; then
  case "$3" in
    'mkdir '*)
      scratch="${3#mkdir }"
      [[ "$scratch" =~ ^/data/local/tmp/divslayer-dodge\.[A-Za-z0-9]+$ ]]
      printf '%s\n' "$scratch" > remote.current
      printf 'mkdir %s\n' "$scratch" >> calls
      ;;
    'input tap '*)
      echo tap >> calls
      n=0
      remote="$(cat remote.current)"
      for delay in 0.12 0.20 0.35 0.60 1.10 2.40 3.00; do
        n=$((n + 1))
        [[ "$3" == *"&& sleep $delay && screencap -p $remote/frame-$n.png && test -s $remote/frame-$n.png"* ]]
      done
      if [[ "$CASE" == missing_on_device ]]; then exit 19; fi
      ;;
    *) exit 99 ;;
  esac
elif [[ "$1" == pull ]]; then
  remote="$(cat remote.current)"
  [[ "$2" == "$remote/frame-"[1-7].png ]]
  printf 'pull %s\n' "$2" >> calls
  seen="$(grep -Fxc "pull $2" calls)"
  case "$CASE" in
    empty_once)
      if [[ "$2" == */frame-3.png && "$seen" == 1 ]]; then : > "$3"; exit 0; fi ;;
    corrupt_once)
      if [[ "$2" == */frame-2.png && "$seen" == 1 ]]; then cp "$FIXTURES/bad-crc.png" "$3"; exit 0; fi ;;
    offline_once)
      if [[ "$2" == */frame-4.png && "$seen" == 1 ]]; then echo 'error: device offline' >&2; exit 255; fi ;;
    permanent_empty) : > "$3"; exit 0 ;;
    truncated) cp "$FIXTURES/truncated.png" "$3"; exit 0 ;;
    wrong_size) cp "$FIXTURES/wrong-dimensions.png" "$3"; exit 0 ;;
  esac
  cp "$FIXTURES/valid.png" "$3"
else
  exit 99
fi
ADB
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/sleep"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" FIXTURES="$tmp"
# shellcheck source=/dev/null
source "$qa"
expect() {
  local scenario="$1" expected="$2" pulls="$3" rc=0 seen
  export CASE="$scenario"
  mkdir -p "$tmp/$scenario/build/android"
  (
    cd "$tmp/$scenario"
    : > calls
    printf 'stale\n' > build/android/emulator-matriarch-dodge-1.png
    capture_dodge_sequence "$img" 7 9 2 2
  ) > "$tmp/$scenario/out.log" 2>&1 || rc=$?
  seen="$(grep -c '^pull ' "$tmp/$scenario/calls" || true)"
  if [[ "$rc" != "$expected" || "$seen" != "$pulls" || "$(grep -c '^tap$' "$tmp/$scenario/calls")" != 1 ]]; then
    printf 'FAIL %s exit=%s transfers=%s\n' "$scenario" "$rc" "$seen"
    cat "$tmp/$scenario/out.log" "$tmp/$scenario/calls"
    return 1
  fi
  if [[ "$expected" == 0 ]]; then
    for n in 1 2 3 4 5 6 7; do
      cmp -s "$tmp/valid.png" "$tmp/$scenario/build/android/emulator-matriarch-dodge-$n.png"
    done
  else
    test ! -e "$tmp/$scenario/build/android/emulator-matriarch-dodge-1.png"
    test ! -e "$tmp/$scenario/build/android/emulator-matriarch-dodge-1.png.partial"
  fi
  printf 'PASS %s exit=%s transfers=%s taps=1\n' "$scenario" "$rc" "$seen"
}
expect normal 0 7
expect empty_once 0 8
expect corrupt_once 0 8
expect offline_once 0 8
expect permanent_empty 1 3
expect truncated 1 3
expect wrong_size 1 3
expect missing_on_device 19 0
test "$(cat "$tmp/normal/remote.current")" != "$(cat "$tmp/empty_once/remote.current")"
echo 'PASS separate runs use separate on-device directories'
