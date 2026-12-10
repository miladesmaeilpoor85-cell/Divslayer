from pathlib import Path
import struct
import zlib

PNG = b"\x89PNG\r\n\x1a\n"

def decode_rgba(path, rows_through=1.0):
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

    for _ in range(max(1, int(height * rows_through))):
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

def validate_frame(path, expected_width, expected_height):
    # Confirm transport produced one complete, uncorrupted frame. The visual
    # classifier remains separate, and still has to see the stamina change.
    data = Path(path).read_bytes()
    if data[:8] != PNG:
        raise SystemExit(f"{path}: missing PNG signature")
    pos = 8
    stride = None
    compressed = bytearray()
    while pos + 12 <= len(data):
        size = struct.unpack_from(">I", data, pos)[0]
        end = pos + 8 + size
        if end + 4 > len(data):
            raise SystemExit(f"{path}: truncated PNG chunk")
        kind = data[pos + 4:pos + 8]
        payload = data[pos + 8:end]
        if zlib.crc32(data[pos + 4:end]) != struct.unpack_from(">I", data, end)[0]:
            raise SystemExit(f"{path}: PNG chunk checksum mismatch")
        if pos == 8:
            if kind != b"IHDR" or size != 13:
                raise SystemExit(f"{path}: invalid PNG header")
            width, height, depth, color, compression, filtering, interlace = struct.unpack(">IIBBBBB", payload)
            if (width, height) != (expected_width, expected_height) or depth != 8 or color not in (2, 6) or any((compression, filtering, interlace)):
                raise SystemExit(f"{path}: unexpected frame dimensions or format")
            stride = width * (4 if color == 6 else 3) + 1
        elif kind == b"IDAT":
            compressed.extend(payload)
        elif kind == b"IEND":
            if size or end + 4 != len(data) or not compressed or stride is None:
                raise SystemExit(f"{path}: incomplete PNG data")
            try:
                pixel_stream = zlib.decompressobj()
                expected_bytes = stride * expected_height
                raw = pixel_stream.decompress(compressed, expected_bytes + 1)
            except zlib.error as exc:
                raise SystemExit(f"{path}: damaged PNG image data ({exc})") from None
            if len(raw) != expected_bytes or not pixel_stream.eof or pixel_stream.unused_data or any(row > 4 for row in raw[::stride]):
                raise SystemExit(f"{path}: incomplete or invalid PNG pixels")
            return
        pos = end + 4
    raise SystemExit(f"{path}: missing complete PNG end chunk")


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
    width, height, channels, rows = decode_rgba(path, rows_through=y2)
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


# Fractions are projected from the 400-unit logical viewport of the
# 20:9, default-UI-scale Matriarch QA fixture.  In each layout the filled
# width excludes the Bar's two one-unit margins (scripts/ui/bar.gd).
# The new 128x15 labelled bar and old 180x5 strip have distinct y bands.
_STAMINA_LAYOUTS = (("labelled", 126, (60, 66)), ("legacy", 178, (54, 59)))


def _red(r, g, b):
    return r >= 170 and r - g >= 60 and r - b >= 70


def _blue(r, g, b):
    return b >= 185 and b - g >= 45 and b - r >= 45


def _green(r, g, b):
    return g >= 155 and g - r >= 45 and g - b >= 42


def _bar_runs(frame, y_band, x_band, color, minimum, maximum):
    width, height, channels, rows = frame
    unit = height / 400
    left = max(0, round(x_band[0]))
    # Scan beyond every allowed start so an out-of-range wide streak is
    # rejected, not accidentally clipped to the expected bar width.
    right = min(width, round(x_band[1] + maximum + 5 * unit))
    candidates = []
    for y in range(round(y_band[0] * unit), round(y_band[1] * unit)):
        row = rows[y]
        start = None
        for x in range(left, right + 1):
            on = x < right and color(*row[x * channels:x * channels + 3])
            if on and start is None:
                start = x
            elif not on and start is not None:
                # A line entering the scan from outside is not an anchor.
                if left < start <= x_band[1] and x < right and minimum <= x - start <= maximum:
                    candidates.append((y, start, x - start))
                start = None
    return candidates


def _stamina_anchor(frame):
    width, height, _, _ = frame
    if not 2.18 <= width / height <= 2.25:
        raise SystemExit("Matriarch Dodge check requires the 20:9 landscape QA viewport.")
    unit = height / 400
    # x=72 in HeroStatus plus the one-unit bar margin and the Android
    # inset; allow 0–60 logical units of inset in this fixture. Explicitly
    # detect a relocated/mirrored copy, but this fixture expects left.
    sides = (
        ("left", (68 * unit, 137 * unit)),
        ("right", (width - 195 * unit, width - 130 * unit)),
    )
    candidates = []
    for side, x_band in sides:
        for layout, inner, y_band in _STAMINA_LAYOUTS:
            expected = inner * unit
            minimum, maximum = expected - 8 * unit, expected + 5 * unit
            # This fixture starts with both health and mana filled. The
            # stack's aligned red/blue bars distinguish real HUD from grass
            # or a standalone green streak in the warning graphics.
            health = _bar_runs(frame, (24, 30), x_band, _red, minimum, maximum)
            mana = _bar_runs(frame, (43, 49), x_band, _blue, minimum, maximum)
            green = _bar_runs(frame, y_band, x_band, _green, minimum, maximum)
            matching = [
                g for g in green
                if any(abs(h[1] - g[1]) <= 4 * unit for h in health)
                and any(abs(m[1] - g[1]) <= 4 * unit for m in mana)
            ]
            if len({g[0] for g in matching}) >= max(2, round(unit)):
                # Accept only one anchored bar in a side/layout profile.
                starts = [g[1] for g in matching]
                if max(starts) - min(starts) > 5 * unit:
                    raise SystemExit("Multiple Matriarch stamina bars matched the same HUD layout.")
                best = max(matching, key=lambda g: g[2])
                candidates.append((side, layout, y_band, best))
    if len(candidates) != 1 or candidates[0][0] != "left":
        seen = ", ".join(f"{side}/{layout}" for side, layout, _, _ in candidates) or "none"
        raise SystemExit(f"Expected one left Matriarch stamina HUD; matched {seen}.")
    return candidates[0]


def check_roll(before, *captures):
    initial = decode_rgba(before, rows_through=0.17)
    width, height, _, _ = initial
    unit = height / 400
    _, layout, y_band, (_, start, base_px) = _stamina_anchor(initial)
    base = base_px / width
    values = []
    for cap in captures:
        frame = decode_rgba(cap, rows_through=0.17)
        if frame[:2] != initial[:2]:
            raise SystemExit("Matriarch Dodge screenshot dimensions changed.")
        # Follow the same left edge, in the same HUD row band, for every
        # sample. Only the meter's right edge may move during Dodge.
        runs = _bar_runs(frame, y_band, (start - 4 * unit, start + 4 * unit),
                         _green, 0.45 * base_px, 1.07 * base_px)
        if len({y for y, _, _ in runs}) < max(2, round(unit)):
            raise SystemExit("The anchored Matriarch stamina meter disappeared during Dodge.")
        values.append(max(n for _, _, n in runs) / width)
    # Compare in capture order. Android can render the Dodge touch later
    # than the first two samples when the CI emulator is busy.
    drop = next((i for i, v in enumerate(values) if 0.60 * base <= v <= 0.90 * base), None)
    recovered = (next((i for i in range(drop + 1, len(values)) if 0.92 * base <= values[i] <= 1.05 * base), None)
                 if drop is not None else None)
    series = "/".join(f"{value:.4f}" for value in values)
    print(f"ANDROID_MATRIARCH_DODGE_STAMINA before={base:.4f} series={series} drop={drop} recovery={recovered} layout={layout}")
    if drop is None or recovered is None:
        raise SystemExit("No bounded stamina drop followed by recovery was visible after the Dodge touch.")
    print("DIVSLAYER_ANDROID_MATRIARCH_DODGE_PASS")


def check_rostam_lane(path):
    # The seed fixes the hero at the horizontal camera center and north/south
    # axis. Require both sustained orange boundaries, not one gold UI item
    # or the straw post. Bounds come from the rendered 20:9 yard fixture.
    w, h, channels, rows = decode_rgba(path, rows_through=0.90)
    first, last = int(h * 0.34), int(h * 0.88)
    if not (2.18 <= w / h <= 2.25) or last <= first:
        raise SystemExit("Rostam lane check requires the 20:9 landscape QA viewport.")
    scores = []
    for left, right in [(0.460, 0.473), (0.527, 0.540)]:
        peak = 0.0
        for x in range(int(left * w), int(right * w) + 1):
            i = x * channels
            count = 0
            for line in rows[first:last]:
                r, g, b = line[i:i + 3]
                if r >= 115 and r - g >= 30 and g - b >= 16:
                    count += 1
            peak = max(peak, count / (last - first))
        scores.append(peak)
    print(f"ANDROID_ROSTAM_LANE_RAILS left={scores[0]:.3f} right={scores[1]:.3f}")
    if min(scores) < 0.75:
        raise SystemExit("Two sustained boundaries of Rostam's first charge lane are not visible.")


if __name__ == "__main__":
    import sys

    match sys.argv[1:]:
        case ["class-select", before, after]:
            check_class_select(before, after)
        case ["continue", path]:
            check_continue(path)
        case ["boss", before, after]:
            check_boss(before, after)
        case ["rostam-lane", path]:
            check_rostam_lane(path)
        case ["roll", before, first, second, *later]:
            check_roll(before, first, second, *later)
        case ["validate-frame", path, width, height]:
            validate_frame(path, int(width), int(height))
        case ["size", path]:
            with Path(path).open("rb") as file:
                header = file.read(24)
            if len(header) != 24 or header[:8] != PNG or header[12:16] != b"IHDR":
                raise SystemExit("Invalid screenshot header.")
            print(*struct.unpack(">II", header[16:24]))
        case _:
            raise SystemExit("Usage: android-qa-image.py class-select BEFORE AFTER | continue PNG | boss BEFORE AFTER | roll BEFORE CAPTURE1 CAPTURE2 [MORE …] | rostam-lane PNG | validate-frame PNG WIDTH HEIGHT | size PNG")
