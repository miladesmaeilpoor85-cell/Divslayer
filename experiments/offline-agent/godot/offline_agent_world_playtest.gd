extends Node
## Controlled runtime coverage for the opt-in agent's real NPC, quest-point and pickup paths.
## This does not claim a complete campaign run or visual-perception coverage.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")

var fails: Array[String] = []
var results: Dictionary = {}

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _check(label: String, ok: bool, details: Variant = null) -> void:
	results[label] = {"ok": ok, "details": details}
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if details == null else "  " + str(details)))

func _find_node(group_name: String, meta_key: String, expected: String) -> Node:
	for node in get_tree().get_nodes_in_group(group_name):
		if is_instance_valid(node) and str(node.get_meta(meta_key, "")) == expected:
			return node
	return null

func _finish_dialogue(main: Node) -> void:
	var dialogue = main.hud.dialogue
	var guard := 0
	while dialogue.visible and not dialogue.choosing() and guard < 80:
		if not dialogue.typing_done():
			dialogue._block_until = 0
			dialogue.advance()
		dialogue._block_until = 0
		dialogue.advance()
		guard += 1
		await _frames(1)
	await _frames(2)

func _agent_seek_and_interact(agent: Node, main: Node, target: Node, max_frames: int = 180) -> Dictionary:
	var start_position: Vector2 = main.player.global_position
	var start_distance: float = start_position.distance_to(target.global_position)
	var saw_move := false
	var last_action: Dictionary = {}
	var frames_used := 0
	for frame in max_frames:
		var observation: Dictionary = agent.observe()
		last_action = Agent.decide(observation)
		if last_action.get("type") == "interact" and str(last_action.get("target_id", "")) == str(target.get_instance_id()):
			agent._apply(last_action, observation)
			await _frames(2)
			return {
				"interacted": main.hud.dialogue.visible,
				"saw_move": saw_move,
				"frames": frames_used,
				"start_distance": start_distance,
				"end_distance": main.player.global_position.distance_to(target.global_position),
				"start_position": start_position,
				"end_position": main.player.global_position,
				"action": last_action
			}
		if last_action.get("type") == "move":
			saw_move = true
		agent._apply(last_action, observation)
		await _frames(1)
		frames_used += 1
	return {
		"interacted": false,
		"saw_move": saw_move,
		"frames": frames_used,
		"start_distance": start_distance,
		"end_distance": main.player.global_position.distance_to(target.global_position),
		"start_position": start_position,
		"end_position": main.player.global_position,
		"action": last_action
	}

func _clear_world_enemies(main: Node) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy.world == main.world:
			enemy.remove_from_group("enemies")
			if enemy.is_in_group("bosses"):
				enemy.remove_from_group("bosses")
			enemy.queue_free()
	await _frames(2)

func _clear_world_pickups(main: Node) -> void:
	# Keep the approach scenario focused on the current quest objective rather
	# than allowing unrelated nearby loot to become the agent's higher-priority target.
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pickup) and main.world.ysort.is_ancestor_of(pickup):
			pickup.remove_from_group("pickups")
			pickup.queue_free()
	await _frames(2)

func _write_evidence() -> void:
	var root := "user://offline-agent"
	var workspace := OS.get_environment("GITHUB_WORKSPACE")
	if workspace != "":
		root = workspace.path_join("artifacts/offline-agent")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var evidence := {
		"schema_version": 1,
		"scope": "controlled_runtime_smoke_test",
		"checks": results,
		"failures": fails,
		"result": "pass" if fails.is_empty() else "fail"
	}
	var file := FileAccess.open(root.path_join("world-playtest.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(evidence, "\t"))
		file.close()
	else:
		push_error("Could not write NPC/quest/pickup runtime evidence.")
	print("OFFLINE_AGENT_WORLD_RESULT " + JSON.stringify(evidence))

func run(main: Node) -> void:
	await _frames(2)
	Game.lang = "en"
	Game.testing = true
	Game.new_game("warrior")
	Game.state["tut"] = {"step": "skipped", "hits": 0, "rolls": 0}
	main.start_world()
	await _frames(6)
	await _clear_world_pickups(main)

	var agent: Node = Agent.new()
	agent.navigation_enabled = true
	agent.name = "OfflineAgentWorldProbe"
	main.player.add_child(agent)
	agent.player = main.player

	# Use the actual compass NPC target and the player's real interact signal.
	var elder := _find_node("npcs", "id", "elder")
	_check("real_zal_npc_is_present", elder != null)
	if elder != null:
		# Start outside the 72px interaction radius so the agent must walk in.
		main.player.global_position = elder.global_position + Vector2(-160, 0)
		await _frames(2)
		var observation: Dictionary = agent.observe()
		var live_navigation: Dictionary = observation.get("navigation", {})
		_check("agent_observes_live_map_wall_rectangles", not live_navigation.get("walls", []).is_empty(),
			{"walls": live_navigation.get("walls", []).size(), "world_walls": main.world.wall_rects.size()})
		_check("agent_observes_live_authored_exits", live_navigation.get("exits", []).size() == int(main.world.stats.get("exits", 0)),
			{"observed_exits": live_navigation.get("exits", []).size(), "world_exits": main.world.stats.get("exits", 0)})
		var elder_is_observed := false
		for candidate in observation.get("interactables", []):
			if str(candidate.get("kind", "")) == "elder":
				elder_is_observed = true
		_check("agent_observes_live_zal_interactable", elder_is_observed)
		_check("agent_observes_zal_as_current_compass_objective",
			str(observation.get("objective", {}).get("kind", "")) == "npc",
			observation.get("objective", {}))
		var action: Dictionary = Agent.decide(observation)
		_check("agent_selects_current_zal_objective",
			action.get("type") == "move" and action.get("reason") == "approach_quest_objective"
			and action.get("route", "") == "astar",
			action)
		var zal_approach: Dictionary = await _agent_seek_and_interact(agent, main, elder)
		_check("agent_walks_to_and_interacts_with_zal",
			bool(zal_approach.get("saw_move", false)) and bool(zal_approach.get("interacted", false)),
			zal_approach)
		_check("agent_opens_real_zal_dialogue", main.hud.dialogue.visible)
		await _finish_dialogue(main)
		_check("real_zal_dialogue_starts_q1",
			Game.q(1) == "active" and Game.quest_step("q1") == "forest_clues",
			{"q1": Game.q(1), "step": Game.quest_step("q1")})

	# Move to the first real staged quest map and let the agent select its live point.
	main.goto_map("forest", Vector2(560, 470))
	await _frames(6)
	await _clear_world_enemies(main)
	await _clear_world_pickups(main)
	var wagon := _find_node("quest_points", "point_id", "forest_wagon")
	_check("real_forest_wagon_quest_point_is_present", wagon != null)
	if wagon != null:
		# Begin 150px from the quest point; the agent must approach before
		# issuing the real Player interaction signal.
		main.player.global_position = wagon.global_position + Vector2(-150, 0)
		await _frames(2)
		var observation: Dictionary = agent.observe()
		var action: Dictionary = Agent.decide(observation)
		_check("agent_observes_quest_point_compass_target",
			str(observation.get("objective", {}).get("kind", "")) == "quest_point",
			observation.get("objective", {}))
		_check("agent_selects_quest_point_approach",
			action.get("type") == "move" and action.get("reason") == "approach_quest_objective"
			and action.get("route", "") == "astar",
			action)
		var wagon_approach: Dictionary = await _agent_seek_and_interact(agent, main, wagon)
		_check("agent_walks_to_and_interacts_with_quest_point",
			bool(wagon_approach.get("saw_move", false)) and bool(wagon_approach.get("interacted", false)),
			wagon_approach)
		_check("agent_opens_real_quest_point_dialogue", main.hud.dialogue.visible)
		await _finish_dialogue(main)
		_check("real_quest_point_updates_collection",
			Game.quest_collection("q1", "forest_clues").has("wagon"),
			Game.quest_collection("q1", "forest_clues"))

	# Complete the second required clue through the same real interaction path.
	# This moves the live quest compass to the forest exit, isolating the optional
	# pickup probe without changing the policy's quest-point priority.
	var banner := _find_node("quest_points", "point_id", "forest_banner")
	_check("real_forest_banner_quest_point_is_present", banner != null)
	if banner != null:
		main.player.global_position = banner.global_position + Vector2(-150, 0)
		await _frames(2)
		var banner_approach: Dictionary = await _agent_seek_and_interact(agent, main, banner)
		_check("agent_walks_to_and_interacts_with_second_quest_point",
			bool(banner_approach.get("saw_move", false)) and bool(banner_approach.get("interacted", false)),
			banner_approach)
		_check("agent_opens_second_quest_point_dialogue", main.hud.dialogue.visible)
		await _finish_dialogue(main)
		_check("two_real_clues_advance_to_crypt_exit",
			Game.quest_collection("q1", "forest_clues").size() == 2
			and Game.quest_step("q1") == "crypt_entry",
			{"clues": Game.quest_collection("q1", "forest_clues"), "step": Game.quest_step("q1")})

	# A test-only pickup node is observed by the adapter; inventory still changes
	# exclusively through the game's normal proximity collection function.
	var pickup := Node2D.new()
	pickup.name = "OfflineAgentHerbFixture"
	pickup.add_to_group("pickups")
	pickup.set_meta("kind", "herb")
	pickup.set_meta("key", "qa:offline-agent-herb")
	main.world.ysort.add_child(pickup)
	# Set the intended world-space location after parenting; assigning a
	# global coordinate to Node2D.position before parenting is incorrect when
	# the YSort parent has a transform of its own.
	pickup.global_position = main.player.global_position + Vector2(96, 0)
	var herbs_before := int(Game.state.get("herbs", 0))
	var pickup_observation: Dictionary = agent.observe()
	var pickup_objective: Dictionary = pickup_observation.get("objective", {})
	_check("pickup_probe_uses_active_forest_exit_compass_target",
		str(pickup_objective.get("kind", "")) == "exit" and str(pickup_objective.get("map_key", "")) == "forest",
		pickup_objective)
	var observed_pickup: Dictionary = {}
	for candidate in pickup_observation.get("pickups", []):
		if str(candidate.get("key", "")) == "qa:offline-agent-herb":
			observed_pickup = candidate
	_check("agent_observes_world_pickup", not observed_pickup.is_empty(), observed_pickup)
	var pickup_action: Dictionary = Agent.decide(pickup_observation)
	# Compare against the exact world-space record consumed by Agent.decide().
	# This avoids mixing the node's local coordinates with global observation
	# coordinates and verifies the policy's actual target vector.
	var player_observed: Dictionary = pickup_observation.get("player", {})
	var expected_pickup_direction := Vector2(
		float(observed_pickup.get("x", 0.0)) - float(player_observed.get("x", 0.0)),
		float(observed_pickup.get("y", 0.0)) - float(player_observed.get("y", 0.0))
	).normalized()
	var actual_pickup_direction := Vector2(
		float(pickup_action.get("x", 0.0)),
		float(pickup_action.get("y", 0.0))
	).normalized()
	var pickup_direction_alignment := actual_pickup_direction.dot(expected_pickup_direction)
	_check("agent_moves_toward_world_pickup",
		not observed_pickup.is_empty()
		and pickup_action.get("type") == "move" and pickup_action.get("reason") == "approach_item_pickup"
		and pickup_action.get("route", "") == "astar"
		and str(pickup_action.get("item_id", "")) == str(observed_pickup.get("id", ""))
		and expected_pickup_direction.length() > 0.99
		and actual_pickup_direction.length() > 0.99
		and pickup_direction_alignment > 0.99,
		{
			"action": pickup_action,
			"player": player_observed,
			"pickup": observed_pickup,
			"expected_direction": expected_pickup_direction,
			"actual_direction": actual_pickup_direction,
			"direction_alignment": pickup_direction_alignment
		})
	# Exercise the real movement pipeline and World's normal _process pickup
	# collector. Do not teleport the hero or invoke a collection helper directly.
	var player_start_position: Vector2 = main.player.global_position
	agent._apply(pickup_action, pickup_observation)
	var pickup_wait_frames: int = 0
	while int(Game.state.get("herbs", 0)) == herbs_before and pickup_wait_frames < 180:
		await _frames(1)
		pickup_wait_frames += 1
	main.player.joy = Vector2.ZERO
	await _frames(2)
	var pickup_travel_distance: float = main.player.global_position.distance_to(player_start_position)
	_check("agent_walks_to_and_collects_world_pickup",
		int(Game.state.get("herbs", 0)) == herbs_before + 1 and pickup_travel_distance > 20.0,
		{
			"before": herbs_before,
			"after": int(Game.state.get("herbs", 0)),
			"frames": pickup_wait_frames,
			"player_start": player_start_position,
			"player_end": main.player.global_position,
			"travel_distance": pickup_travel_distance
		})
	_check("normal_world_pickup_increments_herbs",
		int(Game.state.get("herbs", 0)) == herbs_before + 1,
		{"before": herbs_before, "after": int(Game.state.get("herbs", 0))})
	var picked_after: Array = Game.state.get("picked", [])
	var pickup_key_saved: bool = picked_after.has("qa:offline-agent-herb")
	_check("normal_world_pickup_persists_pickup_key",
		pickup_key_saved,
		Game.state.get("picked", []))

	_write_evidence()
	agent.queue_free()
	Game.testing = false
	get_tree().quit(1 if not fails.is_empty() else 0)
