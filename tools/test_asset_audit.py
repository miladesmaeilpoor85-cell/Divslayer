import base64
import csv
import struct
import tempfile
import unittest
from pathlib import Path

from asset_audit import audit_repository, image_dimensions


def png_bytes(width=2, height=3):
    signature = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", width, height) + b"\x08\x06\x00\x00\x00" + bytes(4)
    iend = struct.pack(">I", 0) + b"IEND" + b"\xaeB\x60\x82"
    return signature + ihdr + iend


def svg_bytes(width=8, height=9):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}"></svg>').encode()


def jpeg_bytes(width=4, height=5):
    frame = bytes([8]) + height.to_bytes(2, "big") + width.to_bytes(2, "big") + bytes([1, 1, 0x11, 0])
    return b"\xff\xd8\xff\xc0" + (11).to_bytes(2, "big") + frame + b"\xff\xd9"


def webp_vp8x_bytes(width=6, height=7):
    payload = bytearray(10)
    payload[4:7] = (width - 1).to_bytes(3, "little")
    payload[7:10] = (height - 1).to_bytes(3, "little")
    body = b"WEBP" + b"VP8X" + (10).to_bytes(4, "little") + bytes(payload)
    return b"RIFF" + len(body).to_bytes(4, "little") + body


class AssetAuditTests(unittest.TestCase):
    def make_repo(self):
        temp = tempfile.TemporaryDirectory()
        root = Path(temp.name)
        (root / "assets/art/Enemies").mkdir(parents=True)
        (root / "assets/audio/sfx").mkdir(parents=True)
        (root / "docs").mkdir()
        self.addCleanup(temp.cleanup)
        return root

    def write_registry(self, root, rows):
        with (root / "docs/ASSET_RIGHTS_REGISTER.csv").open("w", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=["asset_path", "commercial_use_status"])
            writer.writeheader()
            writer.writerows(rows)

    def test_reads_png_jpeg_and_webp_dimensions(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            fixtures = {
                "x.png": (png_bytes(2, 3), (2, 3)),
                "x.jpg": (jpeg_bytes(4, 5), (4, 5)),
                "x.webp": (webp_vp8x_bytes(6, 7), (6, 7)),
                "x.svg": (svg_bytes(8, 9), (8, 9)),
            }
            for name, (payload, expected) in fixtures.items():
                path = root / name
                path.write_bytes(payload)
                self.assertEqual(image_dimensions(path), expected)

    def test_svg_viewbox_can_supply_missing_dimensions(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "viewbox.svg"
            path.write_text('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 11 13"></svg>', encoding="utf-8")
            self.assertEqual(image_dimensions(path), (11, 13))

    def test_svg_rejects_active_content(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "unsafe.svg"
            path.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="8" height="9"><script>alert(1)</script></svg>', encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "active SVG content"):
                image_dimensions(path)

    def test_clean_assets_pass_and_unverified_is_only_a_warning(self):
        root = self.make_repo()
        (root / "assets/art/Enemies/a.png").write_bytes(png_bytes())
        (root / "assets/audio/sfx/hit.ogg").write_bytes(b"OggS" + bytes([0]) + bytes(22))
        (root / "assets/fonts/test.woff2").parent.mkdir(parents=True, exist_ok=True)
        (root / "assets/fonts/test.woff2").write_bytes(b"wOF2" + bytes(20))
        self.write_registry(root, [
            {"asset_path": "assets/art/Enemies/a.png", "commercial_use_status": "UNVERIFIED"},
            {"asset_path": "assets/audio/sfx/hit.ogg", "commercial_use_status": "UNVERIFIED"},
            {"asset_path": "assets/fonts/test.woff2", "commercial_use_status": "UNVERIFIED"},
        ])
        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["artwork_files"], 1)
        self.assertEqual(report["audio_files_checked"], 1)
        self.assertTrue(any("UNVERIFIED" in warning for warning in report["warnings"]))


    def test_audio_and_font_must_be_registered(self):
        root = self.make_repo()
        (root / "assets/audio/sfx/hit.ogg").write_bytes(b"OggS" + bytes([0]) + bytes(22))
        font_dir = root / "assets/fonts"
        font_dir.mkdir(parents=True, exist_ok=True)
        (font_dir / "font.woff2").write_bytes(b"wOF2" + bytes(20))
        self.write_registry(root, [])
        report = audit_repository(root)
        self.assertTrue(any("audio file is not registered" in error for error in report["errors"]))
        self.assertTrue(any("font file is not registered" in error for error in report["errors"]))

    def test_packaged_third_party_sfx_coverage(self):
        root = self.make_repo()
        audio = root / "assets/third_party/cc0/sfx/kenney.ogg"
        audio.parent.mkdir(parents=True, exist_ok=True)
        audio.write_bytes(b"OggS" + bytes([0]) + bytes(22))
        self.write_registry(root, [])
        report = audit_repository(root)
        self.assertTrue(any("audio file is not registered: assets/third_party/cc0/sfx/kenney.ogg" in e for e in report["errors"]))
        self.write_registry(root, [{"asset_path": "assets/third_party/cc0/sfx/kenney.ogg", "commercial_use_status": "VERIFIED"}])
        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["registered_audio_files"], 1)
        audio.write_bytes(b"bad")
        self.assertTrue(any("invalid audio file" in e for e in audit_repository(root)["errors"]))
        audio.unlink()
        self.assertTrue(any("rights register points to a missing file" in e for e in audit_repository(root)["errors"]))

    def test_explicit_packaged_shader_model_provenance_coverage(self):
        root = self.make_repo()
        for name in ("shaders/divslayer_combat_sprite.gdshader", "visual3d/pahlavan_original.tscn"):
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"nonempty provenance fixture")
        self.write_registry(root, [])
        report = audit_repository(root)
        self.assertEqual(sum("packaged provenance resource is not registered" in e for e in report["errors"]), 2)
        self.write_registry(root, [{"asset_path": name, "commercial_use_status": "UNVERIFIED"} for name in ("shaders/divslayer_combat_sprite.gdshader", "visual3d/pahlavan_original.tscn")])
        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["registered_packaged_provenance_resources"], 2)
        (root / "visual3d/pahlavan_original.tscn").write_bytes(b"")
        self.assertTrue(any("resource is empty" in e for e in audit_repository(root)["errors"]))

    def test_unregistered_image_fails(self):
        root = self.make_repo()
        (root / "assets/art/Enemies/a.png").write_bytes(png_bytes())
        self.write_registry(root, [])
        report = audit_repository(root)
        self.assertTrue(any("not registered" in error for error in report["errors"]))

    def test_missing_registered_file_fails(self):
        root = self.make_repo()
        self.write_registry(root, [{"asset_path": "assets/art/Enemies/missing.png", "commercial_use_status": "UNVERIFIED"}])
        report = audit_repository(root)
        self.assertTrue(any("missing file" in error for error in report["errors"]))

    def test_corrupt_image_and_audio_fail(self):
        root = self.make_repo()
        (root / "assets/art/Enemies/a.png").write_bytes(b"not a png")
        (root / "assets/audio/sfx/hit.ogg").write_bytes(b"not an ogg")
        self.write_registry(root, [{"asset_path": "assets/art/Enemies/a.png", "commercial_use_status": "UNVERIFIED"}])
        report = audit_repository(root)
        self.assertTrue(any("invalid artwork file" in error for error in report["errors"]))
        self.assertTrue(any("invalid audio file" in error for error in report["errors"]))

    def test_project_icon_outside_art_directory_is_included(self):
        root = self.make_repo()
        (root / "icon.png").write_bytes(png_bytes())
        self.write_registry(root, [{"asset_path": "icon.png", "commercial_use_status": "UNVERIFIED"}])
        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["artwork_files"], 1)

    def test_base64_attack_atlas_parts_reassemble_and_are_registered(self):
        root = self.make_repo()
        payload_dir = root / "assets/art/Heroes/attack_atlas_data/rogue"
        payload_dir.mkdir(parents=True)
        encoded = base64.b64encode(png_bytes(640, 468)).decode("ascii")
        split = len(encoded) // 2
        split -= split % 4
        parts = [encoded[:split], encoded[split:]]
        paths = []
        for index, part in enumerate(parts):
            rel = f"assets/art/Heroes/attack_atlas_data/rogue/part_{index:02d}.b64"
            (root / rel).write_text(part, encoding="ascii")
            paths.append({"asset_path": rel, "commercial_use_status": "UNVERIFIED"})
        self.write_registry(root, paths)

        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["atlas_payload_parts"], 2)
        self.assertEqual(report["atlas_payloads_checked"], 1)
        self.assertEqual(report["registered_atlas_payload_parts"], 2)

    def test_base64_attack_atlas_missing_part_fails(self):
        root = self.make_repo()
        payload_dir = root / "assets/art/Heroes/attack_atlas_data/rogue"
        payload_dir.mkdir(parents=True)
        encoded = base64.b64encode(png_bytes(640, 468)).decode("ascii")
        split = len(encoded) // 2
        split -= split % 4
        parts = [encoded[:split], encoded[split:]]
        paths = []
        for index, part in ((0, parts[0]), (2, parts[1])):
            rel = f"assets/art/Heroes/attack_atlas_data/rogue/part_{index:02d}.b64"
            (root / rel).write_text(part, encoding="ascii")
            paths.append({"asset_path": rel, "commercial_use_status": "UNVERIFIED"})
        self.write_registry(root, paths)

        report = audit_repository(root)
        self.assertTrue(any("missing or out of order" in error for error in report["errors"]))

    def test_base64_warden_and_scout_webp_parts_reassemble_and_are_registered(self):
        root = self.make_repo()
        groups = [
            (
                "assets/art/Enemies/alborzwarden",
                ("part_00.b64", "part_01.b64", "part_02.b64", "part_03.b64"),
                webp_vp8x_bytes(592, 156),
            ),
            (
                "assets/art/Portraits/alborz_scout",
                ("part_00.b64", "part_01.b64", "part_02.b64", "part_03.b64"),
                webp_vp8x_bytes(256, 256),
            ),
        ]
        rows = []
        for directory, names, payload in groups:
            folder = root / directory
            folder.mkdir(parents=True)
            encoded = base64.b64encode(payload).decode("ascii")
            chunk_size = max(4, (len(encoded) // len(names)) // 4 * 4)
            for index, name in enumerate(names):
                part = encoded[index * chunk_size : (index + 1) * chunk_size] if index < len(names) - 1 else encoded[index * chunk_size :]
                rel = f"{directory}/{name}"
                (root / rel).write_text(part, encoding="ascii")
                rows.append({"asset_path": rel, "commercial_use_status": "UNVERIFIED"})
        self.write_registry(root, rows)

        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["base64_art_parts"], 8)
        self.assertEqual(report["base64_art_assets_checked"], 2)
        self.assertEqual(report["registered_base64_art_parts"], 8)

    def test_base64_warden_missing_part_fails(self):
        root = self.make_repo()
        directory = root / "assets/art/Enemies/alborzwarden"
        directory.mkdir(parents=True)
        encoded = base64.b64encode(webp_vp8x_bytes(592, 156)).decode("ascii")
        for name in ("part_00.b64", "part_02.b64"):
            (directory / name).write_text(encoded[:16], encoding="ascii")
        self.write_registry(root, [
            {"asset_path": f"assets/art/Enemies/alborzwarden/{name}", "commercial_use_status": "UNVERIFIED"}
            for name in ("part_00.b64", "part_02.b64")
        ])
        report = audit_repository(root)
        self.assertTrue(any("missing or unexpected" in error for error in report["errors"]))


    def test_scout_portrait_and_webp_parts_coexist_with_audio_and_fonts(self):
        root = self.make_repo()
        scout_svg = root / "assets/art/Portraits/alborz_scout.svg"
        scout_svg.parent.mkdir(parents=True, exist_ok=True)
        scout_svg.write_bytes(svg_bytes(256, 256))

        rows = [
            {"asset_path": "assets/art/Portraits/alborz_scout.svg", "commercial_use_status": "UNVERIFIED"},
        ]
        payload_groups = [
            ("assets/art/Enemies/alborzwarden", webp_vp8x_bytes(592, 156)),
            ("assets/art/Portraits/alborz_scout", webp_vp8x_bytes(256, 256)),
        ]
        for directory, payload in payload_groups:
            folder = root / directory
            folder.mkdir(parents=True, exist_ok=True)
            encoded = base64.b64encode(payload).decode("ascii")
            chunk_size = max(4, (len(encoded) // 4) // 4 * 4)
            for index in range(4):
                part = encoded[index * chunk_size : (index + 1) * chunk_size] if index < 3 else encoded[index * chunk_size :]
                name = f"part_{index:02d}.b64"
                (folder / name).write_text(part, encoding="ascii")
                rows.append({"asset_path": f"{directory}/{name}", "commercial_use_status": "UNVERIFIED"})

        audio = root / "assets/audio/sfx/hit.ogg"
        audio.write_bytes(b"OggS" + bytes([0]) + bytes(22))
        font_dir = root / "assets/fonts"
        font_dir.mkdir(parents=True, exist_ok=True)
        (font_dir / "test.woff2").write_bytes(b"wOF2" + bytes(20))
        rows.extend([
            {"asset_path": "assets/audio/sfx/hit.ogg", "commercial_use_status": "UNVERIFIED"},
            {"asset_path": "assets/fonts/test.woff2", "commercial_use_status": "UNVERIFIED"},
        ])
        self.write_registry(root, rows)

        report = audit_repository(root)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["base64_art_assets_checked"], 2)
        self.assertEqual(report["registered_base64_art_parts"], 8)
        self.assertEqual(report["audio_files_checked"], 1)
        self.assertEqual(report["font_files_checked"], 1)

    def test_path_traversal_is_rejected(self):
        root = self.make_repo()
        self.write_registry(root, [{"asset_path": "assets/art/../../outside.png", "commercial_use_status": "UNVERIFIED"}])
        report = audit_repository(root)
        self.assertTrue(any("unsafe path" in error for error in report["errors"]))


if __name__ == "__main__":
    unittest.main()
