#!/usr/bin/env python3
"""Compare same-run Godot screenshots from the PR base and head revisions.

This is a review aid and catastrophic-rendering guard, not an artistic approval
score. Moderate pixel changes are reported with diff images for human review.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

from PIL import Image, ImageChops


def compare_image(baseline_path: Path, actual_path: Path, diff_path: Path, threshold: int) -> dict[str, Any]:
    with Image.open(baseline_path) as source:
        baseline = source.convert("RGB")
    with Image.open(actual_path) as source:
        actual = source.convert("RGB")
    if baseline.size != actual.size:
        return {
            "status": "dimension_mismatch",
            "baseline_size": list(baseline.size),
            "actual_size": list(actual.size),
        }

    delta = ImageChops.difference(baseline, actual)
    pixels = delta.load()
    width, height = delta.size
    changed = 0
    total_delta = 0
    heat = Image.new("RGB", delta.size, (0, 0, 0))
    heat_pixels = heat.load()
    for y in range(height):
        for x in range(width):
            red, green, blue = pixels[x, y]
            peak = max(red, green, blue)
            total_delta += red + green + blue
            if peak > threshold:
                changed += 1
                heat_pixels[x, y] = (255, min(255, peak), 24)
            else:
                heat_pixels[x, y] = (min(72, peak), min(72, peak), min(72, peak))
    diff_path.parent.mkdir(parents=True, exist_ok=True)
    heat.save(diff_path, format="PNG")
    total = width * height
    return {
        "status": "compared",
        "width": width,
        "height": height,
        "changed_pixels": changed,
        "total_pixels": total,
        "changed_percent": round(changed * 100.0 / max(1, total), 4),
        "mean_channel_delta": round(total_delta / max(1, total * 3), 4),
        "diff_image": str(diff_path),
    }


def compare_directories(
    baseline_dir: Path,
    actual_dir: Path,
    diff_dir: Path,
    threshold: int = 12,
    max_change_percent: float = 98.0,
) -> dict[str, Any]:
    baseline_files = {path.name: path for path in baseline_dir.glob("*.png")}
    actual_files = {path.name: path for path in actual_dir.glob("*.png")}
    missing_actual = sorted(set(baseline_files) - set(actual_files))
    missing_baseline = sorted(set(actual_files) - set(baseline_files))
    images: dict[str, Any] = {}
    failures: list[str] = []
    for name in sorted(set(baseline_files) & set(actual_files)):
        result = compare_image(
            baseline_files[name],
            actual_files[name],
            diff_dir / name,
            threshold,
        )
        images[name] = result
        if result["status"] != "compared":
            failures.append(f"{name}: {result['status']}")
        elif float(result["changed_percent"]) >= max_change_percent:
            failures.append(
                f"{name}: {result['changed_percent']}% of pixels changed "
                f"(catastrophic-render threshold {max_change_percent}%)"
            )
    failures.extend(f"missing in head: {name}" for name in missing_actual)
    failures.extend(f"missing in base: {name}" for name in missing_baseline)
    return {
        "status": "failed" if failures else "passed_with_review",
        "baseline_images": len(baseline_files),
        "actual_images": len(actual_files),
        "compared_images": len(images),
        "missing_actual": missing_actual,
        "missing_baseline": missing_baseline,
        "threshold_per_channel": threshold,
        "catastrophic_change_percent": max_change_percent,
        "failures": failures,
        "images": images,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--actual", type=Path, required=True)
    parser.add_argument("--diff-dir", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--pixel-threshold", type=int, default=12)
    parser.add_argument("--max-change-percent", type=float, default=98.0)
    args = parser.parse_args()
    if not args.baseline.is_dir() or not args.actual.is_dir():
        parser.error("baseline and actual directories must exist")
    report = compare_directories(
        args.baseline,
        args.actual,
        args.diff_dir,
        args.pixel_threshold,
        args.max_change_percent,
    )
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({key: value for key, value in report.items() if key != "images"}, indent=2))
    for name, result in report["images"].items():
        print(
            f"{name}: changed={result.get('changed_percent', 'n/a')}% "
            f"mean_delta={result.get('mean_channel_delta', 'n/a')}"
        )
    return 1 if report["status"] == "failed" else 0


if __name__ == "__main__":
    raise SystemExit(main())
