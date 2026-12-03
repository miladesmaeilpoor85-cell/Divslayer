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
    y1, y2 = int(height * 0.63), int(height * 0.78)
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

def section_score(path, x1, y1, x2, y2, *, boss=False):
    width, height, channels, rows = decode_rgba(path)
    xa, xb = int(width * x1), int(width * x2)
    ya, yb = int(height * y1), int(height * y2)
    count = longest = 0
    for y in range(ya, yb):
        current = 0
        row = rows[y]
        for x in range(xa, xb):
            i = x * channels
            r, g, b = row[i], row[i + 1], row[i + 2]
            good = r >= 160 and g >= 104 and b <= 125 and r - g >= 18 and g - b >= 18 if boss else (
                r >= 185 and g >= 130 and b <= 125 and r > g > b)
            count += int(good)
            current = current + 1 if good else 0
            longest = max(longest, current)
    return count / ((xb - xa) * (yb - ya)), longest / width


def check_class_select(before, after):
    before_count, before_ratio = gold_ratio(before)
    after_count, after_ratio = gold_ratio(after)
    print(f"ANDROID_CLASS_SELECT_GOLD_PIXELS before={before_count} ({before_ratio:.4%}) after={after_count} ({after_ratio:.4%})")
    if before_ratio >= 0.005:
        raise SystemExit("Title-menu baseline unexpectedly contains the class-selection gold button.")
    if after_ratio < 0.015:
        raise SystemExit("Touch did not reveal the class-selection Start Adventure button.")
    print("DIVSLAYER_CLASS_SELECT_VISUAL_PASS")


def check_continue(path):
    # Synthetic FA profile, desktop-verified normalized coordinates at 20:9.
    # Require the gold Continue button, not the darker New Game below it.
    ratio, _ = section_score(path, 0.66, 0.575, 0.72, 0.633)
    print(f"ANDROID_CHECKPOINT_CONTINUE_GOLD fraction={ratio:.4f}")
    if ratio < 0.65:
        raise SystemExit("The synthetic checkpoint's Continue button is not visible.")


def check_boss(before, after):
    bounds = (0.35, 0.094, 0.65, 0.115)
    base, base_run = section_score(before, *bounds, boss=True)
    visible, run = section_score(after, *bounds, boss=True)
    print(f"ANDROID_MATRIARCH_HP_BAR before={base:.4f}/{base_run:.4f} after={visible:.4f}/{run:.4f}")
    if base >= 0.3 or base_run > 0.15 or visible < 0.65 or run < 0.23:
        raise SystemExit("The live boss health bar was not distinguished from the title reference.")
    print("DIVSLAYER_ANDROID_MATRIARCH_ENCOUNTER_VISIBLE")


if __name__ == "__main__":
    import sys

    match sys.argv[1:]:
        case ["class-select", before, after]:
            check_class_select(before, after)
        case ["continue", path]:
            check_continue(path)
        case ["boss", before, after]:
            check_boss(before, after)
        case ["size", path]:
            width, height, _, _ = decode_rgba(path)
            print(width, height)
        case _:
            raise SystemExit("Usage: android-qa-image.py class-select BEFORE AFTER | continue PNG | boss BEFORE AFTER | size PNG")
