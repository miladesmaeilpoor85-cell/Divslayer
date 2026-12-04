"""Recognize the same rendered second-page text before and after Android restart."""
import argparse
import importlib.util
import json
from pathlib import Path

HERE = Path(__file__).parent
SPEC = importlib.util.spec_from_file_location("png_reader", HERE / "android-qa-image.py")
PNG = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PNG)


def state(path, expected):
    save = json.loads(Path(path).read_text())
    story = save["state"]
    progress = story["quest_progress"]["q1"]
    if story["map"] != "dungeon" or story["q1"] != "active":
        raise SystemExit("Incorrect map or quest in disposable APK save")
    step, page = {
        "initial": ("crypt_inscription", None), "opened": ("boss_ready", 0),
        "paused": ("boss_ready", 1), "completed": ("boss_ready", None),
    }[expected]
    marker_ok = "inscription_page" not in progress if page is None else progress.get("inscription_page") == page
    if progress["step"] != step or not marker_ok:
        raise SystemExit(f"Unexpected checkpoint: {progress}")
    print(f"CRYPT_ANDROID_STATE {expected} {step} {page}")


def text_mask(path):
    w, h, channels, rows = PNG.decode_rgba(path)
    # Dialogue body only: exclude the heading, border, hint and animated arrow.
    x1, x2 = round(w * .13), round(w * .918)
    y1, y2 = round(h * .738), round(h * .891)
    pixels = set()
    for y in range(y1, y2):
        row = rows[y]
        for x in range(x1, x2):
            i = x * channels
            r, g, b = row[i:i + 3]
            if r >= 163 and g >= 155 and b >= 128 and r >= g and g - b <= 43:
                pixels.add((x, y))
    if len(pixels) < 70:
        raise SystemExit(f"Too little readable dialogue body at {path}: {len(pixels)}")
    if len(pixels) > (x2-x1)*(y2-y1)*0.20:
        raise SystemExit(f"Dialogue mask is implausibly dense at {path}")
    return w, h, pixels


def similarity(a, b, max_dy):
    if not a or not b:
        return 0
    return max(2 * len(a & {(x, y + off) for x, y in b}) / (len(a) + len(b))
               for off in range(-max_dy, max_dy + 1))


def review(first_path, second_path, restored_path):
    w, h, first = text_mask(first_path)
    w2, h2, second = text_mask(second_path)
    w3, h3, restored = text_mask(restored_path)
    if (w, h) != (w2, h2) or (w, h) != (w3, h3):
        raise SystemExit("The Android screenshots changed dimensions")
    max_dy = max(5, round(h * .024))
    first_vs_second = similarity(first, second, max_dy)
    first_vs_restored = similarity(first, restored, max_dy)
    second_vs_restored = similarity(second, restored, max_dy)
    print(f"CRYPT_ANDROID_TEXT first_second={first_vs_second:.3f} "
          f"first_restored={first_vs_restored:.3f} second_restored={second_vs_restored:.3f}")
    if first_vs_second >= .62 or second_vs_restored < .65 or second_vs_restored - first_vs_restored < .25:
        raise SystemExit("The restored dialogue did not uniquely match page two")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--save")
    p.add_argument("--state", choices=("initial", "opened", "paused", "completed"))
    p.add_argument("images", nargs="*")
    ns = p.parse_args()
    if ns.save and ns.state and not ns.images:
        state(ns.save, ns.state)
    elif not ns.save and not ns.state and len(ns.images) == 3:
        review(*ns.images)
    else:
        p.error("provide --save FILE --state EXPECTED or FIRST SECOND RESTORED")
