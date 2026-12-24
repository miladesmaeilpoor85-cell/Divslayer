extends Node2D
## Optional outpost patrol: chosen route survives travel; individual foes
## and their witnessed defeats are intentionally local to one visit.
const FORK := Vector2(1000,1120)
const WEST := Vector2(520,740)
const EAST := Vector2(1480,740)
const BEACON := Vector2(1000,150)
const EXIT := Vector2(1000,1485)
const PATROLS := {
	"west": [["serpentarcher", Vector2(330,590)], ["serpentarcher", Vector2(710,590)], ["serpentguard", Vector2(520,675)]],
	"east": [["serpentguard", Vector2(1410,635)], ["serpentguard", Vector2(1550,635)], ["serpentarcher", Vector2(1480,545)]],
}

const REINFORCEMENTS := {
	"west": [["serpentguard", Vector2(820,260)], ["serpentguard", Vector2(1180,260)]],
	"east": [["serpentarcher", Vector2(820,260)], ["serpentarcher", Vector2(1180,260)]],
}

var world: Node
var phase := "ready"
var patrol: Array[Node] = []
var _unconfirmed: Dictionary = {}
var _saved_state: Dictionary

func setup(w: Node) -> void:
	world = w
	_saved_state = Game.state
	phase = "done" if Game.highland_done() else "ready"
	z_index = -2
	queue_redraw()

func outpost_feet(route: String) -> Vector2:
	return WEST if route == "west" else EAST

func can_begin(route: String) -> bool:
	if phase != "ready" or not PATROLS.has(route):
		return false
	for row in PATROLS[route] + REINFORCEMENTS[route]:
		var stats: Dictionary = Game.enemy_def(str(row[0]))
		if not world.free_spot(row[1], Vector2(float(stats.get("w",24)),float(stats.get("h",34)))):
			return false
	return true

func begin(route: String) -> bool:
	if not can_begin(route) or Game.highland_route() != route or Game.highland_done():
		return false
	phase = "active"
	patrol.clear()
	_unconfirmed.clear()
	_spawn_group(PATROLS[route])
	queue_redraw()
	Game.stats_changed.emit()
	return true

func _spawn_group(rows: Array) -> void:
	for row in rows:
		var enemy: Node = world.spawn_enemy(row[0], row[1])
		# No ordinary drop or main quest credit; the beacon owns this reward.
		enemy.highland_patrol = true
		patrol.append(enemy)
		var id := enemy.get_instance_id()
		_unconfirmed[id] = enemy
		enemy.normal_defeat_completed.connect(_confirm_defeat.bind(id), CONNECT_ONE_SHOT)
		if world.fx:
			world.fx.ring(enemy.global_position+Vector2(0,-12),Color(1.0,0.65,0.3),20.0,0.45)

func remaining() -> int:
	return _unconfirmed.size()

func _confirm_defeat(id: int) -> void:
	if phase not in ["active","reinforcement"] or not _unconfirmed.has(id):
		return
	_unconfirmed.erase(id)
	# Only actual normal defeats can unlock the beacon. Freeing or dismissing
	# a live foe doesn't count and will reset the encounter instead.
	if _unconfirmed.is_empty():
		world.bossfx.clear()
		if phase == "active":
			phase = "approach_beacon"
			world.notice.emit(Game.t("Outpost clear. Approach the northern beacon; watch both sides.", "پایگاه امن شد؛ به فانوس شمال نزدیک شو و مراقب دو سوی راه باش."),"check")
		else:
			phase = "cleared"
			world.notice.emit(Game.t("Final patrol cleared. Light the beacon.", "آخرین گشتی شکست خورد؛ فانوس را روشن کن."),"check")
		Sfx.play("quest",-3.0)
	queue_redraw()
	Game.stats_changed.emit()

func reset_patrol() -> void:
	for enemy in patrol:
		if is_instance_valid(enemy) and not enemy.dead:
			enemy.dismiss_arena_summon()
	patrol.clear()
	_unconfirmed.clear()
	if is_instance_valid(world.bossfx):
		world.bossfx.clear()
	phase = "done" if Game.highland_done() else "ready"
	queue_redraw()
	Game.stats_changed.emit()

func mark_done() -> void:
	phase = "done"
	queue_redraw()
	Game.stats_changed.emit()

func _physics_process(_dt: float) -> void:
	if not is_same(_saved_state, Game.state):
		_saved_state = Game.state
		reset_patrol()
	if phase == "approach_beacon":
		var hero := get_tree().get_first_node_in_group("player")
		if is_instance_valid(hero) and not hero.dead and hero.world == world and hero.global_position.distance_to(BEACON) < 165.0:
			phase = "reinforcement"
			_spawn_group(REINFORCEMENTS[Game.highland_route()])
			world.notice.emit(Game.t("Reinforcements! Watch both sides of the beacon.", "نیروی کمکی! مراقب دو سوی فانوس باش."),"warning")
			Sfx.play("trap",-3.0)
			queue_redraw()
			Game.stats_changed.emit()
		return
	if phase not in ["active","reinforcement"]:
		return
	for foe in _unconfirmed.values():
		if not is_instance_valid(foe) or foe.dead:
			reset_patrol()
			world.notice.emit(Game.t("Patrol disrupted. Return to the outpost to retry.","گشتی پراکنده شد؛ برای تلاش دوباره به پایگاه بازگرد."),"info")
			return

func next_foe(feet: Vector2) -> Node:
	var best: Node = null
	var distance := INF
	for foe in _unconfirmed.values():
		if is_instance_valid(foe) and not foe.dead:
			var d: float = feet.distance_squared_to(foe.global_position)
			if d < distance:
				distance = d
				best = foe
	return best

func _draw() -> void:
	# Baked plinth/stonework belongs to the environment art. The stateful
	# ring and signal flame are runtime, visible even with reduced effects.
	var route := Game.highland_route()
	for side in ["west","east"]:
		var ink := Color8(188,157,92,155)
		if side == route:
			ink = Color8(119,224,153,220) if phase in ["approach_beacon","reinforcement","cleared","done"] else Color8(245,188,77,225)
		elif route != "":
			ink = Color8(106,107,105,110)
		var p := outpost_feet(side)
		draw_arc(p,25.0,0.0,TAU,32,ink,3.0,true)
		if side == route and phase in ["approach_beacon","reinforcement","cleared","done"]:
			draw_line(p+Vector2(-10,0),p+Vector2(-2,8),ink,3.0,true)
			draw_line(p+Vector2(-2,8),p+Vector2(12,-10),ink,3.0,true)
	var signal_col := Color8(247,207,110,245) if phase in ["cleared","done"] else Color8(146,149,161,150)
	draw_arc(BEACON,32.0,0.0,TAU,36,signal_col,3.0,true)
	if phase == "done":
		draw_circle(BEACON+Vector2(0,-15),22.0,Color8(255,175,63,45))
		draw_colored_polygon(PackedVector2Array([BEACON+Vector2(-12,0),BEACON+Vector2(-15,-12),BEACON+Vector2(-5,-28),BEACON+Vector2(0,-43),BEACON+Vector2(8,-22),BEACON+Vector2(15,-9),BEACON+Vector2(11,0)]),Color8(255,161,53))
		draw_colored_polygon(PackedVector2Array([BEACON+Vector2(-6,-1),BEACON+Vector2(-5,-14),BEACON+Vector2(2,-27),BEACON+Vector2(8,-11),BEACON+Vector2(6,-1)]),Color8(255,234,143))
