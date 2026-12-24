"""Regression tests for raster and SVG image decoding used by art QA."""
from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from image_assets import open_hero_sheet, open_image
from PIL import Image


class ImageAssetsTests(unittest.TestCase):
    def test_loads_raster_as_detached_rgba(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "sample.png"
            Image.new("RGB", (7, 5), (25, 50, 75)).save(path)
            image = open_image(path)
            self.assertEqual(image.size, (7, 5))
            self.assertEqual(image.mode, "RGBA")
            self.assertEqual(image.getpixel((0, 0)), (25, 50, 75, 255))

    def test_rasterizes_svg_at_authored_canvas_size(self) -> None:
        svg = """<svg xmlns="http://www.w3.org/2000/svg" width="24" height="16" viewBox="0 0 24 16">
        <rect x="2" y="2" width="10" height="8" fill="#d0e0ef"/>
        </svg>"""
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "sample.svg"
            path.write_text(svg, encoding="utf-8")
            image = open_image(path)
            self.assertEqual(image.size, (24, 16))
            self.assertEqual(image.mode, "RGBA")
            self.assertEqual(image.getpixel((4, 4)), (208, 224, 239, 255))
            self.assertEqual(image.getpixel((20, 12))[3], 0)

    def test_pahlavan_runtime_uses_compact_cells_not_legacy_fallback(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            heroes = root / "assets/art/Heroes"
            heroes.mkdir(parents=True)
            small = Image.new("RGBA", (160, 93))
            for row in range(3):
                for col in range(5):
                    small.paste((50 + col * 30, row * 50, 180, 255), (col * 32, row * 31, (col + 1) * 32, (row + 1) * 31))
            small.save(heroes / "warrior_starter_source.webp", lossless=True)
            fallback = heroes / "warrior_starter.png"
            Image.new("RGBA", (800, 468), (255, 0, 0, 255)).save(fallback)
            atlas, actual = open_hero_sheet(root, "warrior_starter", fallback)
            self.assertEqual(actual.name, "warrior_starter_source.webp")
            self.assertEqual(atlas.size, (800, 468))
            for row in range(3):
                for col in range(5):
                    expected = small.crop((col * 32, row * 31, (col + 1) * 32, (row + 1) * 31)).resize((160, 156), Image.Resampling.NEAREST)
                    self.assertEqual(atlas.crop((col * 160, row * 156, (col + 1) * 160, (row + 1) * 156)).tobytes(), expected.tobytes())


if __name__ == "__main__":
    unittest.main()
