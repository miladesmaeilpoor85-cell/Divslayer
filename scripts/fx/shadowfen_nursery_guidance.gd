extends RefCounted
## Southern nursery remains a voluntary exploration of the same marsh.
## Guidance never changes the canonical campaign marker. It plans only from
## the actual expanded region, using native rectangle geometry and the saved
## sluice state. A restored bridge is usable only after collision is removed.
const MAP_SIZE := Vector2(1200,2050)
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

const BRIDGE := Rect2(420,1090,100,340)
static var _world_id := 0
static var _revision := ""
static var _graph_builds := 0

static func expanded(world: Node) -> bool:
	return is_instance_valid(world) and world.key=="shadowfen" and world.size.y>1000.0

static func bridge_open(world: Node) -> bool:
	if not expanded(world) or not bool(Game.shadowfen_brood_record().get("restored",false)):
		return false
	if not is_instance_valid(world.shadowfen_brood) or not bool(world.shadowfen_brood.bridge_open):
		return false
	# Physics layer changes are deferred by the controller. Never advertise
	# a route during the one-frame gap before the native blocker is removed.
	var body:StaticBody2D=world.shadowfen_brood.bridge_body
	if not is_instance_valid(body) or body.collision_layer!=0:
		return false
	for wall in world.wall_rects:
		if wall==BRIDGE:
			return false
	return true

static func stations(world: Node) -> Array[Node]:
	var out: Array[Node]=[]
	if not expanded(world):
		return out
	for node in world.get_tree().get_nodes_in_group("quest_points"):
		if is_instance_valid(node) and world.is_ancestor_of(node) and str(node.get_meta("point_id","")) in ["shadowfen_brood_west","shadowfen_brood_east","shadowfen_brood_altar"]:
			out.append(node)
	return out

static func hud_text(hero) -> String:
	if not is_instance_valid(hero) or hero.dead or not expanded(hero.world) or hero.global_position.y<1026.0:
		return ""
	if Game.Tut.active() or not Game.Tut.target().is_empty():
		return ""
	if stations(hero.world).is_empty() and not bridge_open(hero.world):
		return ""
	var record:Dictionary=Game.shadowfen_brood_record()
	if bridge_open(hero.world):
		return Game.t("Nursery restored\nCentral boardwalk open","نی‌زار احیا شد\nگذرگاه میانی باز است")
	var count:=int(bool(record.get("west",false)))+int(bool(record.get("east",false)))
	if count==2:
		return Game.t("Two sites recorded\nVisit the sluice altar","هر دو محل ثبت شد\nبه نیایشگاه آب‌بند برو")
	return Game.t("Nursery restoration\nSites recorded: %d / 2"%count,"احیای نی‌زار\nمحل‌های ثبت‌شده: %s از ۲"%Game.num(count))

## Snapshot physical geometry only when a new instance or true restoration
## revision changes. In particular do not remove a wall merely because a
## pending/unpersisted interaction took place.
static func _sync_geometry(world:Node)->void:
	var revision:=str(bridge_open(world))+":"+str(world.wall_rects.size())+":"+str(world.hazards.size())
	var wid:=world.get_instance_id()
	if wid==_world_id and revision==_revision:
		return
	_world_id=wid
	_revision=revision
	_walls.clear()
	_portals.clear()
	_nodes.clear()
	_links.clear()
	_routes.clear()
	_route_order.clear()
	_goal_hint=""
	_goal_cell=Vector2i(-999,-999)
	_leg_goal=Vector2i(-999,-999)
	for wall:Rect2 in world.wall_rects:
		_walls.append(wall)
	for h in world.hazards:
		_walls.append(h["rect"])
	if not bridge_open(world) and not _walls.has(BRIDGE):
		_walls.append(BRIDGE)
	for node in world.get_tree().get_nodes_in_group("exits"):
		if is_instance_valid(node) and world.is_ancestor_of(node):
			_portals.append({"rect":node.get_meta("rect"),"to":str(node.get_meta("to"))})

static func _feet(cell: Vector2i) -> Vector2:
	return Vector2(cell)*STEP+OFFSET

## Body-safe cardinal route graph. Every auto-trigger exit is treated as an
## obstacle unless it is the actual intentional chosen destination.
static func sweep_clear(a: Vector2,b: Vector2,allowed_exit := "",margin := 1.0) -> bool:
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
	for y in 67:
		for x in 40:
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
	_graph_builds+=1

static func heading(world:Node,feet: Vector2,target: Dictionary) -> Vector2:
	_sync_geometry(world)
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
