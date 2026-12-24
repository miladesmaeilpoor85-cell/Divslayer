extends Node
## Real-game Beehave observer probe. It attaches a decision tree to live Skeleton
## instances but deliberately does not replace or alter their production AI.
## Run with: godot --path . -- --test res://tests/beehave_enemy_parity.gd

class AlertCondition extends ConditionLeaf:
	func tick(actor: Node, _blackboard: Blackboard) -> int:
		return BeehaveTree.SUCCESS if bool(actor.get_meta("observer_alert", false)) else BeehaveTree.FAILURE


class DecisionAction extends ActionLeaf:
	var label := ""

	func tick(actor: Node, _blackboard: Blackboard) -> int:
		actor.set_meta("observer_decision", label)
		return BeehaveTree.SUCCESS


var main: Node
var failures: Array[String] = []
var trees: Array[BeehaveTree] = []
var enemies: Array[Node] = []


func _check(label: String, ok: bool, details: Variant = null) -> void:
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if details == null else " " + str(details)))


func _make_observer(enemy: Node) -> BeehaveTree:
	var tree := BeehaveTree.new()
	tree.name = "BeehaveRuntimeObserver"
	tree.process_thread = BeehaveTree.ProcessThread.MANUAL
	enemy.add_child(tree)

	var selector := SelectorComposite.new()
	selector.name = "LiveEnemyDecision"
	tree.add_child(selector)

	var chase := SequenceComposite.new()
	selector.add_child(chase)
	chase.add_child(AlertCondition.new())
	var chase_action := DecisionAction.new()
	chase_action.label = "chase"
	chase.add_child(chase_action)

	var patrol_action := DecisionAction.new()
	patrol_action.label = "patrol"
	selector.add_child(patrol_action)
	return tree


## The forest expansion adds new solid scenery. Spawn the observer actors on
## actual clear floor instead of injecting a body into a wagon/tree collider.
## The first actor also has a straight, obstacle-free route to the player;
## the other seven still exercise independent live alert/observer decisions.
func _probe_feet(center: Vector2, box: Vector2, chosen: Array[Vector2], i: int) -> Vector2:
	var base_angle := PI + TAU * float(i) / 8.0
	for radius in [205.0, 185.0, 165.0]:
		for turn in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0]:
			var feet: Vector2 = center + Vector2.RIGHT.rotated(base_angle + deg_to_rad(float(turn))) * float(radius)
			if not main.world.free_spot(feet, box) or chosen.any(func(p): return p.distance_to(feet) < 70.0):
				continue
			if i == 0:
				var clear := true
				for step in range(1, 21):
					if not main.world.free_spot(feet.lerp(center, float(step) / 20.0), box):
						clear = false
						break
				if not clear:
					continue
			return feet
	return Vector2.INF


func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	main.start_world()
	for i in 5:
		await get_tree().physics_frame
	Game.hp = 99999.0
	main.goto_map("forest", Vector2(560, 470))
	for i in 5:
		await get_tree().physics_frame

	for old_enemy in get_tree().get_nodes_in_group("enemies"):
		old_enemy.queue_free()
	for i in 2:
		await get_tree().physics_frame

	var player: Node = main.player
	var start_distance := -1.0
	var stats: Dictionary = Game.enemy_stats("skeleton", "forest")
	var box := Vector2(float(stats["w"]), float(stats["h"]))
	var chosen: Array[Vector2] = []
	for i in 8:
		var feet := _probe_feet(player.global_position, box, chosen, i)
		if feet == Vector2.INF:
			_check("clear_probe_spawn_%d" % i, false, "No suitable clear floor")
			get_tree().quit(1)
			return
		chosen.append(feet)
		var enemy: Node = main.world.spawn_enemy("skeleton", feet)
		_check("clear_probe_spawn_%d" % i, main.world.free_spot(enemy.global_position, enemy.box) and not main.world.wall_hit(enemy.hit_rect()), enemy.global_position)
		enemy.calm = 0.0
		var tree := _make_observer(enemy)
		enemies.append(enemy)
		trees.append(tree)
		if i == 0:
			start_distance = enemy.global_position.distance_to(player.global_position)

	for i in 60:
		await get_tree().physics_frame

	var alerted := 0
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.alert:
			alerted += 1
	_check("eight_live_skeletons_spawned", enemies.size() == 8)
	_check("real_enemy_ai_alerts_nearby_player", alerted > 0, {"alerted": alerted, "total": enemies.size()})

	var parity_checks := 0
	var ticks := 0
	var tick_cpu_usec := 0
	for frame in 60:
		for i in enemies.size():
			var enemy: Node = enemies[i]
			if not is_instance_valid(enemy):
				continue
			enemy.set_meta("observer_alert", bool(enemy.alert))
			enemy.set_meta("observer_decision", "")
			var tick_start := Time.get_ticks_usec()
			var status: int = trees[i].tick()
			tick_cpu_usec += Time.get_ticks_usec() - tick_start
			var expected := "chase" if enemy.alert else "patrol"
			var actual := str(enemy.get_meta("observer_decision", ""))
			if status == BeehaveTree.SUCCESS and actual == expected:
				parity_checks += 1
			ticks += 1
		await get_tree().physics_frame
	var tick_elapsed_ms := float(tick_cpu_usec) / 1000.0

	var end_distance := -1.0
	if not enemies.is_empty() and is_instance_valid(enemies[0]):
		end_distance = enemies[0].global_position.distance_to(player.global_position)
	_check("observer_tree_matches_live_alert_state", parity_checks == ticks,
		{"matched": parity_checks, "ticks": ticks})
	_check("ordinary_enemy_closes_distance", end_distance >= 0.0 and end_distance < start_distance,
		{"start_px": snapped(start_distance, 0.1), "end_px": snapped(end_distance, 0.1)})

	var result := {
		"probe": "real_game_enemy_observer_parity",
		"addon": "Beehave v2.9.3",
		"godot": Engine.get_version_info(),
		"enemy_type": "skeleton",
		"enemy_count": enemies.size(),
		"alerted_after_warmup": alerted,
		"observer_ticks": ticks,
		"observer_decisions_matched": parity_checks,
		"observer_tick_total_ms": snapped(tick_elapsed_ms, 0.001),
		"observer_tick_average_ms": snapped(tick_elapsed_ms / maxf(1.0, float(ticks)), 0.0001),
		"measurement": "CPU time around tree.tick() only; excludes frame waits",
		"first_enemy_start_distance_px": snapped(start_distance, 0.1),
		"first_enemy_end_distance_px": snapped(end_distance, 0.1),
		"failure_count": failures.size(),
		"failures": failures,
		"limitation": "Observer-only: existing scripts/enemy.gd remains authoritative; this probe does not replace movement, combat, or balance."
	}
	print("BEEHAVE_REAL_ENEMY_PARITY_JSON=" + JSON.stringify(result))
	get_tree().quit(1 if not failures.is_empty() else 0)
