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
		"telegraph": {"active": true, "x": -20.0, "y": 0.0, "radius": 40.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.15}
	}]
	var action := Agent.decide(obs)
	check("active_telegraph_prioritizes_dodge", action.type == "dodge" and float(action.x) > 0.0, action)
	obs.enemies[0].targetable = false
	action = Agent.decide(obs)
	check("untargetable_boss_telegraph_still_prioritizes_dodge", action.type == "dodge" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.enemies = [{
		"id": "boss", "x": 30.0, "y": 0.0, "targetable": true,
		"telegraph": {"active": true, "x": -20.0, "y": 0.0, "radius": 40.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.6}
	}]
	action = Agent.decide(obs)
	check("moves_out_before_spending_dodge_iframes", action.type == "move" and action.reason == "evade_telegraph_early" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.enemies = [{
		"id": "boss", "x": 30.0, "y": 0.0, "targetable": true,
		"telegraph": {"active": true, "x": -20.0, "y": 0.0, "radius": 40.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.15}
	}]
	obs.player.dodge_ready = false
	obs.enemies[0].telegraph.remaining = 0.4
	action = Agent.decide(obs)
	check("escapes_telegraph_when_dodge_is_unavailable", action.type == "move" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.player.dodge_ready = false
	obs.enemies = [{
		"id": "boss", "x": 20.0, "y": 0.0, "targetable": true,
		"telegraph": {"active": true, "x": 0.0, "y": 0.0, "radius": 50.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.10}
	}]
	action = Agent.decide(obs)
	check("uses_perfect_parry_window_when_dodge_is_unavailable", action.type == "block" and action.reason == "perfect_parry_window", action)
	obs.player.block_ready = false
	action = Agent.decide(obs)
	check("does_not_block_without_guard", action.type == "move", action)

	obs = base_observation()
	obs.player.x = 1125.0
	obs.player.y = 400.0
	obs.bounds = {"min_x": 13.0, "min_y": 34.0, "max_x": 1132.0, "max_y": 800.0}
	obs.enemies = [{
		"id": "boss", "x": 1050.0, "y": 400.0, "targetable": true,
		"telegraph": {"active": true, "x": 1050.0, "y": 400.0, "radius": 100.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.5}
	}]
	action = Agent.decide(obs)
	check("redirects_early_escape_away_from_map_boundary", action.type == "move" and float(action.x) > 0.0 and abs(float(action.y)) > 0.1, action)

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
	obs.objective = {"kind": "quest_point", "x": 50.0, "y": 0.0, "map_key": "forest"}
	obs.interactables = [{"id": "forest_wagon", "kind": "quest_point", "point_id": "forest_wagon", "x": 50.0, "y": 0.0}]
	action = Agent.decide(obs)
	check("interacts_with_current_quest_point_in_range", action.type == "interact" and action.target_id == "forest_wagon" and action.reason == "quest_objective_interaction", action)

	obs = base_observation()
	obs.objective = {"kind": "npc", "x": 180.0, "y": 0.0, "map_key": "village"}
	action = Agent.decide(obs)
	check("follows_current_quest_npc_objective", action.type == "move" and action.reason == "approach_quest_objective" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.pickups = [{"id": "herb_node", "kind": "herb", "key": "forest:0", "x": 90.0, "y": 0.0, "distance": 90.0}]
	action = Agent.decide(obs)
	check("approaches_nearby_world_pickup", action.type == "move" and action.reason == "approach_item_pickup" and action.item_id == "herb_node" and float(action.x) > 0.0, action)

	obs = base_observation()
	obs.pickups = [{"id": "bad_pickup", "kind": "herb", "key": "forest:0", "x": NAN, "y": 0.0}]
	check("non_finite_pickup_coordinates_are_rejected", Agent.decide(obs).reason == "invalid_observation")

	obs = base_observation()
	obs.objective = {"kind": "exit", "x": 240.0, "y": 0.0, "map_key": "dungeon"}
	action = Agent.decide(obs)
	check("follows_next_exit_from_quest_compass", action.type == "move" and action.reason == "follow_quest_compass" and float(action.x) > 0.0, action)

	var wave := {"pos": Vector2.ZERO, "r": 50.0, "speed": 100.0, "hit": false}
	var wave_mark: Dictionary = Agent.wave_telegraph(Vector2(75.0, 0.0), wave)
	check("detects_expanding_shockwave_and_rolls_toward_center", not wave_mark.is_empty() and float(wave_mark.escape_x) < 0.0 and float(wave_mark.remaining) < 0.10, wave_mark)
	check("ignores_shockwave_after_it_has_passed", Agent.wave_telegraph(Vector2(25.0, 0.0), wave).is_empty())
	check("ignores_shockwave_outside_approach_window", Agent.wave_telegraph(Vector2(100.0, 0.0), wave).is_empty())

	var lob := {"to": Vector2.ZERO, "r": 48.0, "t": 0.4, "done": false}
	var lob_mark: Dictionary = Agent.lob_telegraph(Vector2(60.0, 0.0), lob)
	check("detects_incoming_boulder_landing_area", not lob_mark.is_empty() and float(lob_mark.escape_x) > 0.0 and is_equal_approx(float(lob_mark.remaining), 0.4), lob_mark)
	check("ignores_boulder_outside_landing_area", Agent.lob_telegraph(Vector2(90.0, 0.0), lob).is_empty())

	obs = base_observation()
	obs.player.dead = true
	check("dead_player_emits_no_action", Agent.decide(obs).reason == "player_dead")
	check("invalid_threshold_emits_no_action", Agent.decide(base_observation(), 2.0).type == "none")

	print("OFFLINE_AGENT_POLICY_TEST_JSON " + JSON.stringify({"fails": fails}))
	get_tree().quit(1 if not fails.is_empty() else 0)
