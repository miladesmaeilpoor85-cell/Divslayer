extends Node2D
## The quest compass: a small gold chevron circling the hero that points to where the objective is —
## Zal, the boss to hunt, or the exit that leads towards them (the shortest walk over the
## regions' exits). It hides when the target is on screen or close, and during boss fights.

# From the south entrance, the direct bearing to the west door crosses the
# southwest lava. Aim below it until the hero is clear of its western edge.
# These anchors only guide the on-character arrow; the map still marks the exit.
const PEAKS_SOUTH_APPROACH := Rect2(125.0, 770.0, 510.0, 150.0)
const PEAKS_WEST_DETOUR := Vector2(103.0, 790.0)

# The Sanctum's direct north bearing from the Forest intersects a rock and
# then lava. Go right of the rock, cross the clear gap, then keep left of lava.
const PEAKS_NORTH_APPROACH := Rect2(490.0, 190.0, 155.0, 730.0)
const PEAKS_NORTH_PASS_ROCK := Vector2(615.0, 368.0)
const PEAKS_NORTH_PASS_LAVA := Vector2(528.0, 367.0)
const PEAKS_NORTH_CLEAR_LAVA := Vector2(530.0, 170.0)

# Akvan's direct line from the Vale entrance runs through the west rock and
# central ice. Keep the arrow on the clear bank, not on the frozen crossing.
const VALE_BANK_APPROACH := Rect2(25.0, 450.0, 890.0, 190.0)
const VALE_BANK_EAST := Vector2(930.0, 474.0)
const VALE_RETURN_BANK := Rect2(310.0, 450.0, 870.0, 165.0)
const VALE_RETURN_JOIN := Vector2(895.0, 470.0)
const VALE_BANK_WEST := Vector2(294.0, 474.0)

# From Sorush, use the clear east lane between the inner ice and the column.
# The Wyrm Door remains the minimap target.
const HERO_ARROW_RISE := 17.0
const QarenGuide = preload("res://scripts/fx/qaren_guidance.gd")
const ShadowfenGuide = preload("res://scripts/fx/shadowfen_nursery_guidance.gd")
const PeaksGuide = preload("res://scripts/fx/peaks_ridge_guidance.gd")
const ZabolGuide = preload("res://scripts/fx/zabol_expansion_guidance.gd")
const SANCTUM_WYRM_LANE_X := 760.0
const SANCTUM_WYRM_LANE_TOP := Vector2(760.0, 159.0)

# The Hollow's center is solid rock. Lead from the entry through the west
# grotto instead of pointing through the pillars and central wall.
const HOLLOW_WEST_ENTRY_X := 470.0
const HOLLOW_GROTTO_X := 320.0

var world: Node = null
var point := {}
var _t := 0.0
var _a := 0.0
# Per live map/hero; only armed by entering the opened optional room.
var _reliquary_egress := false
var _display_kind := ""
var local_escort_point := {}
var local_measures_point := {}
var _shadowfen_returning := false
var _peaks_returning := false
var _zabol_returning := false
var _zabol_return_target := ""

func setup(w: Node, parent: Node) -> void:
	world = w
	name = "Compass"
	parent.add_child(self)

## The gallery has several connected corridors. Cache three small reverse
## route fields once from the authored shrine grid so a large-room compass
## never directs the hero through the vault walls or overshoots a doorway.
static var _gallery_routes := {}

static func _lightgallery_guidance(feet: Vector2, target: Dictionary) -> Vector2:
	var destination: Vector2 = target.get("pos", feet)
	var goal := Vector2i(3, 22) # clear cell beside tablet
	match destination:
		Vector2(1340, 155): goal = Vector2i(33, 4)
		Vector2(10, 900): goal = Vector2i(0, 22)
		Vector2(180, 915): pass
		_: return destination
	if not _gallery_routes.has(goal):
		var map := Game.map_data("shrine_crypt_lightgallery")
		var layout: Array = map.get("optionalShrine", {}).get("layout", [])
		if layout.is_empty():
			return destination
		var blocked := {}
		for o in map.get("v16objs", []):
			if o.get("t") != "door" or goal == Vector2i(3, 22):
				blocked[Vector2i(int(o["cx"]), int(o["cy"]))] = true
		var next := {goal: goal}
		var queue: Array[Vector2i] = [goal]
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n: Vector2i = c + dir
				if n.y < 0 or n.y >= layout.size() or n.x < 0 or n.x >= str(layout[n.y]).length():
					continue
				if next.has(n) or blocked.has(n) or str(layout[n.y])[n.x] == "#":
					continue
				next[n] = c
				queue.append(n)
		_gallery_routes[goal] = next
	var route: Dictionary = _gallery_routes[goal]
	# Feet are bottom-pivoted (26x34 body). Aim at y+35, never tile center,
	# so a 40px-high passage clears both sides of the actual collider.
	var c := Vector2i(floori(feet.x / 40.0), floori((feet.y - 0.1) / 40.0))
	if not route.has(c):
		return destination
	if c == goal:
		return destination
	var n: Vector2i = route[c]
	var center := Vector2(c) * 40 + Vector2(20, 35)
	var waypoint := Vector2(n) * 40 + Vector2(20, 35)
	if c.x != n.x and absf(feet.y - center.y) > 2.0:
		waypoint = Vector2(feet.x, center.y)
	elif c.y != n.y and absf(feet.x - center.x) > 4.0:
		waypoint = Vector2(center.x, feet.y)
	return waypoint - Vector2(0, HERO_ARROW_RISE)

## The bazaar uses irregular adobe walls, so the shrine's tile layout is
## insufficient here. Cache a compact 30px graph of clear 26x34-body
## footprints and swept cardinal links. Only the local district uses it.
const CARAVAN_STEP := 30.0
const CARAVAN_OFFSET := Vector2(15, 35)
static var _caravan_walls: Array[Rect2] = []
static var _caravan_nodes := {}
static var _caravan_links := {}
static var _caravan_routes := {}

static func _caravan_feet(cell: Vector2i) -> Vector2:
	return Vector2(cell) * CARAVAN_STEP + CARAVAN_OFFSET

static func _caravan_sweep_clear(a: Vector2, b: Vector2, margin := 1.0) -> bool:
	# A conservative bounding rectangle covers the entire 26x34 body
	# throughout a step, with 1px clearance from authored walls.
	var swept := Rect2(a - Vector2(13, 34), Vector2(26, 34)).merge(Rect2(b - Vector2(13, 34), Vector2(26, 34))).grow(margin)
	if swept.position.x < 0 or swept.position.y < 0 or swept.end.x > 1500 or swept.end.y > 1100:
		return false
	for w in _caravan_walls:
		if swept.intersects(w):
			return false
	return true

static func _build_caravan_routes() -> void:
	var map := Game.map_data("zabol_caravanserai")
	var data: Dictionary = map.get("data", {})
	for w in data.get("walls", []):
		_caravan_walls.append(Rect2(float(w["x"]),float(w["y"]),float(w["w"]),float(w["h"])))
	for y in 36:
		for x in 50:
			var cell := Vector2i(x, y)
			var f := _caravan_feet(cell)
			if _caravan_sweep_clear(f, f):
				_caravan_nodes[cell] = f
	for cell in _caravan_nodes:
		var links: Array[Vector2i] = []
		for direction: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var other: Vector2i = cell + direction
			if _caravan_nodes.has(other) and _caravan_sweep_clear(_caravan_feet(cell), _caravan_feet(other)):
				links.append(other)
		_caravan_links[cell] = links

static func _caravan_guidance(feet: Vector2, target: Dictionary) -> Vector2:
	var destination: Vector2 = target.get("pos", feet)
	if _caravan_nodes.is_empty():
		_build_caravan_routes()
	if _caravan_nodes.is_empty():
		return destination
	if not _caravan_routes.has(destination):
		var goal := Vector2i.ZERO
		var best := INF
		for cell: Vector2i in _caravan_nodes:
			var d := _caravan_feet(cell).distance_squared_to(destination)
			if d < best:
				goal = cell
				best = d
		var steps := {goal: 0}
		var queue: Array[Vector2i] = [goal]
		var index := 0
		while index < queue.size():
			var c := queue[index]
			index += 1
			for n: Vector2i in _caravan_links[c]:
				if not steps.has(n):
					steps[n] = int(steps[c]) + 1
					queue.append(n)
		_caravan_routes[destination] = steps
	var route: Dictionary = _caravan_routes[destination]
	var rounded := Vector2i(((feet - CARAVAN_OFFSET) / CARAVAN_STEP).round())
	var chosen := rounded
	var nearest := INF
	var rank := 999999
	# Select a clear nearby waypoint of strictly lower remaining path cost.
	# Choosing the closest grid center alone would oscillate as the hero moves away.
	for dy in range(-2,3):
		for dx in range(-2,3):
			var c := rounded + Vector2i(dx,dy)
			if not route.has(c):
				continue
			var f := _caravan_feet(c)
			var d := f.distance_squared_to(feet)
			var cost: int = route[c]
			if (cost < rank or (cost == rank and d < nearest)) and _caravan_sweep_clear(feet, f, 0.0):
				chosen = c
				nearest = d
				rank = cost
	if nearest == INF:
		return destination
	if rank == 0 and nearest <= 9.0:
		return destination
	return _caravan_feet(chosen) - Vector2(0, HERO_ARROW_RISE)

## Highland's central rock ridge deliberately divides the tactical routes.
## Build a coarse, body-clear local graph only when a direct bearing is
## blocked. Moving patrol targets are quantized and cached in a bounded
## FIFO, so following an archer cannot grow a route field every frame.
const HIGHLAND_STEP := 40.0
const HIGHLAND_OFFSET := Vector2(20, 38)
const HIGHLAND_CACHE_LIMIT := 8
static var _highland_walls: Array[Rect2] = []
static var _highland_nodes := {}
static var _highland_links := {}
static var _highland_routes := {}
static var _highland_route_order: Array[Vector2i] = []

static func _highland_feet(cell: Vector2i) -> Vector2:
	return Vector2(cell) * HIGHLAND_STEP + HIGHLAND_OFFSET

static func _highland_sweep_clear(a: Vector2, b: Vector2, margin := 1.0) -> bool:
	var swept := Rect2(a - Vector2(13, 34), Vector2(26, 34)).merge(Rect2(b - Vector2(13, 34), Vector2(26, 34))).grow(margin)
	if swept.position.x < 0 or swept.position.y < 0 or swept.end.x > 2000 or swept.end.y > 1500:
		return false
	for wall in _highland_walls:
		if swept.intersects(wall):
			return false
	return true

static func _build_highland_routes() -> void:
	var data: Dictionary = Game.map_data("alborz_highland").get("data", {})
	for w in data.get("walls", []):
		_highland_walls.append(Rect2(float(w["x"]), float(w["y"]), float(w["w"]), float(w["h"])))
	for y in 37:
		for x in 50:
			var cell := Vector2i(x, y)
			var feet := _highland_feet(cell)
			if _highland_sweep_clear(feet, feet):
				_highland_nodes[cell] = feet
	for cell in _highland_nodes:
		var links: Array[Vector2i] = []
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Vector2i = cell + direction
			if _highland_nodes.has(other) and _highland_sweep_clear(_highland_feet(cell), _highland_feet(other)):
				links.append(other)
		_highland_links[cell] = links

static func _highland_guidance(feet: Vector2, target: Dictionary) -> Vector2:
	var destination: Vector2 = target.get("pos", feet)
	if _highland_nodes.is_empty():
		_build_highland_routes()
	if _highland_nodes.is_empty() or _highland_sweep_clear(feet, destination):
		return destination
	var rounded_goal := Vector2i(((destination - HIGHLAND_OFFSET) / HIGHLAND_STEP).round())
	var goal := rounded_goal
	var best := INF
	for dy in range(-3,4):
		for dx in range(-3,4):
			var c := rounded_goal + Vector2i(dx, dy)
			if _highland_nodes.has(c):
				var distance := _highland_feet(c).distance_squared_to(destination)
				if distance < best:
					goal = c
					best = distance
	if best == INF:
		return destination
	if not _highland_routes.has(goal):
		if _highland_route_order.size() >= HIGHLAND_CACHE_LIMIT:
			_highland_routes.erase(_highland_route_order.pop_front())
		var steps := {goal: 0}
		var queue: Array[Vector2i] = [goal]
		var index := 0
		while index < queue.size():
			var current := queue[index]
			index += 1
			for next: Vector2i in _highland_links[current]:
				if not steps.has(next):
					steps[next] = int(steps[current]) + 1
					queue.append(next)
		_highland_routes[goal] = steps
		_highland_route_order.append(goal)
	var route: Dictionary = _highland_routes[goal]
	var rounded := Vector2i(((feet - HIGHLAND_OFFSET) / HIGHLAND_STEP).round())
	var chosen := rounded
	var nearest := INF
	var rank := 999999
	for dy in range(-2,3):
		for dx in range(-2,3):
			var c := rounded + Vector2i(dx,dy)
			if not route.has(c):
				continue
			var f := _highland_feet(c)
			var distance := f.distance_squared_to(feet)
			var cost: int = route[c]
			if (cost < rank or (cost == rank and distance < nearest)) and _highland_sweep_clear(feet, f, 0.0):
				chosen = c
				nearest = distance
				rank = cost
	if nearest == INF or (rank == 0 and nearest <= 9.0):
		return destination
	return _highland_feet(chosen) - Vector2(0, HERO_ARROW_RISE)

## Ice Archive's objective is deliberately local: the mechanism teaches its
## elemental crossings, not an arrow across unfrozen water. The door-open
## vault and the north return have compact dry route fields from live walls.
static var _archive_world_id := 0
static var _archive_routes := {}

static func _archive_feet(cell: Vector2i) -> Vector2:
	return Vector2(cell) * 40.0 + Vector2(20,35)

static func _archive_sweep_clear(a: Vector2, b: Vector2, walls: Array) -> bool:
	var sweep := Rect2(a - Vector2(13,34),Vector2(26,34)).merge(Rect2(b - Vector2(13,34),Vector2(26,34))).grow(0.5)
	if sweep.position.x < 0.0 or sweep.position.y < 0.0 or sweep.end.x > 1800.0 or sweep.end.y > 1280.0:
		return false
	for wall in walls:
		if sweep.intersects(wall):
			return false
	return true

static func _archive_guidance(feet: Vector2, target: Dictionary) -> Vector2:
	var dest: Vector2 = target.get("pos",feet)
	var hero := Game.get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or not is_instance_valid(hero.world) or hero.world.key != "shrine_sanctum_icearchive":
		return dest
	var w: Node = hero.world
	var north := dest.y < 100.0
	# These fields cannot lead across the live water or closed ice gate.
	if (north and feet.y >= 282.0) or (not north and feet.y < 1080.0):
		return dest
	if _archive_world_id != w.get_instance_id():
		_archive_world_id = w.get_instance_id()
		_archive_routes.clear()
	var walls: Array = w.wall_rects
	var exit := bool(target.get("exit",false))
	# Approach the altar's west side, not its solid footprint.
	var approach := dest if exit else Vector2(1500,1155)
	var route_key := str(dest)
	if not _archive_routes.has(route_key):
		var nodes := {}
		var first_y := 0 if north else 27
		var last_y := 7 if north else 32
		var goal := Vector2i.ZERO
		var best := INF
		for cy in range(first_y,last_y):
			for cx in 45:
				var c := Vector2i(cx,cy)
				var p := _archive_feet(c)
				if not _archive_sweep_clear(p,p,walls):
					continue
				nodes[c] = p
				var distance := p.distance_squared_to(approach)
				if distance < best:
					best = distance
					goal = c
		if best == INF:
			return dest
		var distance_map := {goal:0}
		var queue: Array[Vector2i] = [goal]
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var n: Vector2i = c + dir
				if nodes.has(n) and not distance_map.has(n) and _archive_sweep_clear(nodes[c],nodes[n],walls):
					distance_map[n] = int(distance_map[c]) + 1
					queue.append(n)
		_archive_routes[route_key] = {"nodes":nodes,"dist":distance_map,"goal":goal}
	var field: Dictionary = _archive_routes[route_key]
	var nodes: Dictionary = field["nodes"]
	var ranks: Dictionary = field["dist"]
	var goal: Vector2i = field["goal"]
	var target_feet: Vector2 = nodes[goal]
	# A directly clear approach is preferred; near the open stair the real
	# exit glyph takes over smoothly, and the altar remains a Talk target.
	if feet.distance_to(target_feet) <= 14.0:
		return dest
	if _archive_sweep_clear(feet,target_feet,walls):
		return target_feet - Vector2(0,HERO_ARROW_RISE)
	var best := INF
	var waypoint := feet
	var rank := 999999
	# Keep per-frame work bounded regardless of dungeon size.
	var local := Vector2i(floori(feet.x / 40.0), floori((feet.y - 0.1) / 40.0))
	for dy in range(-2,3):
		for dx in range(-2,3):
			var c := local + Vector2i(dx,dy)
			if not ranks.has(c):
				continue
			var p: Vector2 = nodes[c]
			if not _archive_sweep_clear(feet,p,walls):
				continue
			var steps := int(ranks[c])
			var distance := feet.distance_squared_to(p)
			if steps < rank or (steps == rank and distance < best):
				rank = steps
				best = distance
				waypoint = p
	return waypoint - Vector2(0,HERO_ARROW_RISE) if best < INF else dest

## The opened NW reliquary is a small side room, never a new main objective.
## Align the 26px body in its 40px southern opening before crossing the sill.
## From there clear the old west pillar before restoring the ordinary bearing.
static func _reliquary_exit_guidance(feet: Vector2, target: Dictionary) -> Vector2:
	var next := Vector2(60.0, 302.0)
	if feet.y < 155.0:
		next = Vector2(60.0, feet.y) if absf(feet.x - 60.0) > 3.5 else Vector2(60.0, 162.0)
	elif feet.y >= 285.0 and str(target.get("to", "")) == "forest":
		# The old Weight Shrine exit occupies x70..114 at y600; the
		# left lane x25 avoids its trigger, then clears the long wall.
		next = Vector2(25.0, 500.0 if feet.y < 470.0 else 708.0)
	return next - Vector2(0, HERO_ARROW_RISE)


func _update_reliquary_egress(hero: Node, target: Dictionary) -> void:
	var room = world.get("reliquary") if world.key == "dungeon" else null
	if not is_instance_valid(room) or not room.opened or not is_instance_valid(hero) or hero.world != world or hero.dead:
		_reliquary_egress = false
		return
	var feet: Vector2 = hero.global_position
	if feet.x < 80.0 and feet.y <= 80.0:
		_reliquary_egress = true
	elif _reliquary_egress:
		# Manual east egress or leaving the west route naturally hands back
		# the original objective without steering an outside hero inside.
		var limit := 700.0 if str(target.get("to", "")) == "forest" else 285.0
		if feet.x > 95.0 or feet.y >= limit:
			_reliquary_egress = false


static func guidance_position(map_key: String, feet: Vector2, target: Dictionary, reliquary_egress := false) -> Vector2:
	if map_key == "dungeon" and reliquary_egress:
		return _reliquary_exit_guidance(feet, target)
	if map_key == "shrine_sanctum_icearchive":
		return _archive_guidance(feet,target)
	if map_key == "alborz_highland":
		return _highland_guidance(feet, target)
	if map_key == "zabol_caravanserai":
		return _caravan_guidance(feet, target)
	if map_key == "shrine_crypt_lightgallery":
		return _lightgallery_guidance(feet, target)
	# Return to the southern supplies after leaving the grove or detouring.
	# Avoid leading the hero through the two massive tree walls.
	if map_key == "forest_glen" and target.get("kind") == "pickup" and feet.y < 1040:
		if feet.x < 675:
			return Vector2(630,1090)
		if feet.x > 1350:
			return Vector2(1390,1090)
		return Vector2(630 if feet.x < 1010 else 1390, feet.y)
	if map_key == "forest_glen" and target.get("pos") == Vector2(1740,725):
		if feet.y < 440 and feet.x < 1380:
			return Vector2(1430,300)
		if feet.y > 1030 and feet.x < 1380:
			return Vector2(1430,1150)
	if map_key == "forest_glen" and target.get("kind") == "exit":
		if feet.x > 660 and feet.x < 1380 and feet.y < 445:
			return Vector2(650,400)
		if feet.x > 660 and feet.x < 1380 and feet.y > 1015:
			return Vector2(650,1070)
	# The Weight Shrine returns west of the long wall. Lead along its
	# southern edge before pointing up to the inscription.
	if map_key == "dungeon" and target.get("kind") == "quest_point" and target.get("pos") == Vector2(760, 540):
		if Rect2(74, 690, 282, 40).has_point(feet):
			return Vector2(365, 690)
	# From the upper-east gallery, take the clear end of the long wall
	# before turning toward the existing Forest exit.
	if map_key == "dungeon" and target.get("to") == "forest":
		if Rect2(804.0, 300.0, 126.0, 154.0).has_point(feet):
			if feet.x < 845.0:
				return Vector2(850.0, feet.y - HERO_ARROW_RISE)
			return Vector2(maxf(feet.x, 850.0), 459.0 - HERO_ARROW_RISE)
	# The first Forest bearing from Zabol crosses the optional shrine
	# portal. Guide below its approach; the real wagon stays on the map.
	if map_key == "forest" and target.get("kind") == "quest_point" and target.get("pos") == Vector2(760, 560):
		if Rect2(42, 300, 253, 153).has_point(feet):
			return Vector2(286, 443)
	# A saved hero may recover on the north/east side of the solid wagon.
	# Lead outside the chassis, then through the gap above the southeast oak.
	if map_key == "forest" and target.get("kind") == "quest_point" and target.get("pos") == Vector2(760, 560):
		if Rect2(800, 425, 43.5, 35).has_point(feet):
			return Vector2(844.0, feet.y - HERO_ARROW_RISE)
		if Rect2(843, 420, 35, 123.5).has_point(feet):
			return Vector2(844.0, 545.0 - HERO_ARROW_RISE)
	# The new nearby-stone suggestion from the caravan must skirt the
	# southeast oak rather than taking the direct bearing through its trunk.
	if map_key == "forest" and target.get("kind") == "quest_point":
		if target.get("pos") == Vector2(950, 730) and Rect2(720, 520, 113, 140).has_point(feet):
			return Vector2(805.0, 665.0 - HERO_ARROW_RISE)
		if target.get("pos") == Vector2(760, 560) and Rect2(832, 640, 175, 151).has_point(feet):
			return Vector2(805.0, maxf(feet.y, 665.0) - HERO_ARROW_RISE)
	# After the second clue, take the clear central Forest lane from the
	# wagon or the south-east stone. A direct arrow drives into tree trunks.
	# Leave the minimap marker on the real north gate.
	if map_key == "forest" and target.get("kind") == "exit" and target.get("pos") == Vector2(560.0, 10.0):
		# Clear the south-east oak before turning north-west.
		if Rect2(832.0, 660.0, 163.0, 130.0).has_point(feet):
			return Vector2(805.0, feet.y - HERO_ARROW_RISE)
		if Rect2(575.0, 510.0, 257.0, 280.0).has_point(feet):
			return Vector2(560.0, 500.0)
	# From the Crypt exit, pass south of the west oak before cutting
	# toward Zabol. Keep the actual west exit marked on the minimap.
	if map_key == "forest" and target.get("to") == "village" and Rect2(255.0, 72.0, 326.0, 178.0).has_point(feet):
		return Vector2(270.0, 252.0)
	# From the eastern trailhead, pass north of the plane tree before
	# rejoining the existing westbound Forest route.
	if map_key == "forest" and target.get("to") == "village":
		if Rect2(810.0, 382.0, 270.0, 160.0).has_point(feet):
			return Vector2(maxf(feet.x - 25.0, 826.0), 352.0)
		if Rect2(752.0, 344.0, 328.0, 38.0).has_point(feet):
			return Vector2(730.0, 348.0)
	# From Zal's side of Zabol's well, clear its west edge before
	# turning down toward Jamshid. The final target is still his NPC.
	if map_key == "village" and target.get("kind") == "npc" and target.get("pos") == Vector2(213.0, 504.0):
		# From the east gate, pass the other side of the well: round its
		# south edge before turning west toward Jamshid.
		if Rect2(505.0, 310.0, 375.0, 205.0).has_point(feet):
			return Vector2(maxf(feet.x - 140.0, 518.0), 518.0)
		if Rect2(394.0, 306.0, 131.0, 89.0).has_point(feet):
			return Vector2(385.0, 347.0)
	# From Jamshid, get above the village well before turning east.
	if map_key == "village" and target.get("to") == "forest" and Rect2(225.0, 386.0, 180.0, 164.0).has_point(feet):
		return Vector2(379.0, 356.0)
	# Pass south of the shrine entrance and first Forest tree, then north of the second.
	if map_key == "forest" and target.get("to") == "peaks":
		if Rect2(41.0, 295.0, 363.0, 159.0).has_point(feet):
			return Vector2(260.0, 443.0)
		if Rect2(404.0, 349.0, 421.0, 115.0).has_point(feet):
			return Vector2(830.0, 360.0)
	# Pulad's approach passes above the western buttress and below the
	# central one. The two solid walls sit on the straight bearing.
	if map_key == "emberforge" and target.get("kind") == "boss" and target.get("pos") == Vector2(643.0, 950.0):
		if Rect2(31.0, 505.0, 176.0, 123.0).has_point(feet):
			return Vector2(227.0, 574.0)
		if Rect2(207.0, 550.0, 307.0, 232.0).has_point(feet):
			return Vector2(403.0, 797.0)
	# Reverse through the southwest Forge passage. The straight arrow
	# crosses a timed vent and hugs the western buttress. Align in the
	# narrow gap between x=190 and x=230 before heading north.
	if map_key == "emberforge" and target.get("to") == "peaks":
		# From the south arena, pass below its vent before going up the
		# lane between the bench and the vent's west edge.
		if Rect2(478.0, 951.0, 270.0, 29.0).has_point(feet):
			return Vector2(452.0, feet.y - HERO_ARROW_RISE)
		if Rect2(425.0, 830.0, 76.0, 154.0).has_point(feet):
			return Vector2(450.0, 784.0)
		if feet.x >= 216.0 and Rect2(201.0, 782.0, 320.0, 48.0).has_point(feet):
			return Vector2(210.0, 787.0)
		if Rect2(196.0, 590.0, 26.0, 240.0).has_point(feet):
			return Vector2(210.0, 550.0)
	if map_key == "peaks":
		var exit_key: String = target.get("to", "")
		# From the Forest arrival, clear the southern rock before turning
		# up to the Forge door. Keep the optional entrance on the minimap.
		if exit_key == "emberforge" and Rect2(520.0, 855.0, 199.0, 63.0).has_point(feet):
			return Vector2(724.0, 867.0)
		# The north-east pass has a clear eastern lane. The diagonal from
		# the Forest cuts the last lava pool even if it avoids the rocks.
		if exit_key == "alborz" or target.get("pos") == Vector2(990.0, 10.0):
			if Rect2(565.0, 679.0, 70.0, 230.0).has_point(feet):
				return Vector2(599.0, 650.0)
			if Rect2(565.0, 642.0, 410.0, 37.0).has_point(feet):
				return Vector2(983.0, 652.0)
		if exit_key == "shadowfen" and PEAKS_SOUTH_APPROACH.has_point(feet):
			return PEAKS_WEST_DETOUR
		if exit_key == "sanctum" and PEAKS_NORTH_APPROACH.has_point(feet):
			if feet.y > 394.0 and feet.x > 544.0:
				return PEAKS_NORTH_PASS_ROCK
			if feet.y >= 354.0 and feet.y <= 394.0 and feet.x > 544.0:
				return PEAKS_NORTH_PASS_LAVA
			if feet.y <= 394.0 and feet.x <= 544.0:
				return PEAKS_NORTH_CLEAR_LAVA
	if map_key == "frostvale" and target.get("kind") == "boss" and VALE_BANK_APPROACH.has_point(feet):
		if feet.y > 499.0:
			return Vector2(maxf(feet.x, 350.0), VALE_BANK_EAST.y)
		return VALE_BANK_EAST
	# After Akvan, lead back over the same bank before pointing to the west exit.
	if map_key == "frostvale" and target.get("to") == "sanctum" and VALE_RETURN_BANK.has_point(feet):
		if feet.x >= 915.0:
			return VALE_RETURN_JOIN
		if feet.y > 499.0:
			return Vector2(feet.x, VALE_RETURN_JOIN.y)
		return VALE_BANK_WEST
	# After a north-side White Div finish, pass east of the inner ice
	# and below the outer pillar before pointing to Frostvale. The
	# on-character arrow moves; the actual exit and map pin do not.
	if map_key == "sanctum" and target.get("to") == "frostvale":
		if Rect2(674.0, 130.0, 84.0, 70.0).has_point(feet):
			return Vector2(760.0, feet.y - HERO_ARROW_RISE)
		if Rect2(758.0, 130.0, 12.0, 357.0).has_point(feet):
			return Vector2(760.0, 495.0 - HERO_ARROW_RISE)
	# From the vault, stay in the clear eastern aisle until below the
	# middle pillars before turning toward Sorush. Keep his actual map pin.
	if map_key == "sanctum" and target.get("kind") == "npc" and target.get("pos") == Vector2(613.0, 534.0):
		if Rect2(1112.0, 40.0, 54.0, 446.0).has_point(feet):
			return Vector2(feet.x, 511.0 - HERO_ARROW_RISE)
	if map_key == "sanctum" and target.get("to") == "wyrmhollow":
		if Rect2(560.0, 485.0, 196.0, 105.0).has_point(feet):
			return Vector2(SANCTUM_WYRM_LANE_X, feet.y - HERO_ARROW_RISE)
		if Rect2(752.0, 193.0, 23.0, 397.0).has_point(feet):
			return SANCTUM_WYRM_LANE_TOP
	if map_key == "wyrmhollow" and target.get("kind") == "boss" and feet.x <= 675.0:
		if feet.y < 164.0 and feet.x >= 551.0:
			return Vector2(585.0, 174.0)
		if feet.y < 204.0 and feet.x > 474.0:
			return Vector2(HOLLOW_WEST_ENTRY_X, 160.0)
		if feet.y < 327.0 and feet.x > 447.0:
			return Vector2(HOLLOW_WEST_ENTRY_X, 349.0)
		if feet.y >= 318.0 and feet.y < 340.0 and feet.x > 327.0:
			return Vector2(HOLLOW_GROTTO_X, 313.0)
		if feet.x <= 335.0 and feet.y >= 298.0 and feet.y < 767.0:
			return Vector2(HOLLOW_GROTTO_X, 800.0)
	# After victory, reverse the west grotto route. Clearing the lower rock
	# before turning north also works from the east half of the lair.
	if map_key == "wyrmhollow" and target.get("to") == "sanctum":
		if feet.y >= 750.0 and feet.x > 332.0:
			if feet.y < 790.0:
				return Vector2(feet.x, 799.0)
			return Vector2(HOLLOW_GROTTO_X, feet.y - HERO_ARROW_RISE)
		if feet.x <= 336.0 and feet.y > 335.0:
			return Vector2(HOLLOW_GROTTO_X, 305.0)
		if feet.y >= 312.0 and feet.x < 466.0:
			return Vector2(HOLLOW_WEST_ENTRY_X, 313.0)
		if feet.y > 189.0 and feet.x <= 520.0:
			return Vector2(HOLLOW_WEST_ENTRY_X, 157.0)
		if feet.y >= 145.0 and feet.x < 575.0:
			return Vector2(585.0, 164.0)
	# From the Hollow's stairs, pass above the west columns, then down
	# between the permanent ice and the west shrine.
	if map_key == "sanctum" and target.get("to") == "peaks":
		if feet.y < 115.0 and feet.x > 281.0:
			return Vector2(276.0, feet.y - HERO_ARROW_RISE)
		if Rect2(260.0, 60.0, 33.0, 452.0).has_point(feet):
			return Vector2(276.0, 512.0)
		if Rect2(214.0, 506.0, 78.0, 29.0).has_point(feet):
			return Vector2(214.0, 501.0)
	# Reverse the north approach: skirt lava on the west and the rock
	# below it on the east instead of steering straight down the middle.
	if map_key == "peaks" and target.get("to") == "forest":
		if Rect2(490.0, 60.0, 145.0, 304.0).has_point(feet):
			return Vector2(530.0, 365.0)
		if Rect2(490.0, 364.0, 111.0, 29.0).has_point(feet):
			return Vector2(615.0, 352.0)
		if Rect2(600.0, 360.0, 54.0, 178.0).has_point(feet):
			return Vector2(615.0, 543.0)
	# Cut above the pine on the forest road, not through its trunk.
	if map_key == "forest" and target.get("to") == "village":
		if Rect2(397.0, 291.0, 101.0, 118.0).has_point(feet):
			return Vector2(maxf(feet.x, 417.0), 254.0)
		if Rect2(332.0, 239.0, 166.0, 53.0).has_point(feet):
			return Vector2(322.0, 261.0)
	# From the west road to the Peaks, pass north of the plane tree.
	if map_key == "forest" and target.get("to") == "peaks":
		if Rect2(657.0, 392.0, 88.0, 102.0).has_point(feet):
			return Vector2(minf(feet.x, 723.0), 365.0)
		if Rect2(657.0, 349.0, 151.0, 43.0).has_point(feet):
			return Vector2(817.0, 365.0)
	# After Kondrow, the straight line from the west can hit the camp's
	# southern rocks. Use the clear band north of the camp and the lava.
	if map_key == "damavand" and target.get("pos") == Vector2(1145.0, 830.0):
		if Rect2(395.0, 698.0, 79.0, 210.0).has_point(feet):
			return Vector2(374.0, feet.y - HERO_ARROW_RISE)
		if Rect2(333.0, 687.0, 62.0, 221.0).has_point(feet):
			return Vector2(374.0, 650.0)
		if Rect2(333.0, 629.0, 671.0, 58.0).has_point(feet):
			return Vector2(1014.0, 650.0)
		if Rect2(1004.0, 629.0, 39.0, 124.0).has_point(feet):
			return Vector2(1014.0, 748.0)
	# Return from the temple to Qaren on the same clear band. The
	# southern direct bearing points into a rock beside a lava pool.
	if map_key == "damavand" and target.get("pos") == Vector2(390.0, 830.0):
		if Rect2(1025.0, 748.0, 200.0, 110.0).has_point(feet):
			return Vector2(1014.0, feet.y - HERO_ARROW_RISE)
		if Rect2(990.0, 682.0, 35.0, 176.0).has_point(feet):
			return Vector2(1014.0, 650.0)
		if Rect2(380.0, 630.0, 645.0, 52.0).has_point(feet):
			return Vector2(374.0, 650.0)
	# From the west road to the Gate, pass south of the ruined terrace
	# before turning north. The Gate's map marker and collider stay put.
	if map_key == "damavand" and target.get("to") == "zahhakcave":
		if Rect2(205.0, 437.0, 435.0, 63.0).has_point(feet):
			return Vector2(665.0, feet.y - HERO_ARROW_RISE)
	# In the Cave of Chains the central rock divides the entry. Take
	# the west gallery until the hero clears the last interior wall.
	if map_key == "zahhakcave" and target.get("kind") == "boss":
		if Rect2(426.0, 60.0, 245.0, 119.0).has_point(feet):
			return Vector2(417.0, 119.0)
		if Rect2(400.0, 110.0, 33.0, 400.0).has_point(feet):
			return Vector2(417.0, 506.0)
	# Return through the same west gallery; the direct north bearing
	# points at the transverse wall on the arena side.
	if map_key == "zahhakcave" and target.get("to") == "damavand":
		if Rect2(436.0, 510.0, 413.0, 420.0).has_point(feet):
			if feet.y < 550.0:
				return Vector2(feet.x, 543.0)
			return Vector2(417.0, feet.y - HERO_ARROW_RISE)
		if Rect2(398.0, 146.0, 38.0, 784.0).has_point(feet):
			return Vector2(417.0, 118.0)
		if Rect2(398.0, 103.0, 170.0, 43.0).has_point(feet):
			return Vector2(586.0, 118.0)
	# The pass's eastern rock walls form two baffles, with a continuous
	# lane above them. Avoid steering the rescue arrow into either wall.
	if map_key == "alborz" and target.get("pos") == Vector2(239.0, 554.0):
		if Rect2(1015.0, 472.0, 80.0, 143.0).has_point(feet):
			return Vector2(1045.0, 439.0)
		# A fight can pull the hero into the shelter between the two
		# baffles. Rejoin the same north lane before pointing west.
		if Rect2(886.0, 472.0, 88.0, 164.0).has_point(feet):
			return Vector2(clampf(feet.x, 895.0, 960.0), 431.0)
		if Rect2(816.0, 431.0, 280.0, 41.0).has_point(feet):
			return Vector2(810.0, 444.0)
	# Hold south of the west pillar before pointing into the Warden arena.
	if map_key == "alborz_eyrie" and target.get("kind") == "boss":
		if Rect2(260.0, 272.0, 59.0, 170.0).has_point(feet):
			return Vector2(feet.x, 452.0)
		if Rect2(205.0, 440.0, 162.0, 50.0).has_point(feet):
			return Vector2(388.0, 456.0)
	return target["pos"]

func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.3
		point = Game.compass_point(world.key)
	var p = world.get_tree().get_first_node_in_group("player")
	_update_reliquary_egress(p, point)
	local_escort_point = QarenGuide.local_point(p, point)
	local_measures_point = ZabolGuide.local_point(p)
	var display := point if local_escort_point.is_empty() else local_escort_point
	if not local_measures_point.is_empty():
		display = local_measures_point
	var zabol_route := false
	if ZabolGuide.expanded(world) and is_instance_valid(p) and p.world == world:
		var feet: Vector2 = p.global_position
		var target_key := str(point.get("pos",Vector2.ZERO)) + ":" + str(point.get("to",""))
		if feet.y >= 625.0:
			_zabol_returning = true
			_zabol_return_target = target_key
		elif _zabol_returning and (target_key != _zabol_return_target or point.is_empty() or feet.distance_to(point.get("pos",feet)) < 45.0):
			_zabol_returning = false
		zabol_route = _zabol_returning or not local_measures_point.is_empty() or str(display.get("to",""))=="zabol_caravanserai"
	else:
		_zabol_returning = false
	if PeaksGuide.expanded(world) and is_instance_valid(p) and p.world==world:
		if p.global_position.x>=1180.0:
			_peaks_returning=true
		elif _peaks_returning and (display.is_empty() or p.global_position.distance_to(display.get("pos",p.global_position))<45.0):
			_peaks_returning=false
	else:
		_peaks_returning=false
	if ShadowfenGuide.expanded(world) and is_instance_valid(p) and p.world==world:
		if p.global_position.y>=1026.0:
			_shadowfen_returning=true
		elif _shadowfen_returning and (display.is_empty() or p.global_position.distance_to(display.get("pos",p.global_position))<45.0):
			_shadowfen_returning=false
	else:
		_shadowfen_returning=false
	_display_kind = str(display.get("kind", ""))
	var want := 0.0
	if p != null and p.world == world and not p.dead and not display.is_empty() and Game.fight.is_empty() and int(Game.settings.get("compass", 1)) == 1:
		var c: Vector2 = p.global_position + Vector2(0, -HERO_ARROW_RISE)
		var guide := guidance_position(world.key, p.global_position, display, _reliquary_egress)
		if not local_escort_point.is_empty():
			guide = QarenGuide.heading(p.global_position,local_escort_point["guide_goal"]) if bool(local_escort_point["guide_show"]) else c
		elif zabol_route:
			guide = ZabolGuide.heading(p.global_position,display)
		elif _peaks_returning:
			guide = PeaksGuide.heading(p.global_position,display)
		elif _shadowfen_returning:
			guide = ShadowfenGuide.heading(world,p.global_position,display)
		var to: Vector2 = guide - c
		var d := to.length()
		var vp := get_viewport()
		var ct := vp.get_canvas_transform()
		var sp: Vector2 = ct * guide
		var on_screen := Rect2(Vector2(40, 40), vp.get_visible_rect().size - Vector2(80, 80)).has_point(sp)
		if not local_escort_point.is_empty():
			want = 1.0 if bool(local_escort_point["guide_show"]) and d > 3.0 else 0.0
		elif zabol_route or _peaks_returning or _shadowfen_returning:
			var distance: float = p.global_position.distance_to(display.get("guide_feet",display["pos"]))
			want = 1.0 if d > 3.0 and (distance > 42.0 or bool(display["exit"])) else 0.0
		elif display["exit"]:
			want = 1.0 if guide != display["pos"] or d > 80.0 else 0.0
		else:
			want = 1.0 if guide != display["pos"] or (d > 140.0 and not on_screen) else 0.0
		position = c
		rotation = to.angle()
	_a = move_toward(_a, want, dt * 3.0)
	visible = _a > 0.01
	if visible:
		queue_redraw()

func _draw() -> void:
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 220.0)
	var col := Color(1, 0.55, 0.35) if _display_kind == "boss" else Color(1, 0.86, 0.45)
	var r := 44.0 + 3.0 * sin(Time.get_ticks_msec() / 300.0)
	var tip := Vector2(r + 9.0, 0)
	var pts := PackedVector2Array([tip, Vector2(r - 3.0, -8.0), Vector2(r + 1.0, 0), Vector2(r - 3.0, 8.0)])
	var sh := PackedVector2Array()
	for q in pts:
		sh.append(q + Vector2(1.2, 1.6))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.45 * _a))
	draw_colored_polygon(pts, Color(col, _a * pulse))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0.25, 0.15, 0.05, 0.8 * _a), 1.2, true)
