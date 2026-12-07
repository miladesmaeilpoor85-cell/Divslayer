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


def completed_fa_page(path, *, resumed=False):
    """Detect the gold down-triangle adjacent to the Persian page count.

    This is an image gate for the fixed Crypt emulator fixture, not a
    replacement for verifying the actual saved page marker.
    """
    w, h, channels, rows = PNG.decode_rgba(path, rows_through=.976)
    if w < 960 or h < 432 or not 2.18 <= w / h <= 2.25:
        return False
    sx, sy = w / 2400, h / 1080
    # On a restored lesson, main.gd opens pages.slice(page), so there is
    # only one line and dialogue.gd uses the panel inset rather than
    # putting the glyph beside a page count. The panel inset differs
    # between the native and hosted fixtures: keep disjoint proven slots.
    native = (w, h) == (1280, 576)
    if resumed:
        x_bounds, allowed_centroids = (
            ((170, 270), ((195, 245),)) if native
            else ((303, 373), ((324, 352),))
        )
    else:
        x_bounds = (245, 449) if native else (364, 449)
        allowed_centroids = ((268, 297), (388, 418)) if native else ((388, 418),)
    x0, x1 = (round(value * sx) for value in x_bounds)
    y0, y1 = round(975 * sy), round(1048 * sy)
    points = set()
    for y in range(y0, y1):
        row = rows[y]
        for x in range(x0, x1):
            r, g, b = row[x * channels:x * channels + 3]
            if r >= 230 and g >= 175 and r > g and g - b >= 25:
                points.add((x, y))
    while points:
        pending = [points.pop()]
        component = []
        while pending:
            x, y = pending.pop()
            component.append((x, y))
            for p in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
                if p in points:
                    points.remove(p)
                    pending.append(p)
        left = min(x for x, _ in component)
        top = min(y for _, y in component)
        width = max(x for x, _ in component) - left + 1
        height = max(y for _, y in component) - top + 1
        if not (34 <= width / sx <= 51 and 19 <= height / sy <= 34
                and any(lo <= (left + (width - 1) / 2) / sx <= hi for lo, hi in allowed_centroids)
                and .42 <= len(component) / (width * height) <= .62):
            continue
        counts = [0] * height
        for _, y in component:
            counts[y - top] += 1
        band = max(2, height // 4)
        comparison = sum(counts[:band]) - sum(counts[-band:])
        if comparison >= .42 * width * band:
            return True
    return False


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


def distinct_pages(first_path, second_path):
    w, h, first = text_mask(first_path)
    w2, h2, second = text_mask(second_path)
    if (w, h) != (w2, h2):
        raise SystemExit("The Android screenshots changed dimensions")
    overlap = similarity(first, second, max(5, round(h * .024)))
    print(f"CRYPT_ANDROID_TEXT first_second={overlap:.3f}")
    if overlap >= .62:
        raise SystemExit("The pre-pause dialogue still matches page one")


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
    readiness = p.add_mutually_exclusive_group()
    readiness.add_argument("--ready-image", metavar="PNG")
    readiness.add_argument("--ready-image-resumed", metavar="PNG")
    readiness.add_argument("--distinct-pages", nargs=2, metavar=("FIRST", "SECOND"))
    p.add_argument("--save")
    p.add_argument("--state", choices=("initial", "opened", "paused", "completed"))
    p.add_argument("images", nargs="*")
    ns = p.parse_args()
    ready_image = ns.ready_image or ns.ready_image_resumed
    if ns.distinct_pages and not ns.save and not ns.state and not ns.images:
        distinct_pages(*ns.distinct_pages)
    elif ready_image and not ns.save and not ns.state and not ns.images:
        if not completed_fa_page(ready_image, resumed=bool(ns.ready_image_resumed)):
            raise SystemExit("Persian Crypt dialogue advance arrow is not visible")
        print("CRYPT_ANDROID_READY_FA")
    elif not ready_image and ns.save and ns.state and not ns.images:
        state(ns.save, ns.state)
    elif not ready_image and not ns.save and not ns.state and len(ns.images) == 3:
        review(*ns.images)
    else:
        p.error("provide --save FILE --state EXPECTED or FIRST SECOND RESTORED or --ready-image PNG or --ready-image-resumed PNG")
