extends Node2D
## Two banks, one dock, and a wider stone crossing. The same geometry drives drawing and collision.

signal route_changed(route: String)

const ShrineArt = preload("res://scripts/fx/shrine_art.gd")
const SIZE := Vector2(740, 400)
const START := Vector2(108, 253)
const LEVER := Vector2(172, 253)
const SHELTER := Rect2(587, 216, 85, 72)
const RIVER := Rect2(230, 0, 300, 400)
const PIER := Rect2(230, 240, 300, 86)
const STONES := [Rect2(230, 108, 90, 120), Rect2(320, 55, 120, 124), Rect2(440, 108, 90, 120)]

var world: Node2D
var lever: Node2D
var dry_route := "pier"
var switchable := false
var _washed := {"pier": [], "stone": []}

static func layout() -> Dictionary:
	return {"data": {"name": "Shadowfen", "w": SIZE.x, "h": SIZE.y}, "objects": [
		{"sprite": "willow_82", "kind": "willow", "x": 75, "y": 132, "sort": 132},
		{"sprite": "boulders_81", "kind": "boulders", "x": 100, "y": 335, "sort": 335},
		{"sprite": "reeds_102", "kind": "reeds", "x": 218, "y": 200, "sort": 200},
		{"sprite": "reeds_102", "kind": "reeds", "x": 543, "y": 197, "sort": 197},
		{"sprite": "log_93", "kind": "log", "x": 674, "y": 336, "sort": 336},
	]}

func setup(w: Node2D, allow_switching: bool, starting_route: String) -> void:
	world = w
	switchable = allow_switching
	z_index = -6
	var ground := world.get_node("Ground") as Sprite2D
	var bank := AtlasTexture.new()
	bank.atlas = ground.texture
	bank.region = Rect2(40, 135, 635, 765)
	ground.texture = bank
	ground.scale = SIZE / bank.region.size

	for stone in STONES:
		# The dry areas are the holes left between these permanent sections of deep water.
		world._wall(Rect2(stone.position.x, 0, stone.size.x, stone.position.y))
		world._wall(Rect2(stone.position.x, stone.end.y, stone.size.x, PIER.position.y - stone.end.y))
		world._wall(Rect2(stone.position.x, PIER.end.y, stone.size.x, SIZE.y - PIER.end.y))
	var stone_body := _make_water_wall("StoneFlood")
	for stone in STONES:
		_washed["stone"].append(_add_shape(stone_body, stone))
	_washed["pier"].append(_add_shape(_make_water_wall("PierFlood"), PIER))
	_set_dry_route(starting_route)

	lever = Node2D.new()
	lever.name = "FenSluice"
	lever.position = LEVER
	lever.set_meta("name_en", "Sluice")
	lever.set_meta("title_fa", "آب‌بند")
	lever.add_to_group("npcs")
	world.ysort.add_child(lever)
	lever.draw.connect(_draw_sluice)
	_label(Game.t("Sluice", "آب‌بند"), LEVER + Vector2(0, -53))
	_label(Game.t("Stone ford", "گذر سنگی"), Vector2(272, 177))
	_label(Game.t("Pier", "اسکله"), Vector2(305, 312))
	_label(Game.t("Shelter", "پناهگاه"), SHELTER.get_center() + Vector2(0, -54))

func _make_water_wall(wall_name: String) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.name = wall_name
	wall.collision_layer = 1
	wall.collision_mask = 0
	add_child(wall)
	return wall

func _add_shape(wall: StaticBody2D, rect: Rect2) -> CollisionShape2D:
	var block := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	block.shape = shape
	block.position = rect.get_center()
	wall.add_child(block)
	return block

func _set_dry_route(route: String) -> void:
	dry_route = route
	for name in _washed:
		for block in _washed[name]:
			block.set_deferred("disabled", name == route)
	queue_redraw()
	if is_instance_valid(lever):
		lever.queue_redraw()

func route_at(feet: Vector2) -> String:
	if PIER.has_point(feet):
		return "pier"
	for stone in STONES:
		if stone.has_point(feet):
			return "stone"
	return ""

func use(player: CharacterBody2D) -> String:
	if player.dead or player.global_position.distance_to(LEVER) >= 52.0:
		return "out_of_reach"
	if not switchable:
		return "inspected"
	var retiring: Array = [PIER] if dry_route == "pier" else STONES
	for actor in world.ysort.get_children():
		if not (actor is Node2D) or actor == lever:
			continue
		if actor.has_method("body_rect"):
			var body: Rect2 = actor.body_rect()
			for rect in retiring:
				if rect.intersects(body):
					return "occupied"
		elif actor.is_in_group("npcs") and route_at(actor.global_position) == dry_route:
			return "occupied"
	_set_dry_route("stone" if dry_route == "pier" else "pier")
	route_changed.emit(dry_route)
	Sfx.play("latch")
	return "switched"

func _label(words: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = words
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UI.font_bold)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UI.CREAM)
	label.add_theme_stylebox_override("normal", UI.box(Color(0.06, 0.09, 0.07, 0.86), Color(0.68, 0.64, 0.48, 0.6), 1, 7, 6))
	label.z_index = 4
	world.add_child(label)
	label.reset_size()
	label.position = at - label.size * 0.5

func _draw() -> void:
	draw_rect(RIVER, Color("#253a39"))
	for x in range(239, 521, 31):
		for y in range(20 + x % 27, 396, 32):
			draw_line(Vector2(x, y), Vector2(x + 13, y), Color("#445b56"), 2.0, true)
	for x in [RIVER.position.x, RIVER.end.x]:
		draw_line(Vector2(x, 0), Vector2(x, SIZE.y), Color("#101818"), 7.0, true)
		draw_line(Vector2(x, 0), Vector2(x, SIZE.y), Color("#758375"), 2.0, true)
	var shelter := SHELTER.grow(10.0)
	draw_rect(shelter, Color("#393530"))
	draw_rect(shelter.grow(-4.0), Color("#827a58"), false, 2.0)
	for stone in STONES:
		_draw_crossing(stone, false, dry_route == "stone")
	_draw_crossing(PIER, true, dry_route == "pier")

func _draw_crossing(rect: Rect2, wood: bool, is_dry: bool) -> void:
	if not is_dry:
		# The top disappears and a waterline replaces it. These cues survive grayscale and low FX.
		draw_rect(rect, Color("#1e2f30"))
		draw_rect(rect, Color("#73918a"), false, 3.0)
		for x in range(int(rect.position.x) + 10, int(rect.end.x) - 16, 29):
			var y := rect.get_center().y + sin(x) * 10.0
			draw_line(Vector2(x, y), Vector2(x + 15, y), Color("#789389"), 2.0, true)
		return
	draw_rect(rect, Color("#4c3e33") if wood else Color("#4b5345"))
	if wood:
		for x in range(int(rect.position.x), int(rect.end.x), 18):
			var plank := Rect2(x + 1, rect.position.y + 3, minf(16, rect.end.x - x - 1), rect.size.y - 6)
			draw_rect(plank, Color("#a38c63") if x % 3 == 2 else Color("#927858"))
	else:
		for x in range(int(rect.position.x), int(rect.end.x), 30):
			for y in range(int(rect.position.y), int(rect.end.y), 30):
				var paver := Rect2(x + 2, y + 2, minf(27, rect.end.x - x - 2), minf(27, rect.end.y - y - 2))
				if paver.has_area():
					draw_rect(paver, Color("#a8a78c") if y % 4 == 2 else Color("#929780"))
	for y in [rect.position.y + 2, rect.end.y - 3]:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color("#d2c49a"), 2.5, true)

func _draw_sluice() -> void:
	ShrineArt.block(lever, Color("#777664"))
	ShrineArt.lever(lever, Color("#8f8565"), 0.0 if dry_route == "pier" else 1.0)
