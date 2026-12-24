extends Node2D
## Real escort on authored, swept-safe paths. No extra enemies or civilian HP.
const WorkerScene=preload("res://scenes/stages/actors/damavand/qaren_worker.tscn")
const START := Vector2(650,665)
const ROUTES := {
	"short":[START,Vector2(590,675),Vector2(365,675),Vector2(365,805),Vector2(325,830)],
	"south":[START,Vector2(650,715),Vector2(585,715),Vector2(575,920),Vector2(390,920),Vector2(430,870)],
}
const GUIDE_RADIUS := 130.0
const GUARD_RADIUS := 110.0
var world: Node
var worker: CharacterBody2D
var phase := "inactive"
var route := ""
var reason := "waiting"
var waypoint_index := 0
var returning := false
var _pending_route := ""
var _path: Array=[]
var _saved_state: Dictionary
var _last_reason := ""
var _notice_cooldown := 0.0

func setup(w: Node) -> void:
	world=w
	_saved_state=Game.state
	Game.stats_changed.connect(_sync_gate)
	_sync_gate()

func gate() -> bool:
	return is_instance_valid(world) and world.key=="damavand" and not world.rush and not Game.rehearsal and Game.Ch3.road_open()

func _can_wait() -> bool:
	var q:=Game.Ch3.qaren()
	return gate() and bool(q.get("met",false)) and q.get("st")=="active" and not bool(Game.Ch3.st()["jewels"].get("qaren",false))

func _spawn(feet: Vector2) -> void:
	if is_instance_valid(worker):
		return
	worker=WorkerScene.instantiate() as CharacterBody2D
	worker.position=feet
	world.ysort.add_child(worker)
	worker.setup(world)
	world.stats["npcs"]+=1

func _remove() -> void:
	if is_instance_valid(worker):
		if worker.is_in_group("npcs"):worker.remove_from_group("npcs")
		world._talk_hints=world._talk_hints.filter(func(h):return is_instance_valid(h) and h.get_parent()!=worker)
		worker.queue_free()
		worker=null
		world.stats["npcs"]-=1
	phase="inactive"
	route=""
	_path.clear()
	waypoint_index=0
	returning=false
	_pending_route=""
	reason="waiting"
	_last_reason=""
	_notice_cooldown=0.0

func _sync_gate() -> void:
	if not is_instance_valid(world) or world.is_queued_for_deletion():
		return
	var q:=Game.Ch3.qaren()
	if gate() and q.get("evacuated",false)==true and not is_instance_valid(worker):
		route=str(q.get("evac_route","short"))
		if not ROUTES.has(route):route="short"
		_spawn(ROUTES[route].back())
		phase="delivered"
		reason="delivered"
		worker.show_mode(phase)
	elif not gate() or (q.get("st")=="done" and q.get("evacuated",false)!=true):
		if phase!="inactive":_remove()
	elif _can_wait() and not is_instance_valid(worker):
		_spawn(START)
		phase="waiting"
		worker.show_mode(phase)
	elif q.get("st")=="ready" and phase=="waiting":
		# The original count can finish before accepting the escort.
		_remove()

func hero_valid(hero: Node) -> bool:
	return gate() and is_instance_valid(hero) and not hero.dead and hero.world==world and str(Game.state.get("map",""))=="damavand"

func can_talk(hero: Node) -> bool:
	return hero_valid(hero) and is_instance_valid(worker) and phase in ["waiting","escort","paused","delivery_wait"] and hero.global_position.distance_to(worker.global_position)<52.0

func _start_route(chosen: String) -> void:
	route=chosen
	returning=false
	_pending_route=""
	_path=ROUTES[route].duplicate()
	waypoint_index=1
	phase="escort"
	reason="clear"
	worker.show_mode(phase)

func choose(hero: Node,index: int) -> bool:
	if not can_talk(hero) or phase=="delivery_wait" or index not in [0,1,2]:
		return false
	if index==2:
		if phase!="waiting":
			phase="paused"
			reason="paused"
			worker.wait_here()
			worker.show_mode(phase)
			_notice(Game.t("The worker waits here. Talk to resume.","کارگر همین‌جا می‌ماند؛ برای ادامه صحبت کن."))
		return true
	var chosen: String="short" if index==0 else "south"
	if phase=="waiting":
		_start_route(chosen)
	elif returning:
		_pending_route=chosen
		phase="escort"
	elif route==chosen:
		phase="escort"
	else:
		# Changing course never teleports the worker. Walk the already
		# traversed safe segments back to the original fork first.
		var old: Array=_path
		var reverse: Array=[]
		for i in range(waypoint_index-1,-1,-1):
			reverse.append(old[i])
		if reverse.is_empty():reverse=[START]
		_path=reverse
		waypoint_index=0
		returning=true
		_pending_route=chosen
		phase="escort"
		_notice(Game.t("Backtrack with the worker before changing routes.","پیش از تغییر مسیر همراه کارگر به دوراهی بازگرد."))
	worker.show_mode(phase)
	Game.stats_changed.emit()
	return true

func next_waypoint() -> Vector2:
	if not is_instance_valid(worker):return START
	if waypoint_index>=0 and waypoint_index<_path.size():
		return _path[waypoint_index]
	return worker.global_position

func target() -> Dictionary:
	return {"map":"damavand","pos":worker.global_position if is_instance_valid(worker) else START,"kind":"npc","qaren_worker":true}

func blocking_guard() -> Node:
	if not is_instance_valid(worker):return null
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.world==world and not e.dead and str(e.type) in Game.Ch3.GUARDS and e.alert and not e.has_status("stun") and not e.has_status("freeze") and e.center().distance_to(worker.body_rect().get_center())<GUARD_RADIUS:
			return e
	return null

func _notice(line: String,icon := "info") -> void:
	world.notice.emit(line,icon)

func _set_reason(value: String) -> void:
	reason=value
	if value==_last_reason or _notice_cooldown>0.0:return
	_last_reason=value
	_notice_cooldown=1.0
	match value:
		"far":_notice(Game.t("Stay with me.","کنارم بمان."))
		"guard":_notice(Game.t("Wait — alerted guards nearby.","صبر کن؛ روزبان‌های هشیار نزدیک‌اند."),"warning")
		"blocked":_notice(Game.t("The path is blocked. Try the other route.","راه بسته است؛ مسیر دیگر را امتحان کن."),"warning")

func _safe_next(next: Vector2) -> bool:
	var body:=Rect2(next-Vector2(13,34),Vector2(26,34))
	for hazard in world.hazards:
		if body.intersects(hazard["rect"]):return false
	return true

func retry_delivery(hero: Node) -> bool:
	if phase!="delivery_wait" or not can_talk(hero):
		return false
	return _deliver(hero)

func _deliver(hero: Node) -> bool:
	if not Game.Ch3.qaren_evacuate(self,hero):
		phase="delivery_wait"
		_set_reason("save")
		worker.show_mode(phase)
		_notice(Game.t("At camp, but the record could not be saved. Talk to retry.","به اردوگاه رسیدیم، اما ثبت نشد؛ برای تلاش دوباره صحبت کن."),"lock")
		return false
	phase="delivered"
	reason="delivered"
	worker.wait_here()
	worker.show_mode(phase)
	_notice(Game.t("The worker is safe. Return to Qaren.","کارگر در امان است؛ نزد قارن بازگرد."),"check")
	Sfx.play("quest",-5.0)
	Game.stats_changed.emit()
	return true

func _physics_process(dt: float) -> void:
	_notice_cooldown=maxf(0.0,_notice_cooldown-dt)
	if not is_same(_saved_state, Game.state):
		_saved_state=Game.state
		_remove()
		_sync_gate()
	if phase in ["waiting","inactive"]:
		_sync_gate()
	if not is_instance_valid(worker) or phase!="escort":return
	var hero:=get_tree().get_first_node_in_group("player")
	if not hero_valid(hero):
		worker.wait_here()
		_set_reason("far")
		return
	if hero.global_position.distance_to(worker.global_position)>GUIDE_RADIUS:
		worker.wait_here()
		_set_reason("far")
		return
	if is_instance_valid(blocking_guard()):
		worker.wait_here()
		_set_reason("guard")
		return
	var next:=next_waypoint()
	if not _safe_next(worker.global_position.move_toward(next,72.0*dt)):
		worker.wait_here()
		_set_reason("blocked")
		return
	var before:=worker.global_position
	worker.walk_step(next,dt)
	if before.distance_to(worker.global_position)<0.05 and worker.global_position.distance_to(next)>2.0:
		_set_reason("blocked")
	else:
		_set_reason("clear")
	if worker.global_position.distance_to(next)<=1.5:
		if waypoint_index<_path.size()-1:
			waypoint_index+=1
		elif returning:
			_start_route(_pending_route)
		elif hero.global_position.distance_to(worker.global_position)<=90.0:
			worker.wait_here()
			phase="delivery_wait"
			_deliver(hero)
		else:
			_set_reason("far")
