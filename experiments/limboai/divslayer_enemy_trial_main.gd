extends "res://scripts/main.gd"
## Disposable integration test entry point. This scene runs the real dungeon map,
## Player, World, and Enemy scripts; only one ordinary skeleton may use LimboAI.

const TRIAL_MAP := "dungeon"
const PLAYER_START := Vector2(270.0, 240.0)
const LIMBOAI_EXTENSION_DESCRIPTOR := "res://addons/limboai/limboai.gdextension"

func _ready() -> void:
	Game.testing = true
	Game.new_game("warrior")
	Game.state["map"] = TRIAL_MAP
	Game.state["x"] = PLAYER_START.x
	Game.state["y"] = PLAYER_START.y
	start_world()
	call_deferred("_run_enemy_trial")


## The production startup grace period deliberately calms/pushes nearby enemies.
## This controlled trial skips only that arrival helper so the comparison starts
## from a known distance; no enemy or player gameplay code is otherwise replaced.
func _safe_arrival() -> void:
	pass


func _run_enemy_trial() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

	var target_enemy: Node2D = null
	for candidate in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(candidate) or str(candidate.get("type")) != "skeleton":
			continue
		if candidate.global_position.distance_to(Vector2(263.0, 386.0)) < 16.0:
			target_enemy = candidate as Node2D
			break

	if not is_instance_valid(target_enemy) or not is_instance_valid(player):
		push_error("LIMBOAI_ENEMY_TRIAL_FAIL: real dungeon skeleton or player was not created")
		await get_tree().create_timer(2.0).timeout
		get_tree().quit(1)
		return

	var expects_limboai := FileAccess.file_exists(LIMBOAI_EXTENSION_DESCRIPTOR)
	var active := bool(target_enemy.get("_limboai_trial_active"))
	var tree_node := target_enemy.get_node_or_null("LimboAITrialBTPlayer")
	var ticks := int(target_enemy.get("_limboai_trial_tick_count"))
	var initial_distance := target_enemy.global_position.distance_to(player.global_position)

	await get_tree().create_timer(0.8).timeout

	var final_distance := target_enemy.global_position.distance_to(player.global_position)
	ticks = int(target_enemy.get("_limboai_trial_tick_count"))
	var plugin_gate_ok := active == expects_limboai
	if expects_limboai:
		plugin_gate_ok = plugin_gate_ok and is_instance_valid(tree_node) and ticks >= 3
	else:
		plugin_gate_ok = plugin_gate_ok and tree_node == null and ticks == 0

	var result := {
		"mode": "limboai" if expects_limboai else "baseline",
		"map": TRIAL_MAP,
		"enemy": "skeleton",
		"initial_distance": initial_distance,
		"final_distance": final_distance,
		"distance_closed": initial_distance - final_distance,
		"limboai_expected": expects_limboai,
		"limboai_active": active,
		"behavior_tree_child_present": is_instance_valid(tree_node),
		"behavior_tree_action_ticks": ticks,
		"enemy_alive": not bool(target_enemy.get("dead")),
		"player_alive": not bool(player.get("dead")),
	}
	var moved_toward_player := final_distance < initial_distance - 8.0
	var actors_alive: bool = bool(result["enemy_alive"]) and bool(result["player_alive"])
	var passed: bool = plugin_gate_ok and moved_toward_player and actors_alive

	print("LIMBOAI_ENEMY_TRIAL_RESULT=" + JSON.stringify(result))
	if passed:
		print("LIMBOAI_ENEMY_TRIAL_PASS mode=" + str(result["mode"]) +
			" distance_closed=" + str(result["distance_closed"]) +
			" bt_ticks=" + str(ticks))
	else:
		push_error("LIMBOAI_ENEMY_TRIAL_FAIL: " + JSON.stringify(result))

	# Keep the real scene alive briefly so CI can capture a screenshot.
	await get_tree().create_timer(2.0).timeout
	if passed and OS.get_name() == "Android":
		# Leave Android QA builds interactive after the automated assertion so a
		# tester can exercise real touch controls and the nearby dungeon skeleton.
		print("LIMBOAI_ENEMY_TRIAL_ANDROID_HOLD_OPEN")
		return
	get_tree().quit(0 if passed else 1)
