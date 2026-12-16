"""Validate visual motion of three actual rows and a stationary dialogue prompt."""
import argparse
from importlib.machinery import SourceFileLoader
from pathlib import Path


def gold_bands(frame):
    w, h, stride, rows = frame
    x0, x1 = round(w * .24), round(w * .76)
    hit = []
    for y in range(round(h * .012), round(h * .54)):
        row = rows[y]
        gold = 0
        for x in range(x0, x1):
            r, g, b = row[stride*x:stride*x+3]
            gold += r > 140 and 95 < g < 235 and r > g + 15 and g > b + 16
        if gold > .62 * (x1-x0):
            if hit and hit[-1][-1] == y-1:
                hit[-1].append(y)
            else:
                hit.append([y])
    return [round(sum(band) / len(band)) for band in hit]


def choices(frame):
    w, h, stride, rows = frame
    bands = gold_bands(frame)
    boxes = [(lo, hi) for lo, hi in zip(bands, bands[1:]) if .095*h < hi-lo < .124*h]
    # Match the pale letter strokes, not the identical frame backgrounds.
    signatures = []
    for lo, hi in boxes:
        sig = set()
        for v in range(24):
            y = round(lo + (hi-lo) * (.24 + v*.52/23))
            row = rows[y]
            for u in range(224):
                x = round(w * (.19 + u*.62/223))
                r, g, b = row[stride*x:stride*x+3]
                if r > 175 and g > 145 and b > 90:
                    sig.add((u,v))
        if len(sig) >= 18:
            signatures.append(sig)
    return signatures, bands


def same_text(a, b):
    # Very small pixel-rounding tolerance as scalable labels cross the viewport.
    return max(len(a & {(x + dx, y + dy) for x,y in b}) /
               len(a | {(x + dx, y + dy) for x,y in b})
               for dx in [-1,0,1] for dy in [-2,-1,0,1,2])


def prompt_delta(a, b):
    w, h, c1, r1 = a
    _, _, c2, r2 = b
    total = delta = 0
    for y in range(round(h*.70), round(h*.86), max(1,h//160)):
        for x in range(round(w*.17), round(w*.74), max(1,w//300)):
            ar=r1[y][c1*x:c1*x+3]
            br=r2[y][c2*x:c2*x+3]
            delta += sum(abs(u-v) for u, v in zip(ar, br))
            total += 3
    return delta/max(1,total)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--png-reader", type=Path, required=True)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path, nargs="?")
    parser.add_argument("--before-only", action="store_true")
    args = parser.parse_args()
    reader = SourceFileLoader("divslayer_qa_png", str(args.png_reader)).load_module()
    a = reader.decode_rgba(args.before)
    reader.validate_frame(args.before, *a[:2])
    if args.before_only:
        old, bands = choices(a)
        if len(old) != 4 or a[0]/a[1] < 2:
            raise SystemExit(f"expected Hom's clipped five-choice layout, got {len(old)} complete rows ({bands})")
        print("DIVSLAYER_HOM_VISUAL_REVIEW_VISIBLE")
        return
    if args.after is None:
        parser.error("after frame required unless --before-only")
    b = reader.decode_rgba(args.after)
    if not a[:2] == b[:2] or a[0]/a[1] < 2:
        raise SystemExit("different viewport or not landscape")
    reader.validate_frame(args.after, *a[:2])
    old, ba = choices(a)
    new, bb = choices(b)
    if len(old) != 4 or len(new) != 4:
        raise SystemExit(f"expected four legible rows each: {len(old)}, {len(new)} ({ba}, {bb})")
    shifts = [same_text(old[i+1],new[i]) for i in range(3)]
    unshifted = [same_text(old[i],new[i]) for i in range(4)]
    prompt = prompt_delta(a,b)
    print(f"HOM_ROWS_MOVED {shifts} unshifted={unshifted} prompt_delta={prompt:.2f}")
    if min(shifts) < .51 or max(unshifted) > .53 or prompt > 3.2:
        raise SystemExit("not a verified swipe to the end of the same question")
    print("DIVSLAYER_HOM_VISUAL_SCROLL_PASS")


if __name__ == "__main__":
    main()
