"""Draw a map from its data, seen from above, for designing maps (v0.19): the ground, every object sprite at its place,
walls (red), exits (green, with the map they lead to), hazards (orange), NPCs (yellow), enemy spawns (magenta, bosses
bigger), items (cyan), the player start (white) and the lights (faint circles).

    python3 tools/map_preview.py sanctum out.png [--scale 0.5] [--clean]   (--clean: the ground and the objects only)
"""
import json
import os
import re
import sys

from image_assets import open_image
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCALE_SPR = 1.0 / 3.0

def ground_image_path(root: str, key: str, map_definition: dict) -> str:
	"""Resolve the same explicit groundFile override used by the runtime World loader."""
	ground_file = str(map_definition.get("groundFile") or (key + "_ground.jpg"))
	return os.path.join(root, "assets", "art", "Maps", ground_file)


def ground_layers(root: str, key: str, map_definition: dict) -> list[tuple[str, tuple[int, int, int, int], Image.Image]]:
	"""Read the three split backgrounds from their actual Godot scene.

	These map JSON records describe expanded dimensions, but groundFile is only
	the original region's texture. Respect authored position, scale and z order.
	Fail closed if a layer is missing or the authored rectangles leave a gap.
	"""
	if key not in {"village", "peaks", "shadowfen"}:
		raise ValueError(f"{key} does not have a split ground")
	scene = os.path.join(root, "scenes", "maps", key + ".tscn")
	with open(scene, encoding="utf-8") as source:
		text = source.read()
	resources = {rid: path for path, rid in re.findall(
		r'^\[ext_resource type="Texture2D" path="res://(assets/art/Maps/[^"]+)" id="([^"]+)"\]$', text, re.MULTILINE)}
	nodes = re.split(r'^\[node ', text, flags=re.MULTILINE)[1:]
	layers = []
	for order, node in enumerate(nodes):
		header, _, body = node.partition("\n")
		if 'type="Sprite2D"' not in header or 'parent="."' not in header:
			continue
		if not re.search(r'^centered = false$', body, re.MULTILINE):
			raise ValueError(f"{key}: ground Sprite2D must be top-left positioned")
		ref = re.search(r'^texture = ExtResource\("([^"]+)"\)$', body, re.MULTILINE)
		if not ref or ref[1] not in resources:
			raise ValueError(f"{key}: missing ground texture")
		path = resources[ref[1]]
		image = open_image(os.path.join(root, path))
		def vector(name, default, node_body=body):
			match = re.search(r'^' + name + r' = Vector2\(([-.0-9]+), ([-.0-9]+)\)$', node_body, re.MULTILINE)
			return tuple(map(float, match.groups())) if match else default
		x, y = vector("position", (0, 0))
		sx, sy = vector("scale", (1, 1))
		size = (x, y, image.width * sx, image.height * sy)
		if any(v != int(v) for v in size) or sx <= 0 or sy <= 0:
			raise ValueError(f"{key}: ground geometry must resolve to logical integer pixels")
		box = tuple(map(int, size))
		z = re.search(r'^z_index = (-?\d+)$', body, re.MULTILINE)
		layers.append((int(z[1]) if z else 0, order, path, box, image))
	layers.sort(key=lambda layer: layer[:2])
	expected_count = 2 if key == "village" else 3
	if len(layers) != expected_count or not layers:
		raise ValueError(f"{key}: expected {expected_count} authored ground layers")
	W, H = int(map_definition["data"]["w"]), int(map_definition["data"]["h"])
	base = ground_image_path(root, key, map_definition)
	if os.path.normpath(os.path.join(root, layers[0][2])) != os.path.normpath(base):
		raise ValueError(f"{key}: groundFile and base scene background disagree")
	coverage = Image.new("1", (W, H))
	draw = ImageDraw.Draw(coverage)
	for _, _, _, (x, y, w, h), _ in layers:
		if x < 0 or y < 0 or x + w > W or y + h > H or min(w, h) <= 0:
			raise ValueError(f"{key}: ground rectangle outside map")
		draw.rectangle((x, y, x + w - 1, y + h - 1), fill=1)
	if coverage.getextrema() != (1, 1):
		raise ValueError(f"{key}: ground rectangles do not cover the logical map")
	return [(path, box, image) for _, _, path, box, image in layers]


def render_ground(root: str, key: str, map_definition: dict, scale: float) -> Image.Image:
	W, H = int(map_definition["data"]["w"]), int(map_definition["data"]["h"])
	if key in {"village", "peaks", "shadowfen"}:
		ground = Image.new("RGBA", (W, H))
		for _, (x, y, w, h), image in ground_layers(root, key, map_definition):
			ground.alpha_composite(image.resize((w, h), Image.LANCZOS), (x, y))
		return ground.resize((int(W * scale), int(H * scale)), Image.LANCZOS)
	path = ground_image_path(root, key, map_definition)
	if os.path.exists(path):
		return open_image(path).resize((int(W * scale), int(H * scale)), Image.LANCZOS)
	return Image.new("RGBA", (int(W * scale), int(H * scale)), (40, 40, 48, 255))


def map_object_image_path(root: str, sprite_name: str, metadata: dict) -> str:
	"""Resolve the manifest-selected object filename and extension."""
	filename = str(metadata.get("file") or sprite_name)
	extension = str(metadata.get("extension") or "png").lower().lstrip(".")
	if os.path.basename(filename) != filename or extension not in {"png", "jpg", "jpeg", "webp", "svg"}:
		raise ValueError(f"unsafe or unsupported map-object image reference: {sprite_name}")
	return os.path.join(root, "assets", "art", "MapObjects", filename + "." + extension)


def main():
	key, out = sys.argv[1], sys.argv[2]
	sc = float(sys.argv[sys.argv.index("--scale") + 1]) if "--scale" in sys.argv else 0.5
	with open(os.path.join(ROOT, "data", "Maps", key + ".json"), encoding="utf-8") as map_file:
		md = json.load(map_file)
	d = md["data"]
	W, H = int(d["w"]), int(d["h"])
	g = render_ground(ROOT, key, md, sc)
	with open(os.path.join(ROOT, "data", "map_object_sprites.json"), encoding="utf-8") as sprites_file:
		sprites = json.load(sprites_file)
	objs = sorted([o for o in md.get("objects", []) if "sprite" in o], key=lambda o: float(o.get("sort", o["y"])))
	for o in objs:
		m = sprites.get(o.get("sprite", ""))
		if not m:
			continue
		p = map_object_image_path(ROOT, o["sprite"], m)
		im = open_image(p)
		k = SCALE_SPR * sc
		im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
		x = o["x"] * sc - float(m["w"]) * 0.5 * k
		y = o["y"] * sc - float(m["h"]) * (1.0 - float(m["pivot"][1])) * k
		g.alpha_composite(im, (int(x), int(y)))
	if "--clean" in sys.argv:
		g.convert("RGB").save(out)
		print(f"{key} {W}x{H} -> {out} (clean)")
		return
	dr = ImageDraw.Draw(g, "RGBA")
	R = lambda r: [r["x"] * sc, r["y"] * sc, (r["x"] + r["w"]) * sc, (r["y"] + r["h"]) * sc]
	for l in md.get("lights", []) or []:
		r = float(l.get("r", 60)) * sc
		dr.ellipse([l["x"] * sc - r, l["y"] * sc - r, l["x"] * sc + r, l["y"] * sc + r], outline=(255, 240, 160, 60))
	for w in d.get("walls", []):
		dr.rectangle(R(w), outline=(255, 60, 60, 220), fill=(255, 60, 60, 40))
	for h in d.get("hazards", []) or []:
		dr.rectangle(R(h), outline=(255, 150, 40, 255), fill=(255, 150, 40, 60))
	for e in d.get("exits", []):
		dr.rectangle(R(e), outline=(60, 255, 90, 255), fill=(60, 255, 90, 80))
		dr.text((e["x"] * sc + 2, e["y"] * sc + 2), e["to"], fill=(200, 255, 200, 255))
	for n in d.get("npcs", []):
		dr.rectangle([n["x"] * sc, n["y"] * sc, (n["x"] + 26) * sc, (n["y"] + 34) * sc], outline=(255, 230, 60, 255), width=2)
		dr.text((n["x"] * sc, n["y"] * sc - 10), n.get("id", "?"), fill=(255, 240, 120, 255))
	for s in d.get("enemySpawns", []):
		big = s["type"] in ("boss", "boss2", "matriarch", "arbiter", "ignarok", "ancientwyrm", "toadking", "anvilward", "captain", "glaciertitan")
		r = 9 if big else 4
		dr.ellipse([s["x"] * sc - r, s["y"] * sc - r, s["x"] * sc + r, s["y"] * sc + r], outline=(255, 60, 255, 255), width=2)
		if big:
			dr.text((s["x"] * sc + 10, s["y"] * sc), s["type"], fill=(255, 150, 255, 255))
	for it in d.get("items", []) or []:
		dr.rectangle([it["x"] * sc, it["y"] * sc, (it["x"] + 12) * sc, (it["y"] + 12) * sc], outline=(60, 230, 255, 255), width=2)
	ps = d.get("playerStart")
	if ps:
		dr.ellipse([ps["x"] * sc - 5, ps["y"] * sc - 5, ps["x"] * sc + 5, ps["y"] * sc + 5], fill=(255, 255, 255, 255))
	for gr in md.get("grass", []) or []:
		dr.rectangle(R(gr), outline=(120, 255, 120, 160))
	for x in range(0, W, 100):
		dr.text((x * sc + 1, 1), str(x), fill=(255, 255, 255, 160))
	for y in range(0, H, 100):
		dr.text((1, y * sc + 1), str(y), fill=(255, 255, 255, 160))
	g.convert("RGB").save(out)
	print(f"{key} {W}x{H} -> {out}")

if __name__ == "__main__":
	main()
