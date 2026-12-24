extends Control
const LocalMap = preload("res://scripts/ui/minimap.gd")
## The world map (pause menu → Map): the regions of the HTML game as illustrated tiles (each one's own
## ground in miniature) joined by the roads between them. Regions you have not set foot in stay veiled
## with a "?", the one you stand in has a gold ring and your face, and the quest's goal pulses (a skull for
## a boss, "!" for Zal). The legend names the region under your finger.

const Portrait = preload("res://scripts/ui/portrait.gd")

## where each region sits on the parchment (0..1, a schematic, not to scale); roads come from the exits
const LAYOUT := {
	"trial": Vector2(0.0, 0.0), "dungeon": Vector2(0.333, 0.0), "sanctum": Vector2(0.667, 0.0), "frostvale": Vector2(1.0, 0.0),
	"village": Vector2(0.0, 0.5), "forest": Vector2(0.333, 0.5), "peaks": Vector2(0.667, 0.5), "emberforge": Vector2(1.0, 0.5),
	"camp": Vector2(0.0, 1.0), "shadowfen": Vector2(0.333, 1.0), "damavand": Vector2(0.667, 1.0), "alborz": Vector2(1.0, 1.0),
}

var here := ""
var player: Node = null
var _tex := {}
var picked := ""
signal region_picked(key: String)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(250, 200)       # (v0.27, UX: wider than the screen with the Large interface)

func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

## tile size: as large as the parchment allows (4 columns, 3 rows, room for the names)
func tile() -> Vector2:
	var w: float = min(size.x / 5.0, (size.y - 30.0) / 3.0 * 1.35)
	return Vector2(w, w / 1.45)

func _pos(k: String) -> Vector2:
	var t := tile()
	var m := Vector2(t.x * 0.5 + 10, t.y * 0.5 + 10)
	var area := size - m * 2.0 - Vector2(0, 16)
	return m + LAYOUT[k] * area

func _column_stride() -> float:
	return (size.x - tile().x - 20.0) / 3.0

func _hit_rect(k: String) -> Rect2:
	var t := tile()
	var rect := Rect2(_pos(k) - t * 0.5, t).grow(6.0)
	var overlap := maxf(0.0, rect.size.x - _column_stride() + 1.0) * 0.5
	return rect.grow_individual(-overlap, 0.0, -overlap, 0.0)

## Keep neighboring names inside their columns even in the large interface.
func _caption(k: String) -> Array:
	var nm := Game.map_title(k)
	var c := _pos(k)
	var half_column := _column_stride() * 0.5
	var lo := 3.0 if LAYOUT[k].x == 0.0 else c.x - half_column + 3.0
	var hi := size.x - 3.0 if LAYOUT[k].x == 1.0 else c.x + half_column - 3.0
	var room := hi - lo
	var candidates := [[nm]]
	var best: Array = []
	var smallest := INF
	var words := nm.split(" ", false)
	for i in range(1, words.size()):
		var pair := [" ".join(words.slice(0, i)), " ".join(words.slice(i))]
		var widest := maxf(_name_width(pair[0], 10), _name_width(pair[1], 10))
		if widest < smallest:
			smallest = widest
			best = pair
	if not best.is_empty():
		candidates.append(best)
	for fs in [10, 9, 8, 7]:
		for lines in candidates:
			var runs: Array = []
			for i in lines.size():
				var w := _name_width(lines[i], fs)
				if w > room:
					break
				var x := clampf(c.x - w * 0.5, lo, hi - w)
				runs.append([lines[i], fs, Vector2(x, c.y + tile().y * 0.5 + 11.0 + i * 10.0), w])
			if runs.size() == lines.size():
				return runs
	return []

func _name_width(line: String, fs: int) -> float:
	return UI.font_bold.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

func _ground(k: String) -> Texture2D:
	if not _tex.has(k):
		var ground_file := str(Game.map_data(k).get("groundFile", k + "_ground.jpg"))
		_tex[k] = load(Game.ART + "Maps/" + ground_file)
	return _tex[k]

## the region a map belongs to on the parchment: a shrine shows as its region, the Wyrm's Hollow as the Sanctum (v0.19)
static func region_of(k: String) -> String:
	if LAYOUT.has(k):
		return k
	if k in ["wyrmhollow", "shrine_sanctum_icearchive"]:
		return "sanctum"
	if k == "zahhakcave":
		return "damavand"
	if k in ["forest_glen", "shrine_glen_storehouse"]:
		return "forest"
	if k == "zabol_caravanserai":
		return "village"
	if k == "shadowfen_reedward":
		return "shadowfen"
	if k in ["alborz_eyrie", "alborz_highland"]:
		return "alborz"
	var sd: Dictionary = Game.shrine_def(k)
	return str(sd.get("parent", k)) if not sd.is_empty() else k

static func marker_region(target: Dictionary) -> String:
	var key := str(target.get("map", ""))
	# The eyrie shares Alborz’s tile; other existing quest projections stay unchanged.
	return region_of(key) if key in ["alborz_eyrie", "alborz_highland", "forest_glen", "shrine_glen_storehouse", "shrine_crypt_lightgallery", "shrine_sanctum_icearchive", "zabol_caravanserai", "shadowfen_reedward"] else key

static func visited(k: String) -> bool:
	return Game.state.get("visited", {}).has(k) or k == marker_region({"map": Game.state.get("map", "")})

func _gui_input(ev: InputEvent) -> void:
	var p := Vector2(-1, -1)
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		p = ev.position
	elif ev is InputEventScreenTouch and ev.pressed:
		p = ev.position
	if p.x < 0:
		return
	for k in LAYOUT:
		if _hit_rect(k).has_point(p):
			picked = k
			region_picked.emit(k)
			Sfx.play("ui", -6.0)
			accept_event()
			return

func _draw() -> void:
	draw_style_box(UI.box(Color(0.16, 0.12, 0.085, 0.95), Color(UI.GOLD, 0.4), 1, 10, 0), Rect2(Vector2.ZERO, size))
	# faint parchment grain
	for i in 40:
		var r := Vector2(fmod(i * 97.3, size.x), fmod(i * 53.7, size.y))
		draw_circle(r, 6.0 + fmod(i * 7.0, 10.0), Color(0, 0, 0, 0.04))
	var g := Game.world_graph()
	# roads first
	var drawn := {}
	for k in LAYOUT:
		for e in g.get(k, {}).get("exits", []):
			var to := str(e["to"])
			if not LAYOUT.has(to):
				continue
			var key: String = k + to if k < to else to + k
			if drawn.has(key):
				continue
			drawn[key] = true
			var known: bool = visited(k) or visited(to)
			_road(_pos(k), _pos(to), known)
	var t := Game.quest_target()
	var goal_region := marker_region(t)
	for k in LAYOUT:
		_tile(k, t, goal_region)

func _road(a: Vector2, b: Vector2, known: bool) -> void:
	var n := int(a.distance_to(b) / 9.0)
	for i in n:
		if i % 2 == 0:
			var p0: Vector2 = a.lerp(b, float(i) / n)
			var p1: Vector2 = a.lerp(b, float(i + 1) / n)
			draw_line(p0, p1, Color(0.85, 0.7, 0.42, 0.75 if known else 0.25), 2.5, true)

func _tile(k: String, t: Dictionary, goal_region: String) -> void:
	var c := _pos(k)
	var tl := tile()
	var r := Rect2(c - tl * 0.5, tl)
	var seen := visited(k)
	draw_rect(r.grow(2), Color(0, 0, 0, 0.45))
	var tex := _ground(k)
	if tex:
		var tint := Color(1,1,1) if seen else Color(0.28,0.26,0.24)
		var md: Dictionary = Game.map_data(k) if k in ["village","peaks","shadowfen"] else {}
		var data: Dictionary = md.get("data",{})
		if k=="village" and float(data.get("h",650.0))>650.0:
			var village_size := Vector2(float(data.get("w",900.0)),float(data.get("h",1350.0)))
			if not _tex.has("village_south"):
				_tex["village_south"] = load(Game.ART+"Maps/"+str(md.get("southGroundFile","zabol_south_ground.webp")))
			LocalMap.draw_split_village_ground(self,tex,_tex["village_south"],village_size,r,tint,float(md.get("southGroundY",650.0)))
		elif k=="shadowfen" and float(data.get("h",1000.0))>1000.0:
			var fen_size := Vector2(float(data.get("w",1200.0)),float(data.get("h",2050.0)))
			if not _tex.has("shadowfen_south"):
				_tex["shadowfen_south"] = load(Game.ART+"Maps/"+str(md.get("southGroundFile","shadowfen_south_nursery_ground.webp")))
			LocalMap.draw_split_village_ground(self,tex,_tex["shadowfen_south"],fen_size,r,tint,float(md.get("southGroundY",1000.0)))
		elif k=="peaks" and float(data.get("w",1150.0))>1150.0:
			var peaks_size := Vector2(float(data.get("w",2250.0)),float(data.get("h",920.0)))
			if not _tex.has("peaks_east"):
				_tex["peaks_east"] = load(Game.ART+"Maps/"+str(md.get("eastGroundFile","peaks_east_ridge_ground.webp")))
			LocalMap.draw_split_peaks_ground(self,tex,_tex["peaks_east"],peaks_size,r,tint,float(md.get("eastGroundX",1150.0)))
		else:
			draw_texture_rect(tex,r,false,tint)
	var border := UI.GOLD_HI if k == here else (Color(UI.GOLD, 0.8) if seen else Color(UI.GOLD_DIM, 0.6))
	if k == picked:
		border = Color(1, 1, 1)
	draw_rect(r, border, false, 2.5 if k == here else 1.5)
	if not seen:
		var f: Font = UI.font_bold
		draw_string(f, c + Vector2(-5, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(UI.CREAM, 0.55))
	# region name under the tile (only for places you have been)
	if seen:
		for run in _caption(k):
			draw_string_outline(UI.font_bold, run[2], run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, run[1], 4, Color(0, 0, 0, 0.85))
			draw_string(UI.font_bold, run[2], run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, run[1], UI.GOLD_HI if k == here else UI.CREAM)
	# you are here
	if k == here:
		var pul := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		draw_arc(c, 13.0 + pul * 3.0, 0, TAU, 28, Color(UI.GOLD_HI, 0.9), 2.5, true)
		draw_circle(c, 9.0, Color(0.1, 0.07, 0.05))
		draw_circle(c, 7.0, UI.GOLD_HI)
	# the quest goal
	if goal_region == k:
		var pc := r.position + Vector2(tl.x - 10, 10)
		var pul2 := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
		draw_circle(pc, 10.0 + pul2 * 2.0, Color(0, 0, 0, 0.6))
		var boss: bool = t["kind"] == "boss"
		draw_circle(pc, 9.0, Color(0.85, 0.25, 0.2) if boss else UI.GOLD)
		var ic: Texture2D = UI.icon("skull" if boss else "info", 48)
		if ic:
			draw_texture_rect(ic, Rect2(pc - Vector2(6, 6), Vector2(12, 12)), false, Color(1, 1, 1))
