extends Node
## Unit tests for the Godot-native offline policy contract.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")
const Navigator = preload("res://experiments/offline-agent/godot/offline_agent_navigator.gd")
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
		"id": "boss", "x": 30.0, "y": 0.0, "targetable": true,
		"telegraph": {"active": true, "x": -20.0, "y": 0.0, "radius": 40.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.1}
	}]
	action = Agent.decide(obs)
	check("parries_imminent_telegraph_inside_real_guard_window", action.type == "block" and action.reason == "parry_imminent_boss_telegraph", action)
	obs.player.block_ready = false
	action = Agent.decide(obs)
	check("does_not_attempt_parry_without_stamina", action.type == "dodge", action)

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

	# Regression: combat pursuit must also route around real map walls.
	var combat_origin := Vector2(753.9, 494.1)
	var combat_boss := Vector2(420.0, 250.0)
	var combat_walls := [{"x": 560.0, "y": 250.0, "w": 50.0, "h": 400.0}]
	var combat_blockers := Navigator.blocker_rects(combat_walls, [])
	obs = base_observation()
	obs.player.x = combat_origin.x
	obs.player.y = combat_origin.y
	obs.enemies = [{"id": "boss", "x": combat_boss.x, "y": combat_boss.y, "targetable": true, "dead": false, "boss": true}]
	obs.navigation = {
		"enabled": true, "current_map": "forest", "target_map": "forest",
		"target_kind": "boss", "has_target": true, "target_x": combat_boss.x, "target_y": combat_boss.y,
		"has_waypoint": false, "waypoint_x": 0.0, "waypoint_y": 0.0,
		"waypoint_kind": "", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": combat_origin.x, "player_y": combat_origin.y,
		"map_width": 1100.0, "map_height": 850.0, "walls": combat_walls, "exits": []
	}
	action = Agent.decide(obs)
	var combat_first_waypoint := Vector2(float(action.get("waypoint_x", -1.0)), float(action.get("waypoint_y", -1.0)))
	check("combat_pursuit_routes_around_authored_wall",
		action.type == "move" and action.get("route", "") == "astar"
		and not Navigator.segment_clear(combat_origin, combat_boss, combat_blockers)
		and Navigator.segment_clear(combat_origin, combat_first_waypoint, combat_blockers), action)

	# Regression: the direct forest-to-quest-point vector crosses the optional
	# Shrine of Embers exit. A* must route around this non-target portal.
	var campaign_map_size := Vector2(1100.0, 850.0)
	var shrine_portal := [{"to": "shrine_embers", "x": 308.0, "y": 400.0, "w": 44.0, "h": 16.0}]
	var shrine_blockers := Navigator.blocker_rects([], shrine_portal)
	var forest_origin := Vector2(53.0, 334.0)
	var forest_quest_point := Vector2(760.0, 560.0)
	var safe_campaign_path := Navigator.plan(campaign_map_size, [], shrine_portal, forest_origin, forest_quest_point)
	check("campaign_astar_avoids_non_target_shrine_exit",
		safe_campaign_path.size() >= 2
		and not Navigator.segment_clear(forest_origin, forest_quest_point, shrine_blockers)
		and Navigator.path_clear(safe_campaign_path, shrine_blockers), safe_campaign_path)

	obs = base_observation()
	obs.player.x = forest_origin.x
	obs.player.y = forest_origin.y
	obs.navigation = {
		"enabled": true, "current_map": "forest", "target_map": "forest",
		"target_kind": "quest_point", "has_target": true, "target_x": forest_quest_point.x, "target_y": forest_quest_point.y,
		"has_waypoint": true, "waypoint_x": forest_quest_point.x, "waypoint_y": forest_quest_point.y,
		"waypoint_kind": "quest_point", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": forest_origin.x, "player_y": forest_origin.y,
		"map_width": campaign_map_size.x, "map_height": campaign_map_size.y,
		"walls": [], "exits": shrine_portal
	}
	action = Agent.decide(obs)
	var first_safe_waypoint := Vector2(float(action.get("waypoint_x", -1.0)), float(action.get("waypoint_y", -1.0)))
	check("campaign_agent_uses_collision_aware_route_around_optional_shrine",
		action.type == "move" and action.get("route", "") == "astar"
		and Navigator.segment_clear(forest_origin, first_safe_waypoint, shrine_blockers), action)

	# Regression: the Dungeon's southern Forest portal sits inside the
	# thick bottom-boundary wall. A* must carve only that portal corridor open.
	var dungeon_exit_rows := [
		{"to": "forest", "x": 400.0, "y": 780.0, "w": 120.0, "h": 20.0},
		{"to": "shrine_weight", "x": 70.0, "y": 600.0, "w": 44.0, "h": 16.0}
	]
	var dungeon_boundary_walls := [
		{"x": -200.0, "y": -200.0, "w": 1400.0, "h": 200.0},
		{"x": -200.0, "y": 800.0, "w": 1400.0, "h": 200.0},
		{"x": -200.0, "y": 0.0, "w": 200.0, "h": 800.0},
		{"x": 1000.0, "y": 0.0, "w": 200.0, "h": 800.0},
		{"x": 200.0, "y": 200.0, "w": 40.0, "h": 40.0},
		{"x": 400.0, "y": 120.0, "w": 40.0, "h": 220.0},
		{"x": 600.0, "y": 380.0, "w": 220.0, "h": 40.0},
		{"x": 300.0, "y": 480.0, "w": 40.0, "h": 180.0}
	]
	var dungeon_exit_origin := Vector2(467.25995, 747.79736)
	var dungeon_exit_goal := Vector2(460.0, 790.0)
	var dungeon_exit_blockers := Navigator.blocker_rects(dungeon_boundary_walls, dungeon_exit_rows, "forest")
	var dungeon_exit_path := Navigator.plan(
		Vector2(1000.0, 800.0), dungeon_boundary_walls, dungeon_exit_rows,
		dungeon_exit_origin, dungeon_exit_goal, "forest"
	)
	check("campaign_astar_reaches_exit_through_bottom_boundary_aperture",
		dungeon_exit_path.size() >= 2
		and dungeon_exit_path[-1].distance_to(dungeon_exit_goal) <= 5.0
		and Navigator.path_clear(dungeon_exit_path, dungeon_exit_blockers), dungeon_exit_path)

	# The old 18px stop radius left the player outside this 14px-high portal.
	# A* must keep steering into the intended forest exit until the trigger is entered.
	obs = base_observation()
	obs.player.x = 341.149
	obs.player.y = 497.657
	obs.navigation = {
		"enabled": true, "current_map": "shrine_embers", "target_map": "forest",
		"target_kind": "quest_point", "has_target": true, "target_x": 760.0, "target_y": 560.0,
		"has_waypoint": true, "waypoint_x": 340.0, "waypoint_y": 513.0,
		"waypoint_kind": "exit", "next_map": "forest", "tutorial_step": "", "training_live": false,
		"player_x": 341.149, "player_y": 497.657,
		"map_width": 680.0, "map_height": 520.0, "walls": [],
		"exits": [{"to": "forest", "x": 320.0, "y": 506.0, "w": 40.0, "h": 14.0}]
	}
	action = Agent.decide(obs)
	check("campaign_navigation_keeps_moving_until_inside_exit_trigger",
		action.type == "move" and action.reason == "navigate_to_map_exit" and float(action.y) > 0.0, action)
	obs.player.y = 511.5
	obs.navigation.player_y = 511.5
	action = Agent.decide(obs)
	check("campaign_navigation_stops_only_at_exit_center",
		action.type == "none" and action.reason == "navigation_target_reached", action)

	print("OFFLINE_AGENT_POLICY_TEST_JSON " + JSON.stringify({"fails": fails}))
	get_tree().quit(1 if not fails.is_empty() else 0)
