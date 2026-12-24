"""Load raster and SVG artwork into detached Pillow RGBA images for QA previews."""
from __future__ import annotations

from io import BytesIO
from pathlib import Path

import cairosvg
from PIL import Image


def open_image(path: Path | str) -> Image.Image:
    """Decode an image file, rasterizing SVG at its authored pixel dimensions."""
    source = Path(path)
    if source.suffix.lower() == ".svg":
        payload = cairosvg.svg2png(url=str(source))
        with Image.open(BytesIO(payload)) as opened:
            opened.load()
            return opened.convert("RGBA")

    with Image.open(source) as opened:
        opened.load()
        return opened.convert("RGBA")

def open_hero_sheet(root: Path, key: str, fallback: Path) -> tuple[Image.Image, Path]:
    """Mirror the generated warrior starter atlas, rather than auditing its legacy PNG.

    Godot's warrior_starter_art.gd loads 32x31 cells from the compact WebP and
    expands each one to 160x156 independently using nearest-neighbour sampling.
    The legacy fallback is validated independently whenever present.
    """
    compact = root / "assets/art/Heroes/warrior_starter_source.webp"
    generator = root / "scripts/generated/warrior_starter_art.gd"
    if key != "warrior_starter" or not (compact.exists() or generator.exists()):
        return open_image(fallback), fallback
    source = open_image(compact)
    if source.size != (160, 93):
        raise ValueError(f"{compact.name}: expected compact 160x93 atlas, got {source.size}")
    if fallback.exists() and open_image(fallback).size != (800, 468):
        raise ValueError(f"{fallback.name}: expected legacy 800x468 atlas")
    atlas = Image.new("RGBA", (800, 468))
    for row in range(3):
        for column in range(5):
            cell = source.crop((column * 32, row * 31, (column + 1) * 32, (row + 1) * 31))
            atlas.paste(cell.resize((160, 156), Image.Resampling.NEAREST), (column * 160, row * 156))
    return atlas, compact
