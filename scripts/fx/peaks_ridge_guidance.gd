extends RefCounted
## Body-safe route from the eastern ridge back toward the unchanged main
## quest target. Prefer the wide quarry: the timed bridge remains a voluntary
## crossing. All portals except the actual destination are blocked.
const MAP_SIZE := Vector2(2250,920)
const STEP := 30.0
const OFFSET := Vector2(15,35)
const RISE := Vector2(0,17)
const CACHE_LIMIT := 8
static var _walls: Array[Rect2] = []
static var _portals: Array[Dictionary] = []
static var _nodes := {}
static var _links := {}
static var _routes := {}
static var _route_order: Array[Vector2i] = []
static var _goal_hint := ""
static var _goal_cell := Vector2i(-999,-999)
static var _leg_goal := Vector2i(-999,-999)
static var _leg_point := Vector2.ZERO
static var _graph_us := 0

static func expanded(world: Node) -> bool:
	return is_instance_valid(world) and world.key=="peaks" and world.size.x>1150.0

## Use actual live quest actors only. These are informational markers, not
## the campaign objective, and no new quest state is manufactured here.
static func stations(world: Node) -> Array[Node]:
	var out: Array[Node]=[]
	if not expanded(world):
		return out
	for node in world.get_tree().get_nodes_in_group("quest_points"):
		if is_instance_valid(node) and world.is_ancestor_of(node) and str(node.get_meta("point_id","")) in ["peaks_quench_spring","peaks_quench_valve"]:
			out.append(node)
	return out

static func hud_text(hero) -> String:
	if not is_instance_valid(hero) or hero.dead or not expanded(hero.world):
		return ""
	if Game.Tut.active() or not Game.Tut.target().is_empty():
		return ""
	var world: Node=hero.world
	var feet: Vector2=hero.global_position
	if is_instance_valid(world.hazard_layer):
		for vent in world.hazard_layer.vents:
			var r:Rect2=vent["rect"]
			if not r.grow(95).has_point(feet) or feet.y<180 or feet.y>335:
				continue
			if hero.body_rect().intersects(r):
				return Game.t("Cinder bridge\nMove to either dry bank","گذرگاه گدازه\nبه یکی از کناره‌ها برو")
			# The safe-looking crust is not enough: only recommend starting
			# early enough for a slow/sneaking hero to cross the entire band.
			var period:=float(vent["period"])
			var remaining:=period*0.55-fmod(world.hazard_layer.lava_t+float(vent["offset"]),period)
			var far_bank:=r.end.x+15.0 if feet.x<r.get_center().x else r.position.x-15.0
			var crossing_time:=absf(feet.x-far_bank)/86.0+0.25
			if bool(vent["hot"]) or bool(vent["warn"]) or remaining<crossing_time:
				return Game.t("Cinder bridge\nWait on dry stone","گذرگاه گدازه\nروی سنگ خشک صبر کن")
			return Game.t("Cinder bridge\nCold crust: cross now","گذرگاه گدازه\nسرد است؛ عبور کن")
	if feet.x>1180:
		if Game.peaks_quench_open() and Game.peaks_quench_charged():
			return Game.t("Spring charged\nReturn to the King's valve","چشمه آماده است\nبه شیر کنار شاه بازگرد")
		for node in stations(world):
			if str(node.get_meta("point_id",""))=="peaks_quench_spring":
				return Game.t("Eastern ridge\nCold spring · optional aid","یال شرقی\nچشمهٔ سرد؛ کمک اختیاری")
	if feet.distance_to(Vector2(820,190))<78.0 and Game.peaks_quench_open() and Game.peaks_quench_charged() and is_instance_valid(world.peaks_quench):
		if world.peaks_quench.used:
			return Game.t("Water spent\nDefeat the King","آب مصرف شد\nشاه را شکست بده")
		return Game.t("Cold valve ready\nDraw the King nearer","شیر آب آماده است\nشاه را نزدیک کن")
	return ""

static func _load_geometry() -> void:
	if not _walls.is_empty():
		return
	var data: Dictionary = Game.map_data("peaks").get("data",{})
	for w in data.get("walls",[]):
		_walls.append(Rect2(float(w["x"]),float(w["y"]),float(w["w"]),float(w["h"])))
	for h in data.get("hazards",[]):
		_walls.append(Rect2(float(h["x"]),float(h["y"]),float(h["w"]),float(h["h"])))
	for vent in data.get("chLava",[]):
		_walls.append(Rect2(float(vent["x"]),float(vent["y"]),float(vent["w"]),float(vent["h"])))
	for e in data.get("exits",[]):
		_portals.append({"rect":Rect2(float(e["x"]),float(e["y"]),float(e["w"]),float(e["h"])),"to":str(e["to"])})

static func _feet(cell: Vector2i) -> Vector2:
	return Vector2(cell)*STEP+OFFSET

## Body-safe cardinal route graph. Every auto-trigger exit is treated as an
## obstacle unless it is the actual intentional chosen destination.
static func sweep_clear(a: Vector2,b: Vector2,allowed_exit := "",margin := 1.0) -> bool:
	_load_geometry()
	var swept := Rect2(a-Vector2(13,34),Vector2(26,34)).merge(Rect2(b-Vector2(13,34),Vector2(26,34))).grow(margin)
	if swept.position.x<0.0 or swept.position.y<0.0 or swept.end.x>MAP_SIZE.x or swept.end.y>MAP_SIZE.y:
		return false
	for w in _walls:
		if swept.intersects(w):
			return false
	for portal in _portals:
		if allowed_exit!="" and portal["to"]==allowed_exit:
			continue
		if swept.intersects(portal["rect"]):
			return false
	return true

static func _build_graph() -> void:
	var started := Time.get_ticks_usec()
	for y in 30:
		for x in 75:
			var c := Vector2i(x,y)
			var p := _feet(c)
			if sweep_clear(p,p):
				_nodes[c]=p
	for c in _nodes:
		var links: Array[Vector2i]=[]
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n: Vector2i=c+dir
			if _nodes.has(n) and sweep_clear(_nodes[c],_nodes[n]):
				links.append(n)
		_links[c]=links
	_graph_us=Time.get_ticks_usec()-started

static func heading(feet: Vector2,target: Dictionary) -> Vector2:
	var dest: Vector2=target.get("guide_feet",target.get("pos",feet))
	var vent := Rect2(1540,180,80,140)
	if Rect2(feet-Vector2(13,34),Vector2(26,34)).intersects(vent):
		return Vector2(1525 if feet.x<1580 else 1635,clampf(feet.y,216,318))-RISE
	var allowed := str(target.get("to","")) if bool(target.get("exit",false)) else ""
	# An exit's center may be too near the world edge for the entire body to
	# fit at the exact marker, yet intersecting the actual trigger is valid.
	# Clamp only the guidance feet, not the canonical marker.
	dest=dest.clamp(Vector2(14,35),MAP_SIZE-Vector2(14,1))
	if sweep_clear(feet,dest,allowed,0.0):
		return dest-RISE
	if _nodes.is_empty():
		_build_graph()
	var rounded:=Vector2i(((dest-OFFSET)/STEP).round())
	var hint:=str(rounded)+":"+allowed
	var goal:=rounded
	if hint==_goal_hint and _nodes.has(_goal_cell) and sweep_clear(_nodes[_goal_cell],dest,allowed,0.0):
		goal=_goal_cell
	else:
		var nearest:=INF
		for dy in range(-3,4):
			for dx in range(-3,4):
				var c:=rounded+Vector2i(dx,dy)
				if not _nodes.has(c) or not sweep_clear(_nodes[c],dest,allowed,0.0):
					continue
				var distance:=_feet(c).distance_squared_to(dest)
				if distance<nearest:
					nearest=distance
					goal=c
		if nearest==INF:
			return feet-RISE # no honest route found; never point through gate or wall
		_goal_hint=hint
		_goal_cell=goal
	if not _routes.has(goal):
		if _route_order.size()>=CACHE_LIMIT:
			_routes.erase(_route_order.pop_front())
		var ranks:={goal:0}
		var queue:Array[Vector2i]=[goal]
		var head:=0
		while head<queue.size():
			var c:=queue[head]
			head+=1
			for n:Vector2i in _links[c]:
				if not ranks.has(n):
					ranks[n]=int(ranks[c])+1
					queue.append(n)
		_routes[goal]=ranks
		_route_order.append(goal)
	var d:=feet.distance_to(_leg_point)
	if _leg_goal==goal and d>4.0 and d<=STEP*3.0 and sweep_clear(feet,_leg_point,"",0.0):
		return _leg_point-RISE
	var ranks:Dictionary=_routes[goal]
	var start:=Vector2i(((feet-OFFSET)/STEP).round())
	var best:=INF
	var rank:=999999
	var waypoint:=feet
	for dy in range(-2,3):
		for dx in range(-2,3):
			var c:=start+Vector2i(dx,dy)
			if not ranks.has(c):
				continue
			var p:Vector2=_nodes[c]
			var cost:int=ranks[c]
			var distance:=feet.distance_squared_to(p)
			if (cost<rank or (cost==rank and distance<best)) and sweep_clear(feet,p,"",0.0):
				rank=cost
				best=distance
				waypoint=p
	if best<INF:
		_leg_goal=goal
		_leg_point=waypoint
	return waypoint-RISE
