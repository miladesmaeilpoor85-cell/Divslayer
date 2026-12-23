extends RefCounted
## Local route/readability for Qaren's optional evacuation. This helper never
## changes campaign quest_target/compass_point or the authored escort path.
const STEP := 30.0
const OFFSET := Vector2(15,35)
const RISE := Vector2(0,17)
const CACHE_LIMIT := 8
static var _blocks: Array[Rect2] = []
static var _nodes := {}
static var _links := {}
static var _routes := {}
static var _route_order: Array[Vector2i] = []
# The moving target and current waypoint are reused until they leave the
# bounded cell/leg or cease to be safe. Ordinary frames need no BFS/scans.
static var _goal_hint_key := Vector2i(-999,-999)
static var _goal_hint_cell := Vector2i(-999,-999)
static var _leg_goal := Vector2i(-999,-999)
static var _leg_point := Vector2.ZERO
static var _graph_build_us := 0
static var _route_build_count := 0
static var _goal_scan_count := 0
static var _leg_scan_count := 0

static func controller(hero: Node) -> Node:
	if not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key != "damavand":
		return null
	var ctl = hero.world.get("qaren_evac")
	return ctl if is_instance_valid(ctl) else null

static func local_point(hero: Node, canonical: Dictionary) -> Dictionary:
	var ctl := controller(hero)
	if not is_instance_valid(ctl) or not is_instance_valid(ctl.worker) or ctl.phase not in ["waiting","paused","escort","delivery_wait"]:
		return {}
	# Before the player chooses the rescue, allow only the actual Qaren task
	# to guide toward the worker. Other jewel priorities remain untouched.
	if ctl.phase in ["waiting","paused"] and not bool(canonical.get("qaren_worker",false)):
		return {}
	var point: Dictionary = ctl.target().duplicate()
	if point.is_empty():
		return {}
	var worker_feet: Vector2 = ctl.worker.global_position
	var feet: Vector2 = hero.global_position
	var distance := feet.distance_to(worker_feet)
	var goal := worker_feet
	var show := distance > 47.0
	if ctl.phase == "waiting":
		goal += Vector2(0,40) # approach the waiting worker from the safe south
	elif ctl.phase == "escort" and ctl.reason == "clear" and distance <= 82.0:
		var next: Vector2 = ctl.next_waypoint()
		if feet.distance_to(next) > 25.0:
			goal = next
			show = true
	# The real displayed marker still refers to the actual worker. Only the
	# local on-character arrow uses this body-clear intermediate heading.
	point["exit"] = false
	point["qaren_worker"] = true
	point["guide_goal"] = goal
	point["guide_show"] = show
	return point

static func hud_text(hero: Node) -> String:
	var ctl := controller(hero)
	if not is_instance_valid(ctl):
		return ""
	if ctl.phase == "waiting":
		# Do not replace Kondrow/Temple or another real target while unchosen.
		if not bool(Game.quest_target().get("qaren_worker",false)):
			return ""
		var kills := clampi(int(Game.Ch3.qaren().get("kills",0)),0,10)
		return Game.t("Qaren: %d/10 guards\nor free the worker" % kills,
			"قارن: %s از ۱۰ روزبان\nیا نجات کارگر" % Game.num(kills))
	if ctl.phase == "paused":
		return Game.t("Escort paused\nTalk to the worker","همراهی متوقف است\nبا کارگر گفت‌وگو کن") if bool(Game.quest_target().get("qaren_worker",false)) else ""
	if ctl.phase == "delivery_wait":
		return Game.t("Worker safe\nTalk to finish","کارگر در امان است\nگفت‌وگو کن تا ثبت شود")
	if ctl.phase != "escort":
		return ""
	var title := Game.t("Escort · Short route","همراهی · راه کوتاه") if ctl.route == "short" else Game.t("Escort · South route","همراهی · راه جنوبی")
	if ctl.returning:
		title = Game.t("Escort · Backtracking","همراهی · بازگشت به دوراهی")
	var status := Game.t("Stay with the worker","کنار کارگر بمان")
	match str(ctl.reason):
		"far": status = Game.t("Return to the worker","نزد کارگر برگرد")
		"guard": status = Game.t("Clear nearby guards","روزبان‌های نزدیک را دور کن")
		"blocked": status = Game.t("Path blocked; regroup","راه بسته است؛ کنار هم بمانید")
		"save": status = Game.t("Talk to finish","گفت‌وگو کن تا ثبت شود")
	return title + "\n" + status

static func _feet(cell: Vector2i) -> Vector2:
	return Vector2(cell) * STEP + OFFSET

static func _load_blocks() -> void:
	if not _blocks.is_empty():
		return
	var data: Dictionary = Game.map_data("damavand").get("data",{})
	for entries in [data.get("walls",[]),data.get("hazards",[])]:
		for w in entries:
			_blocks.append(Rect2(float(w["x"]),float(w["y"]),float(w["w"]),float(w["h"])))

static func sweep_clear(a: Vector2, b: Vector2, margin := 1.0) -> bool:
	_load_blocks()
	var swept := Rect2(a-Vector2(13,34),Vector2(26,34)).merge(Rect2(b-Vector2(13,34),Vector2(26,34))).grow(margin)
	if swept.position.x < 0.0 or swept.position.y < 0.0 or swept.end.x > 1500.0 or swept.end.y > 1200.0:
		return false
	for w in _blocks:
		if swept.intersects(w):
			return false
	return true

static func _build_graph() -> void:
	# Same bounded cardinal footprint routing as the established Highland
	# compass; build only when a direct bearing is obstructed.
	var started := Time.get_ticks_usec()
	_load_blocks()
	for y in 39:
		for x in 50:
			var c := Vector2i(x,y)
			var p := _feet(c)
			if sweep_clear(p,p):
				_nodes[c] = p
	for c in _nodes:
		var links: Array[Vector2i] = []
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n: Vector2i = c + dir
			if _nodes.has(n) and sweep_clear(_nodes[c],_nodes[n]):
				links.append(n)
		_links[c] = links
	_graph_build_us = Time.get_ticks_usec() - started

static func heading(feet: Vector2, goal: Vector2) -> Vector2:
	# Exact hero body sweep includes the real lava rectangles as well as solid
	# camp walls. The intermediate goal is not a map/quest marker.
	if sweep_clear(feet,goal,0.0):
		return goal - RISE
	if _nodes.is_empty():
		_build_graph()
	var rounded_goal := Vector2i(((goal-OFFSET)/STEP).round())
	var chosen_goal := rounded_goal
	if _goal_hint_key == rounded_goal and _nodes.has(_goal_hint_cell) and sweep_clear(_nodes[_goal_hint_cell],goal,0.0):
		chosen_goal = _goal_hint_cell
	else:
		_goal_scan_count += 1
		var goal_dist := INF
		for dy in range(-3,4):
			for dx in range(-3,4):
				var c := rounded_goal + Vector2i(dx,dy)
				if not _nodes.has(c) or not sweep_clear(_nodes[c],goal,0.0):
					continue
				var distance := _feet(c).distance_squared_to(goal)
				if distance < goal_dist:
					chosen_goal = c
					goal_dist = distance
		if goal_dist == INF:
			return feet - RISE # no honest safe bearing; hide until able to guide
		_goal_hint_key = rounded_goal
		_goal_hint_cell = chosen_goal
	if not _routes.has(chosen_goal):
		_route_build_count += 1
		if _route_order.size() >= CACHE_LIMIT:
			_routes.erase(_route_order.pop_front())
		var ranks := {chosen_goal:0}
		var queue: Array[Vector2i] = [chosen_goal]
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			for n: Vector2i in _links[c]:
				if not ranks.has(n):
					ranks[n] = int(ranks[c]) + 1
					queue.append(n)
		_routes[chosen_goal] = ranks
		_route_order.append(chosen_goal)
	# A safe existing leg remains the heading until the hero reaches it.
	# Revalidate the actual feet sweep, never reuse through a corner.
	var leg_dist := feet.distance_to(_leg_point)
	if _leg_goal == chosen_goal and leg_dist > 4.0 and leg_dist <= STEP*3.0 and sweep_clear(feet,_leg_point,0.0):
		return _leg_point - RISE
	_leg_scan_count += 1
	var ranks: Dictionary = _routes[chosen_goal]
	var rounded := Vector2i(((feet-OFFSET)/STEP).round())
	var best := INF
	var rank := 999999
	var waypoint := feet
	for dy in range(-2,3):
		for dx in range(-2,3):
			var c := rounded + Vector2i(dx,dy)
			if not ranks.has(c):
				continue
			var p: Vector2 = _nodes[c]
			var d := feet.distance_squared_to(p)
			var cost: int = ranks[c]
			if (cost < rank or (cost == rank and d < best)) and sweep_clear(feet,p,0.0):
				waypoint = p
				best = d
				rank = cost
	if best < INF:
		_leg_goal = chosen_goal
		_leg_point = waypoint
	return waypoint - RISE
