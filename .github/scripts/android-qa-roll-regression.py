"""Offline Matriarch HUD audit using two authentic GitHub Android capture sets.

Usage: python3 android-qa-roll-regression.py CURRENT_DIR PREVIOUS_DIR
Capture dirs must contain emulator-matriarch-encounter.png and consecutive
emulator-matriarch-dodge-{1..7}.png. Positives are unmodified; negatives
mutate only the exact current capture to test false-positive rejection.
"""

import importlib.util
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zlib


SCANNER = Path(__file__).with_name("android-qa-image.py")
spec = importlib.util.spec_from_file_location("android_qa_image", SCANNER)
scanner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scanner)
PREFIX = "emulator-matriarch-"


def fixtures(directory):
    base = directory / (PREFIX + "encounter.png")
    return base, [directory / (PREFIX + f"dodge-{i}.png") for i in range(1, 8)]


def png(path, width, height, rows):
    def chunk(kind, raw):
        return struct.pack(">I", len(raw)) + kind + raw + struct.pack(">I", zlib.crc32(kind + raw))

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    empty = bytes(1 + 3 * width)
    image = b"".join(b"\0" + bytes(row) for row in rows) + empty * (height - len(rows))
    path.write_bytes(scanner.PNG + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(image)) + chunk(b"IEND", b""))


def mutated(source, destination, kind):
    w, h, channels, raw = scanner.decode_rgba(source, rows_through=0.17)
    assert (w, h) == (2400, 1080), "negative controls are calibrated for exact API 35 screenshots"
    if channels == 4:
        rows = [bytearray(v for i, v in enumerate(row) if i % 4 != 3) for row in raw]
    else:
        rows = [bytearray(row) for row in raw]
    # Original left hero card occupies x=137..678; mirrored-side HUD here
    # retains the card's original LTR draw, as on current RTL layout.
    first, last = 137, 679
    for y, row in enumerate(rows):
        if kind in {"right-only", "ambiguous"}:
            inset_right_start = 1720
            row[3 * inset_right_start:3 * (inset_right_start + last - first)] = row[3 * first:3 * last]
        if kind in {"missing", "right-only"} and y >= 65:
            row[3 * first:3 * last] = bytes(3 * (last - first))
        if kind == "lone-green" and 66 <= y < 159:
            row[3 * first:3 * last] = bytes(3 * (last - first))
        if kind == "green-shift" and y >= 163:
            displaced = 392
            stripe = row[3 * 315:3 * 670]
            row[3 * 315:3 * 670] = bytes(3 * (670 - 315))
            row[3 * displaced:3 * (displaced + len(stripe) // 3)] = stripe
    png(destination, w, h, rows)
    return destination


def test(name, initial, captures, expect_ok, expected):
    result = subprocess.run(
        [sys.executable, "-B", SCANNER, "roll", initial, *captures],
        text=True, capture_output=True, check=False,
    )
    output = result.stdout + result.stderr
    success = "DIVSLAYER_ANDROID_MATRIARCH_DODGE_PASS" in output
    assert (result.returncode == 0) == success == expect_ok and expected in output, (
        f"{name}: rc={result.returncode}\n{output}"
    )
    print(f"PASS {name}\n{output.rstrip()}")


def main(current_dir, previous_dir):
    base, frames = fixtures(current_dir)
    old_base, old_frames = fixtures(previous_dir)
    test("authentic current API35, original ordered frames", base, frames, True, "layout=labelled")
    test("authentic previous API35, original ordered frames", old_base, old_frames, True, "layout=legacy")
    test("authentic current no-tap sequence", base, [base] * 2, False, "No bounded stamina drop")
    test("authentic current drop without recovery", base, [frames[1], frames[2]], False, "No bounded stamina drop")
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        for kind, message in (
            ("missing", "matched none"),
            ("lone-green", "matched none"),
            ("right-only", "matched right/labelled"),
            ("ambiguous", "matched left/labelled, right/labelled"),
        ):
            modified = mutated(base, work / (kind + ".png"), kind)
            test(kind, modified, frames[:2], False, message)
        missing = mutated(frames[0], work / "missing-capture.png", "missing")
        test("missing capture in otherwise positive sequence", base,
             [missing, *frames[1:]], False, "anchored Matriarch stamina meter disappeared")
        drift = mutated(frames[1], work / "drifting-capture.png", "green-shift")
        test("apparent dip at wrong x-coordinate", base,
             [frames[0], drift, *frames[2:]], False, "anchored Matriarch stamina meter disappeared")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(*map(Path, sys.argv[1:]))
