from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from PIL import Image

from visual_regression import compare_directories


class VisualRegressionTests(unittest.TestCase):
    def make_image(self, path: Path, color: tuple[int, int, int]) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.new("RGB", (16, 12), color).save(path)

    def test_identical_screenshots_pass_with_zero_pixel_change(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            baseline, actual = root / "base", root / "head"
            self.make_image(baseline / "village.png", (12, 30, 50))
            self.make_image(actual / "village.png", (12, 30, 50))
            report = compare_directories(baseline, actual, root / "diff")
        self.assertEqual(report["status"], "passed_with_review")
        self.assertEqual(report["images"]["village.png"]["changed_percent"], 0.0)

    def test_small_visual_change_is_reported_but_not_blocked(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            baseline, actual = root / "base", root / "head"
            self.make_image(baseline / "forest.png", (20, 20, 20))
            self.make_image(actual / "forest.png", (20, 20, 20))
            with Image.open(actual / "forest.png") as original:
                image = original.copy()
            image.putpixel((3, 4), (255, 0, 0))
            image.save(actual / "forest.png")
            report = compare_directories(baseline, actual, root / "diff")
            self.assertTrue((root / "diff" / "forest.png").is_file())
        self.assertEqual(report["status"], "passed_with_review")
        self.assertGreater(report["images"]["forest.png"]["changed_percent"], 0.0)

    def test_near_total_frame_change_is_blocked(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            baseline, actual = root / "base", root / "head"
            self.make_image(baseline / "camp.png", (0, 0, 0))
            self.make_image(actual / "camp.png", (255, 255, 255))
            report = compare_directories(baseline, actual, root / "diff", max_change_percent=98.0)
        self.assertEqual(report["status"], "failed")
        self.assertTrue(report["failures"])

    def test_missing_screenshot_is_blocked(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            baseline, actual = root / "base", root / "head"
            self.make_image(baseline / "village.png", (1, 2, 3))
            report = compare_directories(baseline, actual, root / "diff")
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["missing_actual"], ["village.png"])

    def test_dimension_mismatch_is_blocked(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            baseline, actual = root / "base", root / "head"
            self.make_image(baseline / "village.png", (1, 2, 3))
            actual.mkdir()
            Image.new("RGB", (32, 12), (1, 2, 3)).save(actual / "village.png")
            report = compare_directories(baseline, actual, root / "diff")
        self.assertEqual(report["status"], "failed")
        self.assertEqual(report["images"]["village.png"]["status"], "dimension_mismatch")


if __name__ == "__main__":
    unittest.main()
