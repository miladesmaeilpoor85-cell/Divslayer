extends Node
## Unit tests for the Godot-native offline policy contract.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")
var fails: Array = []

func check(label: String, ok: bool, info = null) -> void:
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))

func base_observation() -> Dictionary:
	return {
		"schema_version": 1,
		"player": {
			"x": 0.0, "y": 0.0, "hp": 100.0, "max_hp": 100.0,
			"dead": false, "potions": 2, "attack_ready": true,
			"dodge_ready": true, "block_ready": true
		},
		"enemies": [],
		"interactables": []
	}

func run(_main: Node) -> void:
	var obs := base_observation()
	check("invalid_observation_is_inert", Agent.decide(null).type == "none")
	obs.player.x = NAN
	check("non_finite_coordinates_are_rejected", Agent.decide(obs).reason == "invalid_observation")

	obs = base_observation()
	obs.enemies = [{
		"id": "boss",
		"x": 30.0, "y": 0.0, "targetable": true,
		"telegraph": {"active": true, "x": -20.0, "y": 0.0, "radius": 40.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.4}
	}]
	var action := Agent.decide(obs)
	check("active_telegraph_prioritizes_dodge", action.type == "dodge" and float(action.x) > 0.0, action)

	obs.player.dodge_ready = false
	action = Agent.decide(obs)
	check("escapes_telegraph_when_dodge_is_unavailable", action.type == "move" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.enemies = [{
		"id": "akvan", "x": -50.0, "y": 0.0, "boss": true,
		"telegraph": {"active": true, "kind": "wave", "x": -50.0, "y": 0.0, "radius": 45.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.12}
	}]
	action = Agent.decide(obs)
	check("rolls_through_expanding_wave_at_contact_frame", action.type == "dodge" and action.reason == "perfect_dodge_expanding_wave", action)

	obs.player.dodge_ready = false
	action = Agent.decide(obs)
	check("moves_when_expanding_wave_arrives_during_dodge_cooldown", action.type == "move" and action.reason == "escape_expanding_wave_without_dodge", action)

	obs = base_observation()
	obs.enemies = [{
		"id": "akvan", "x": 40.0, "y": 0.0, "boss": true,
		"telegraph": {"active": true, "kind": "lob", "x": 10.0, "y": 0.0, "radius": 34.0, "escape_x": -1.0, "escape_y": 0.0, "remaining": 0.42}
	}]
	action = Agent.decide(obs)
	check("leaves_falling_boulder_landing_zone_before_impact", action.type == "move" and action.reason == "leave_falling_boulder_zone" and float(action.x) < 0.0, action)
	obs.enemies[0].telegraph.remaining = 0.10
	action = Agent.decide(obs)
	check("dodges_falling_boulder_at_imminent_impact", action.type == "dodge" and action.reason == "dodge_falling_boulder", action)

	obs = base_observation()
	obs.enemies = [{"id": "near", "x": 20.0, "y": 0.0}]
	obs.player.attack_ready = false
	action = Agent.decide(obs)
	check("holds_attack_range_during_cooldown", action.type == "none" and action.reason == "hold_attack_range_during_cooldown", action)

	obs = base_observation()
	obs.player.hp = 24.0
	action = Agent.decide(obs)
	check("heals_before_critical_health", action.type == "heal", action)

	obs = base_observation()
	obs.player.hp = 30.0
	check("heals_at_low_health", Agent.decide(obs).type == "heal")
	obs.player.potions = 0
	check("does_not_heal_without_potion", Agent.decide(obs).type != "heal")

	obs = base_observation()
	obs.enemies = [{"id": "far", "x": 180.0, "y": 0.0}, {"id": "near", "x": 20.0, "y": 0.0}]
	action = Agent.decide(obs)
	check("attacks_nearest_target_in_range", action.type == "attack" and action.target_id == "near", action)
	obs.enemies = [{"id": "far", "x": 180.0, "y": 0.0}]
	action = Agent.decide(obs)
	check("moves_toward_distant_target", action.type == "move" and is_equal_approx(float(action.x), 1.0), action)

	obs = base_observation()
	obs.enemies = [{"id": "hidden", "x": 2.0, "y": 0.0, "targetable": false}]
	obs.interactables = [{"id": "villager", "x": 12.0, "y": 0.0}]
	action = Agent.decide(obs)
	check("interacts_when_no_targetable_enemies", action.type == "interact" and action.target_id == "villager", action)

	obs = base_observation()
	obs["navigation"] = {
		"enabled": true, "current_map": "village", "target_map": "forest",
		"target_kind": "quest_point", "has_target": true, "target_x": 400.0, "target_y": 250.0,
		"has_waypoint": true, "waypoint_x": 880.0, "waypoint_y": 320.0,
		"waypoint_kind": "exit", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": 0.0, "player_y": 0.0
	}
	action = Agent.decide(obs)
	check("campaign_navigation_uses_map_exit_waypoint", action.type == "move" and action.reason == "navigate_to_map_exit" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.player.x = 100.0
	obs["navigation"] = {
		"enabled": true, "current_map": "village", "target_map": "village",
		"target_kind": "npc", "has_target": true, "target_x": 150.0, "target_y": 0.0,
		"has_waypoint": true, "waypoint_x": 150.0, "waypoint_y": 0.0,
		"waypoint_kind": "npc", "next_map": "village", "tutorial_step": "", "training_live": false,
		"player_x": 100.0, "player_y": 0.0
	}
	obs.interactables = [
		{"id": "merchant-instance", "x": 110.0, "y": 0.0, "npc_id": "merchant"},
		{"id": "elder-instance", "x": 147.0, "y": 2.0, "npc_id": "elder"}
	]
	action = Agent.decide(obs)
	check("campaign_navigation_interacts_with_quest_target", action.type == "interact" and action.target_id == "elder-instance", action)

	obs = base_observation()
	obs["navigation"] = {
		"enabled": true, "current_map": "village", "target_map": "village",
		"target_kind": "training", "has_target": true, "target_x": 100.0, "target_y": 0.0,
		"has_waypoint": false, "waypoint_x": 0.0, "waypoint_y": 0.0,
		"waypoint_kind": "", "next_map": "village", "tutorial_step": "heavy", "training_live": false,
		"training_post_x": 100.0, "training_post_y": 0.0, "player_x": 60.0, "player_y": 0.0
	}
	obs.player.x = 60.0
	action = Agent.decide(obs)
	check("tutorial_heavy_step_uses_heavy_attack", action.type == "heavy", action)
	obs.navigation.tutorial_step = "roll"
	obs.navigation.training_live = true
	action = Agent.decide(obs)
	check("tutorial_roll_step_uses_dodge", action.type == "dodge", action)
	obs.navigation.tutorial_step = "block"
	action = Agent.decide(obs)
	check("tutorial_block_step_uses_guard", action.type == "block", action)

	obs = base_observation()
	obs.navigation = {
		"enabled": true, "current_map": "village", "target_map": "forest",
		"target_kind": "exit", "has_target": true, "target_x": 100.0, "target_y": 100.0,
		"has_waypoint": true, "waypoint_x": NAN, "waypoint_y": 320.0,
		"waypoint_kind": "exit", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": 0.0, "player_y": 0.0
	}
	check("navigation_rejects_non_finite_waypoint", Agent.decide(obs).reason == "invalid_observation")

	obs = base_observation()
	obs["navigation"] = {
		"enabled": true, "current_map": "village", "target_map": "forest",
		"target_kind": "quest_point", "has_target": true, "target_x": 400.0, "target_y": 250.0,
		"has_waypoint": true, "waypoint_x": 880.0, "waypoint_y": 320.0,
		"waypoint_kind": "exit", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": 0.0, "player_y": 0.0
	}
	action = Agent.decide(obs)
	check("campaign_navigation_uses_map_exit_waypoint", action.type == "move" and action.reason == "navigate_to_map_exit" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.player.x = 100.0
	obs["navigation"] = {
		"enabled": true, "current_map": "village", "target_map": "village",
		"target_kind": "npc", "has_target": true, "target_x": 150.0, "target_y": 0.0,
		"has_waypoint": true, "waypoint_x": 150.0, "waypoint_y": 0.0,
		"waypoint_kind": "npc", "next_map": "village", "tutorial_step": "", "training_live": false,
		"player_x": 100.0, "player_y": 0.0
	}
	obs.interactables = [
		{"id": "merchant-instance", "x": 110.0, "y": 0.0, "npc_id": "merchant"},
		{"id": "elder-instance", "x": 147.0, "y": 2.0, "npc_id": "elder"}
	]
	action = Agent.decide(obs)
	check("campaign_navigation_interacts_with_quest_target", action.type == "interact" and action.target_id == "elder-instance", action)

	obs = base_observation()
	obs.player.x = 60.0
	obs["navigation"] = {
		"enabled": true, "current_map": "village", "target_map": "village",
		"target_kind": "training", "has_target": true, "target_x": 100.0, "target_y": 0.0,
		"has_waypoint": false, "waypoint_x": 0.0, "waypoint_y": 0.0,
		"waypoint_kind": "", "next_map": "village", "tutorial_step": "heavy", "training_live": false,
		"training_post_x": 100.0, "training_post_y": 0.0, "player_x": 60.0, "player_y": 0.0
	}
	action = Agent.decide(obs)
	check("tutorial_heavy_step_uses_heavy_attack", action.type == "heavy", action)
	obs.navigation.tutorial_step = "roll"
	obs.navigation.training_live = true
	action = Agent.decide(obs)
	check("tutorial_roll_step_uses_dodge", action.type == "dodge", action)
	obs.navigation.tutorial_step = "block"
	action = Agent.decide(obs)
	check("tutorial_block_step_uses_guard", action.type == "block", action)

	obs = base_observation()
	obs.navigation = {
		"enabled": true, "current_map": "village", "target_map": "forest",
		"target_kind": "exit", "has_target": true, "target_x": 100.0, "target_y": 100.0,
		"has_waypoint": true, "waypoint_x": NAN, "waypoint_y": 320.0,
		"waypoint_kind": "exit", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": 0.0, "player_y": 0.0
	}
	check("navigation_rejects_non_finite_waypoint", Agent.decide(obs).reason == "invalid_observation")

	obs = base_observation()
	obs.player.dead = true
	check("dead_player_emits_no_action", Agent.decide(obs).reason == "player_dead")
	check("invalid_threshold_emits_no_action", Agent.decide(base_observation(), 2.0).type == "none")

	print("OFFLINE_AGENT_POLICY_TEST_JSON " + JSON.stringify({"fails": fails}))
	get_tree().quit(1 if not fails.is_empty() else 0)
