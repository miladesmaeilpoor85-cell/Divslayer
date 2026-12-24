extends Control
## The minimap (the HTML #minimap): the region's ground in miniature with its exits (gold), hazards,
## villagers (gold dots), enemies (red; bosses larger), the quest target pulsing, and the hero as an arrow
## facing where he walks. Redrawn ten times a second. Tap it for the full map.

signal opened

const PeaksGuide = preload("res://scripts/fx/peaks_ridge_guidance.gd")
const ShadowfenGuide = preload("res://scripts/fx/shadowfen_nursery_guidance.gd")
const ZabolGuide = preload("res://scripts/fx/zabol_expansion_guidance.gd")
const VILLAGE_NORTH_HEIGHT := 650.0

var player: Node = null
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

func _gui_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventScreenTouch and ev.pressed)
	if tap:
		accept_event()
		opened.emit()

func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.1
		queue_redraw()

## map -> minimap transform for a region of size `sz` drawn inside `box`
static func fit(sz: Vector2, box: Rect2) -> Array:
	var k: float = min(box.size.x / sz.x, box.size.y / sz.y)
	var o: Vector2 = box.position + (box.size - sz * k) * 0.5
	return [o, k]

func _draw() -> void:
	draw_style_box(UI.box(Color(0.05, 0.035, 0.025, 0.82), Color(0, 0, 0, 0), 0, 8, 0), Rect2(Vector2.ZERO, size))
	if player == null or not is_instance_valid(player) or player.world == null:
		return
	var w: Node = player.world
	draw_region(self, w, Rect2(Vector2(3, 3), size - Vector2(6, 6)), player)
	draw_style_box(UI.box(Color(0, 0, 0, 0), Color(UI.GOLD, 0.75), 2, 8, 0), Rect2(Vector2.ZERO, size))

## Two authored logical ground slices share a single map transform. Never
## stretch the old 900x650 north image over the enlarged 900x1350 region.
static func village_ground_layout(region_size: Vector2, box: Rect2, north_height := VILLAGE_NORTH_HEIGHT) -> Array[Rect2]:
	var f := fit(region_size,box)
	var origin: Vector2=f[0]
	var k: float=f[1]
	var h := clampf(north_height,0.0,region_size.y)
	return [Rect2(origin,Vector2(region_size.x,h)*k),Rect2(origin+Vector2(0,h)*k,Vector2(region_size.x,region_size.y-h)*k)]

static func draw_split_village_ground(ci: CanvasItem, north: Texture2D, south: Texture2D, region_size: Vector2, box: Rect2, tint: Color, north_height := VILLAGE_NORTH_HEIGHT) -> void:
	var rects := village_ground_layout(region_size,box,north_height)
	if is_instance_valid(north):
		ci.draw_texture_rect(north,rects[0],false,tint)
	if is_instance_valid(south):
		ci.draw_texture_rect(south,rects[1],false,tint)

## East ridge and original Peaks share one logical transform; preserve
## the west SVG's aspect and the interior Damavand gate coordinates.
static func peaks_ground_layout(region_size: Vector2, box: Rect2, west_width := 1150.0) -> Array[Rect2]:
	var f := fit(region_size,box)
	var origin: Vector2=f[0]
	var k: float=f[1]
	var w := clampf(west_width,0.0,region_size.x)
	return [Rect2(origin,Vector2(w,region_size.y)*k),Rect2(origin+Vector2(w,0)*k,Vector2(region_size.x-w,region_size.y)*k)]

static func draw_split_peaks_ground(ci: CanvasItem, west: Texture2D, east: Texture2D, region_size: Vector2, box: Rect2, tint: Color, west_width := 1150.0) -> void:
	var rects := peaks_ground_layout(region_size,box,west_width)
	if is_instance_valid(west):
		ci.draw_texture_rect(west,rects[0],false,tint)
	if is_instance_valid(east):
		ci.draw_texture_rect(east,rects[1],false,tint)

## shared with the full map: the region `w` drawn into `box` on canvas item `ci`
static func draw_region(ci: CanvasItem, w: Node, box: Rect2, hero: Node) -> void:
	var f := fit(w.size, box)
	var o: Vector2 = f[0]
	var k: float = f[1]
	var g = w.get_node_or_null("Ground")
	if ZabolGuide.expanded(w):
		var south = w.get_node_or_null("SouthDistrictGround")
		var north_image: Texture2D = g.texture if is_instance_valid(g) else null
		var south_image: Texture2D = south.texture if is_instance_valid(south) else null
		var h: float = south.position.y if is_instance_valid(south) else VILLAGE_NORTH_HEIGHT
		draw_split_village_ground(ci,north_image,south_image,w.size,box,Color(0.82,0.82,0.82),h)
	elif ShadowfenGuide.expanded(w):
		var south = w.get_node_or_null("GroundSouth")
		var north_image: Texture2D = g.texture if is_instance_valid(g) else null
		var south_image: Texture2D = south.texture if is_instance_valid(south) else null
		# Same vertical fit as Zabol, but the old marsh is 1000px tall.
		draw_split_village_ground(ci,north_image,south_image,w.size,box,Color(0.82,0.82,0.82),1000.0)
	elif w.key=="peaks" and w.size.x>1150.0:
		var east = w.get_node_or_null("GroundEast")
		var west_image: Texture2D = g.texture if is_instance_valid(g) else null
		var east_image: Texture2D = east.texture if is_instance_valid(east) else null
		draw_split_peaks_ground(ci,west_image,east_image,w.size,box,Color(0.82,0.82,0.82))
	elif g and g.texture:
		ci.draw_texture_rect(g.texture, Rect2(o, w.size * k), false, Color(0.82, 0.82, 0.82))
	for r in w.wall_rects:
		var rr := Rect2(o + r.position * k, r.size * k)
		if rr.size.x * rr.size.y < box.size.x * box.size.y * 0.5:
			ci.draw_rect(rr, Color(0.12, 0.08, 0.05, 0.28))
	for h in w.hazards:
		var hr: Rect2 = h["rect"]
		var hc := Color(1, 0.45, 0.15, 0.85)
		if h["type"] == "ice":
			hc = Color(0.7, 0.9, 1.0, 0.8)
		elif h["type"] == "poison":
			hc = Color(0.4, 0.85, 0.35, 0.8)
		ci.draw_rect(Rect2(o + hr.position * k, hr.size * k), hc)
	# The timed cinder bridge is not a permanent lava hazard. Its native
	# live phase has a separate fill and a consistent thin danger outline.
	if w.key=="peaks" and w.size.x>1150.0 and is_instance_valid(w.hazard_layer):
		for vent in w.hazard_layer.vents:
			var vr: Rect2 = vent["rect"]
			var rect := Rect2(o+vr.position*k,vr.size*k)
			var color := Color(0.29,0.71,0.69,0.65)
			if bool(vent["warn"]):color=Color(1.0,0.78,0.23,0.9)
			elif bool(vent["hot"]):color=Color(1.0,0.28,0.14,0.9)
			ci.draw_rect(rect,color)
			ci.draw_rect(rect,Color(0.91,0.82,0.68,0.9),false,0.8)
	if ShadowfenGuide.bridge_open(w):
		var bridge:Rect2=ShadowfenGuide.BRIDGE
		ci.draw_rect(Rect2(o+bridge.position*k,bridge.size*k),Color(0.48,0.78,0.55,0.62))
	var cp: Dictionary = Game.compass_point(w.key)
	for a in w.get_tree().get_nodes_in_group("exits"):
		if not a.is_inside_tree() or not w.is_ancestor_of(a):
			continue
		var er: Rect2 = a.get_meta("rect")
		var r2 := Rect2(o + er.position * k, er.size * k)
		r2 = r2.grow_individual(max(0.0, (3.0 - r2.size.x) * 0.5), max(0.0, (3.0 - r2.size.y) * 0.5), max(0.0, (3.0 - r2.size.x) * 0.5), max(0.0, (3.0 - r2.size.y) * 0.5))
		var hot: bool = cp.get("exit", false) and str(cp.get("to", "")) == str(a.get_meta("to"))
		ci.draw_rect(r2, Color(1, 0.85, 0.4) if hot else Color(0.96, 0.83, 0.49, 0.85))
		# The old caravan exit is now inside the expanded village, not a
		# walkable seam between the north and south districts.
		if (ZabolGuide.expanded(w) and str(a.get_meta("to"))=="zabol_caravanserai") or (w.key=="peaks" and w.size.x>1150.0 and str(a.get_meta("to"))=="damavand"):
			ci.draw_arc(r2.get_center(),4.2,0,TAU,16,Color(0.97,0.62,0.30),1.1,true)
	for n in w.get_tree().get_nodes_in_group("npcs"):
		if w.is_ancestor_of(n):
			ci.draw_circle(o + n.global_position * k, 2.6, Color(1, 0.86, 0.45))
			# Both alternative clues remain visible after the first sign. The
			# ordinary pulsing ring below still indicates the suggested one.
			if w.key == "forest" and Game.quest_step("q1") == "forest_clues" \
				and Game.quest_collection("q1", "forest_clues").size() == 1 and n.is_in_group("quest_points"):
				ci.draw_arc(o + n.global_position * k, 5.2, 0.0, TAU, 16, Color(0.95, 0.83, 0.53, 0.85), 1.0, true)
	for e in w.get_tree().get_nodes_in_group("enemies"):
		if e.dead or not w.is_ancestor_of(e):
			continue
		var big: bool = e.boss
		var ep: Vector2 = o + e.center() * k
		if big:
			ci.draw_circle(ep, 4.2, Color(0, 0, 0, 0.6))
			ci.draw_circle(ep, 3.4, Color(1, 0.35, 0.25))
		else:
			ci.draw_circle(ep, 1.9, Color(0.95, 0.3, 0.25))
	# the objective in this region: a pulsing ring
	if not cp.is_empty() and not cp.get("exit", false):
		var tp: Vector2 = o + cp["pos"] * k
		var pul := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
		ci.draw_arc(tp, 4.0 + 3.0 * pul, 0, TAU, 20, Color(1, 0.86, 0.45, 0.9 - 0.5 * pul), 1.5, true)
	# Intentional Measures activity gets a distinct cyan outline on the
	# actual current station; retain the canonical campaign's gold ring.
	var local := ZabolGuide.local_point(hero)
	if not local.is_empty():
		var lp: Vector2 = o + (local["pos"] as Vector2)*k
		ci.draw_arc(lp,5.6,0,TAU,20,Color(0.48,0.95,0.91,0.95),1.4,true)
	# Actual optional spring/valve actors receive a distinct cyan ring;
	# the main boss/exit target still uses the canonical gold marker.
	for station in PeaksGuide.stations(w)+ShadowfenGuide.stations(w):
		ci.draw_arc(o+station.global_position*k,5.6,0,TAU,20,Color(0.48,0.95,0.91,0.95),1.4,true)
	if hero and is_instance_valid(hero) and hero.world == w:
		var hp: Vector2 = o + (hero.global_position + Vector2(0, -17)) * k
		var a: float = hero.facing_vec().angle()
		var tri := PackedVector2Array([hp + Vector2.from_angle(a) * 5.5, hp + Vector2.from_angle(a + 2.4) * 4.0, hp + Vector2.from_angle(a - 2.4) * 4.0])
		ci.draw_circle(hp, 5.0, Color(0, 0, 0, 0.5))
		ci.draw_colored_polygon(tri, Color(1, 1, 1))
		var ol := tri.duplicate()
		ol.append(tri[0])
		ci.draw_polyline(ol, UI.GOLD, 1.0, true)
