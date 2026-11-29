from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
MODULE_SPEC = importlib.util.spec_from_file_location(
    "animation_atlas_importer", ROOT / "tools" / "import_animation_atlas.py"
)
assert MODULE_SPEC is not None and MODULE_SPEC.loader is not None
atlas_importer = importlib.util.module_from_spec(MODULE_SPEC)
MODULE_SPEC.loader.exec_module(atlas_importer)

MAGENTA = (255, 0, 255, 255)
DIRECTIONS = ("down", "up", "side")


def build_valid_atlas(path: Path) -> Image.Image:
    """Create a deterministic, synthetic 4x3 atlas with four distinct staff poses."""
    cell_size = 64
    atlas = Image.new("RGBA", (cell_size * 4, cell_size * 3), MAGENTA)
    pose_lines = (
        ((14, 40), (50, 20)),
        ((14, 20), (50, 40)),
        ((32, 10), (32, 52)),
        ((15, 52), (49, 52)),
    )
    for row in range(3):
        for column, (start, end) in enumerate(pose_lines):
            cell = Image.new("RGBA", (cell_size, cell_size), MAGENTA)
            draw = ImageDraw.Draw(cell)
            body_color = (25 + row * 30, 70 + column * 15, 155, 255)
            gold = (238, 190, 75, 255)
            # Fixed head, torso and feet establish a common character silhouette.
            draw.ellipse((28, 8, 36, 16), fill=body_color)
            draw.rectangle((26, 18, 38, 42), fill=body_color)
            draw.rectangle((27, 42, 31, 55), fill=body_color)
            draw.rectangle((33, 42, 37, 55), fill=body_color)
            # A clearly changing staff pose gives adjacent frames real motion.
            draw.line((start, end), fill=gold, width=4)
            draw.ellipse((end[0] - 2, end[1] - 2, end[0] + 2, end[1] + 2), fill=gold)
            atlas.alpha_composite(cell, (column * cell_size, row * cell_size))
    atlas.save(path)
    return atlas


class AnimationAtlasImporterTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "synthetic_atlas.png"

    def tearDown(self) -> None:
        self.temp.cleanup()

    def test_imports_twelve_aligned_transparent_frames(self) -> None:
        build_valid_atlas(self.source)
        output = self.root / "out"
        report = atlas_importer.import_atlas(
            self.source, output, prefix="mage_starter_attack"
        )

        self.assertEqual(report["status"], "passed", report["warnings"])
        self.assertEqual(report["source_dimensions"], [256, 192])
        self.assertEqual(report["output_dimensions"], [640, 468])
        self.assertEqual(report["cell_dimensions"], [160, 156])
        self.assertEqual(report["directions"], list(DIRECTIONS))
        self.assertEqual(report["frames_per_direction"], 4)
        self.assertEqual(len(report["frames"]), 12)
        self.assertTrue(all(not pairs for pairs in report["duplicate_pairs"].values()))

        for direction, ratios in report["adjacent_changed_pixel_ratio"].items():
            self.assertEqual(len(ratios), 3)
            self.assertTrue(
                all(ratio >= 0.025 for ratio in ratios),
                f"{direction} has insufficient adjacent-frame motion: {ratios}",
            )

        packed = Image.open(output / "mage_starter_attack_atlas.png").convert("RGBA")
        self.assertEqual(packed.size, (640, 468))
        for direction in DIRECTIONS:
            feet = []
            for frame_index in range(4):
                frame_path = output / f"{direction}_{frame_index}.png"
                self.assertTrue(frame_path.is_file(), frame_path)
                frame = Image.open(frame_path).convert("RGBA")
                self.assertEqual(frame.size, (160, 156))
                self.assertEqual(frame.getpixel((0, 0))[3], 0)
                bbox = frame.getchannel("A").getbbox()
                self.assertIsNotNone(bbox)
                feet.append(bbox[3])
            self.assertEqual(feet, [150, 150, 150, 150])

    def test_rejects_non_divisible_source_grid(self) -> None:
        Image.new("RGBA", (257, 192), MAGENTA).save(self.source)
        with self.assertRaisesRegex(ValueError, "not divisible into a 4x3 grid"):
            atlas_importer.import_atlas(
                self.source, self.root / "out", prefix="invalid"
            )

    def test_rejects_character_touching_cell_edge_unless_explicitly_allowed(self) -> None:
        atlas = build_valid_atlas(self.source)
        draw = ImageDraw.Draw(atlas)
        # Keep the pose small but make it touch only the left edge. The old
        # oversized-only check incorrectly let this clipped pose pass.
        draw.rectangle((0, 22, 4, 38), fill=(240, 180, 60, 255))
        atlas.save(self.source)

        with self.assertRaisesRegex(ValueError, "down/anticipation: character touches the cell bounds"):
            atlas_importer.import_atlas(
                self.source, self.root / "rejected", prefix="edge_case"
            )

        report = atlas_importer.import_atlas(
            self.source,
            self.root / "allowed",
            prefix="edge_case",
            allow_edge_contact=True,
        )
        self.assertEqual(report["status"], "passed_with_warnings")
        self.assertTrue(
            any("down/anticipation" in warning and "0 px" in warning
                for warning in report["warnings"]),
            report["warnings"],
        )

    def test_global_key_removes_enclosed_key_color_but_edge_mode_preserves_it(self) -> None:
        image = Image.new("RGBA", (12, 12), MAGENTA)
        draw = ImageDraw.Draw(image)
        draw.rectangle((2, 2, 9, 9), fill=(25, 100, 220, 255))
        image.putpixel((5, 5), MAGENTA)

        edge_mode = image.copy()
        atlas_importer._key_connected_background(edge_mode, (255, 0, 255), 0)
        self.assertEqual(edge_mode.getpixel((5, 5))[3], 255)

        global_mode = image.copy()
        atlas_importer._key_global_background(global_mode, (255, 0, 255), 0)
        self.assertEqual(global_mode.getpixel((5, 5))[3], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
