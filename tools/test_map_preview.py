"""Regression tests for map preview ground-image path resolution."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
from map_preview import ground_image_path, ground_layers, render_ground


class MapPreviewGroundPathTests(unittest.TestCase):
    def test_honors_explicit_ground_file_override(self) -> None:
        path = ground_image_path("/project", "alborz", {"groundFile": "frostvale_ground.jpg"})
        self.assertEqual(
            path,
            os.path.join("/project", "assets", "art", "Maps", "frostvale_ground.jpg"),
        )

    def test_dedicated_region_ground_art_is_used_instead_of_tiled_terrain(self) -> None:
        root = Path(__file__).resolve().parents[1]
        terrain = json.loads((root / "data/terrain.json").read_text(encoding="utf-8"))
        tiled_maps = terrain.get("maps", {})

        for key in ("village", "forest", "peaks"):
            definition = json.loads(
                (root / "data/Maps" / f"{key}.json").read_text(encoding="utf-8")
            )
            ground_path = Path(ground_image_path(str(root), key, definition))
            self.assertTrue(ground_path.is_file(), f"{key} ground image is missing")
            self.assertEqual(ground_path.suffix.lower(), ".webp" if key == "forest" else ".svg")
            self.assertNotIn(
                key,
                tiled_maps,
                f"{key} has a dedicated painted ground image and must not hide it behind tiled terrain",
            )

    def test_falls_back_to_map_key_ground_file(self) -> None:
        path = ground_image_path("/project", "forest", {"data": {}})
        self.assertEqual(
            path,
            os.path.join("/project", "assets", "art", "Maps", "forest_ground.jpg"),
        )


    def test_dedicated_ground_svgs_match_logical_maps_at_two_x_resolution(self) -> None:
        root = Path(__file__).resolve().parents[1]
        for key in ("village", "forest", "peaks"):
            definition = json.loads(
                (root / "data/Maps" / f"{key}.json").read_text(encoding="utf-8")
            )
            logical = {"village": (900, 650), "forest": (1100, 850), "peaks": (1150, 920)}[key]
            svg_path = root / "assets/art/Maps" / (f"{key}_ground.svg" if key == "forest" else definition["groundFile"])
            svg_root = ET.parse(svg_path).getroot()
            width = int(float(svg_root.attrib["width"].removesuffix("px")))
            height = int(float(svg_root.attrib["height"].removesuffix("px")))
            view_box = [float(value) for value in svg_root.attrib["viewBox"].replace(",", " ").split()]
            self.assertEqual(view_box, [0.0, 0.0, *map(float, logical)])
            self.assertEqual((width, height), (logical[0] * 2, logical[1] * 2))
            self.assertGreaterEqual(len(list(svg_root.iter("{http://www.w3.org/2000/svg}path"))), 20)

    def test_forest_material_matches_reference_geometry_dimensions(self) -> None:
        root = Path(__file__).resolve().parents[1]
        definition = json.loads((root / "data/Maps/forest.json").read_text(encoding="utf-8"))
        self.assertEqual(definition["groundFile"], "forest_ground_material.webp")
        self.assertEqual(definition["groundScale"], 2)
        d = definition["data"]
        with Image.open(ground_image_path(str(root), "forest", definition)) as ground:
            self.assertEqual(ground.format, "WEBP")
            self.assertEqual(ground.size, (int(d["w"]) * 2, int(d["h"]) * 2))
            self.assertGreater(len(ground.getcolors(maxcolors=1_000_000) or []), 1024)

    def test_split_regions_preserve_base_and_extension_pixels_and_approaches(self) -> None:
        root = Path(__file__).resolve().parents[1]
        cases = {
            "village": [(0, 0, 900, 650), (0, 650, 900, 700)],
            "peaks": [(0, 0, 1150, 920), (1150, 0, 1100, 920), (970, 215, 180, 610)],
            "shadowfen": [(0, 0, 1200, 1000), (0, 1000, 1200, 1050), (350, 870, 820, 130)],
        }
        for key, boxes in cases.items():
            with self.subTest(key=key):
                definition = json.loads((root / "data/Maps" / f"{key}.json").read_text())
                layers = ground_layers(str(root), key, definition)
                self.assertEqual([box for _, box, _ in layers], boxes)
                expected = Image.new("RGBA", (definition["data"]["w"], definition["data"]["h"]))
                for _, (x, y, w, h), image in layers:
                    expected.alpha_composite(image.resize((w, h), Image.LANCZOS), (x, y))
                actual = render_ground(str(root), key, definition, 1)
                self.assertEqual(actual.size, expected.size)
                self.assertIsNone(ImageChops.difference(actual, expected).getbbox(alpha_only=False))
                self.assertEqual(actual.getchannel("A").getextrema(), (255, 255))

    def test_split_ground_rejects_missing_or_shifted_extension(self) -> None:
        root = Path(__file__).resolve().parents[1]
        key = "village"
        definition = json.loads((root / "data/Maps/village.json").read_text())
        with tempfile.TemporaryDirectory() as temporary:
            fixture = Path(temporary)
            (fixture / "assets/art/Maps").mkdir(parents=True)
            (fixture / "scenes/maps").mkdir(parents=True)
            for name in ("village_ground.svg", "zabol_south_ground.webp"):
                shutil.copyfile(root / "assets/art/Maps" / name, fixture / "assets/art/Maps" / name)
            scene = fixture / "scenes/maps/village.tscn"
            original = (root / "scenes/maps/village.tscn").read_text()
            scene.write_text(original.split('[node name="SouthDistrictGround"')[0])
            with self.assertRaisesRegex(ValueError, "expected 2"):
                ground_layers(str(fixture), key, definition)
            scene.write_text(original.replace("Vector2(0, 650)", "Vector2(0, 649)"))
            with self.assertRaisesRegex(ValueError, "do not cover"):
                ground_layers(str(fixture), key, definition)

    def test_clean_preview_renders_a_native_logical_size_region(self) -> None:
        root = Path(__file__).resolve().parents[1]
        renderer = root / "tools/map_preview.py"
        with tempfile.TemporaryDirectory() as temp_dir:
            destination = Path(temp_dir) / "village-clean.png"
            result = subprocess.run(
                [sys.executable, str(renderer), "village", str(destination), "--scale", "1.0", "--clean"],
                cwd=root,
                capture_output=True,
                text=True,
                timeout=120,
                check=False,
            )
            self.assertEqual(result.returncode, 0, result.stderr or result.stdout)
            with Image.open(destination) as preview:
                self.assertEqual(preview.size, (900, 1350))
                self.assertGreater(len(preview.getcolors(maxcolors=1_000_000) or []), 64)


if __name__ == "__main__":
    unittest.main()
