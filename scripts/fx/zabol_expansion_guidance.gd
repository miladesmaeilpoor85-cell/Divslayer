extends RefCounted
## South Zabol remains part of village. Existing campaign markers remain
## canonical; only a deliberately selected Measures parcel has a local marker.
const MAP_SIZE := Vector2(900,1350)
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
	return is_instance_valid(world) and world.key=="village" and world.size.y>650.0

static func local_point(hero) -> Dictionary:
	if not is_instance_valid(hero) or hero.dead or not expanded(hero.world):
		return {}
	# An offered/active Rostam lesson remains the real tracked objective,
	# even when the player explores and voluntarily selects a parcel.
	if Game.Tut.active() or not Game.Tut.target().is_empty():
		return {}
	var ctl = hero.world.get("measures")
	if not is_instance_valid(ctl) or not ctl.active():
		return {}
	var target: Dictionary = ctl.target().duplicate()
	if not target.get("measures_activity",false):
		return {}
	target["exit"] = false
	return target

static func hud_text(hero) -> String:
	if local_point(hero).is_empty():
		return ""
	var ctl = hero.world.measures
	var target: Dictionary = ctl.target()
	if target.get("pos",Vector2.ZERO)==Vector2(450,1150):
		return Game.t("Measures recorded\nTalk to the inspector","سنجش‌ها ثبت شد\nبا بازرس گفت‌وگو کن")
	if str(ctl.selected).is_empty():
		return ""
	if target.get("pos",Vector2.ZERO)!=Vector2(450,940):
		return Game.t("Measure recorded\nSelect the next parcel","سنجش ثبت شد\nبستهٔ بعدی را انتخاب کن")
	var parcel := str(ctl.parcel_name(str(ctl.selected)))
	# Actual scale state only: no inferred answer or auto-chosen weights.
	var count := int(ctl.weight_selected.size())
	var state := Game.t("too light","سبک")
	match str(ctl.balance_state()):
		"heavier": state = Game.t("too heavy","سنگین")
		"balanced": state = Game.t("balanced","متعادل")
		"empty": state = Game.t("empty","خالی")
	return Game.t("Measures · Parcel %s\nWeights: %d · %s" % [parcel,count,state],
		"سنجش · بستهٔ %s\nوزنه‌ها: %s · %s" % [parcel,Game.num(count),state])

static func _load_geometry() -> void:
	if not _walls.is_empty():
		return
	var data: Dictionary = Game.map_data("village").get("data",{})
	for w in data.get("walls",[]):
		_walls.append(Rect2(float(w["x"]),float(w["y"]),float(w["w"]),float(w["h"])))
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
	for y in 44:
		for x in 30:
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
