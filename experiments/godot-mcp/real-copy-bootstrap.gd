extends Node
## CI-only bootstrap. This file is copied into a disposable Divslayer clone by GitHub Actions.
## The model-facing player gateway never exposes this script, its file, or its internal setup calls.

const MAP_KEYS := [
	"village", "forest", "dungeon", "camp", "peaks", "shadowfen", "sanctum",
	"shrine_shadows", "shrine_embers", "shrine_weight", "shrine_fuse",
	"shrine_tides", "shrine_light", "shrine_echoes", "trial", "damavand",
	"zahhakcave", "emberforge", "frostvale", "wyrmhollow", "alborz", "alborz_eyrie",
]

func _ready() -> void:
	call_deferred("_boot_disposable_session")

func _boot_disposable_session() -> void:
	for _i in range(8):
		await get_tree().process_frame

	var hero_class := OS.get_environment("DIVSLAYER_AGENT_CLASS").to_lower()
	if hero_class not in ["warrior", "mage", "rogue", "paladin"]:
		push_error("DIVSLAYER_AGENT_CLASS is not an approved player class")
		return

	var stage := OS.get_environment("DIVSLAYER_AGENT_STAGE").to_lower()
	var target_map := OS.get_environment("DIVSLAYER_AGENT_MAP").to_lower()
	var target_boss := OS.get_environment("DIVSLAYER_AGENT_BOSS").to_lower()
	if stage not in ["forest", "village", "boss", "region"]:
		push_error("DIVSLAYER_AGENT_STAGE is not an approved scenario")
		return
	if stage == "region" and target_map not in MAP_KEYS:
		push_error("Region smoke requires an approved DIVSLAYER_AGENT_MAP")
		return
	if target_map != "" and target_map not in MAP_KEYS:
		push_error("DIVSLAYER_AGENT_MAP is not an approved Divslayer map key")
		return

	var main := get_tree().root.get_node_or_null("Main")
	if main == null or not main.has_method("_on_start"):
		push_error("Could not locate Divslayer's main game controller")
		return

	# Scenario setup belongs to the runner, not the agent. From this point on
	# the agent receives only screenshots and bounded real keyboard events.
	main.call("_on_start", hero_class, false)

	# The all-map matrix is a scene/camera/input smoke test, not a balance or
	# combat test. Initialize a deterministic full-health hero in this disposable
	# project copy BEFORE the first map transition so hazards/nearby enemies
	# cannot kill low-HP classes during scene bootstrap or bridge startup.
	# This never changes the production player, HP, damage, or save data.
	var initial_player = main.get("player")
	if is_instance_valid(initial_player):
		Game.hp = Game.max_hp()
		initial_player.invuln = maxf(float(initial_player.invuln), 120.0)

	await get_tree().process_frame
	await get_tree().process_frame

	match stage:
		"forest":
			# Mage starts in the quiet eastern clearing, away from the first slime spawn.
			# Its low starting HP made the previous 70px spawn distance an immediate death.
			var forest_spawn := Vector2(1000, 700) if hero_class == "mage" else Vector2(230, 220)
			main.call("goto_map", "forest", forest_spawn)
		"village":
			pass
		"boss":
			if target_map != "" and target_boss != "":
				var boss_spawn := _near_boss_spawn(main, target_map, target_boss)
				if boss_spawn == Vector2.INF:
					push_error("No safe player spawn found near the selected boss arena: " + target_map + "/" + target_boss)
					return
				if target_map == "dungeon":
					Game.set_q(1, "active")
					Game.set_quest_step("q1", "boss_ready")
				main.call("goto_map", target_map, boss_spawn)
				# This stage verifies arena loading, framing and bounded player input,
				# not combat. Hold only the selected boss in the game's existing
				# parley state inside this disposable copy so the target remains
				# visible beside the player without attacking during MCP startup.
				var selected_boss_node: Node = null
				# goto_map can finish before deferred enemy-spawn work has entered
				# the scene tree. Wait a bounded number of frames for the selected
				# boss; otherwise the harness would return before creating its
				# health monitor and MCP would report an empty mcp_watch group.
				for spawn_attempt in range(20):
					for arena_enemy in get_tree().get_nodes_in_group("enemies"):
						if not is_instance_valid(arena_enemy) or arena_enemy.dead:
							continue
						# Include scripted minibosses such as camp Captain/Ashkbus. They share the enemies group
						# but intentionally are not flagged boss=true (unlike full arena bosses).
						if str(arena_enemy.get("type")) == target_boss:
							selected_boss_node = arena_enemy
							break
					if selected_boss_node != null:
						break
					await get_tree().process_frame
				if selected_boss_node == null:
					push_error("Selected boss did not spawn in disposable arena after 20 frames: " + target_map + "/" + target_boss)
					return
				# This stage verifies arena loading, framing and bounded player input,
				# not combat. Keep only the selected target in its existing parley
				# state in this disposable copy; its visual sprite remains present.
				selected_boss_node.set("parley", true)
				selected_boss_node.set("engaged", false)
			else:
				Game.set_q(1, "active")
				Game.set_quest_step("q1", "boss_ready")
				main.call("goto_map", "dungeon", Vector2(715, 670))
		"region":
			var region_spawn := _map_entry_position(target_map)
			if target_map == "dungeon":
				Game.set_q(1, "active")
				Game.set_quest_step("q1", "boss_ready")
			main.call("goto_map", target_map, region_spawn)

	# Apply the game's normal safe-arrival grace after the CI harness moves the hero
	# away from the village. Without this, a low-health Rogue can be killed before
	# the player agent receives its first screenshot.
	if main.has_method("_safe_arrival"):
		main.call("_safe_arrival")

	# Region/boss smoke cases only validate map loading, camera framing and bounded
	# keyboard injection. The model agent does not perform sustained combat here.
	# Keep the disposable test hero invulnerable while the MCP editor bridge starts
	# and the screenshot/input probe runs; otherwise enemies or map hazards can kill
	# a low-health class before the harness reaches its first assertion. This change
	# exists only in the temporary CI copy and never touches production game code.
	if stage in ["boss", "region"]:
		var test_player = main.get("player")
		if is_instance_valid(test_player):
			Game.hp = Game.max_hp()
			test_player.invuln = maxf(float(test_player.invuln), 120.0)

	# Region and boss matrix jobs are bounded scene/camera/input smoke tests, not
	# combat trials. A few maps place ordinary enemies beside the intended camera
	# position; the game's 3.5-second arrival grace can expire while the MCP bridge
	# connects. In the disposable test copy only, extend calm for ordinary enemies
	# in this active world so the smoke harness can capture and send its inputs.
	# Do not modify HP, damage, movement speed, boss AI, or production game code.
	if stage in ["boss", "region"]:
		var active_world: Variant = main.get("world")
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or enemy.dead or enemy.boss or enemy.world != active_world:
				continue
			enemy.alert = false
			enemy.calm = maxf(float(enemy.calm), 60.0)

	# Harness-only health/death observation. This node is in the disposable copy
	# only and is never exposed through the model-facing player proxy.
	var monitor_script := load("res://agent_ci/player_health_monitor.gd")
	if monitor_script == null:
		push_error("Could not load the CI-only player health monitor")
		return
	var monitor := Node.new()
	monitor.name = "PlayerAgentHealthMonitor"
	monitor.set_script(monitor_script)
	monitor.add_to_group("mcp_watch")
	main.add_child(monitor)

	await get_tree().process_frame
	queue_free()

func _map_entry_position(map_key: String) -> Vector2:
	var md: Dictionary = Game.map_data(map_key)
	var data: Dictionary = md.get("data", {})
	var player_start = data.get("playerStart", {})
	if typeof(player_start) == TYPE_DICTIONARY and player_start.has("x") and player_start.has("y"):
		return Vector2(float(player_start["x"]), float(player_start["y"]))

	# Maps without an authored playerStart use the spawn point on a neighbouring
	# map's exit. It is the same coordinate used by normal world travel.
	for source_key in MAP_KEYS:
		var source_data: Dictionary = Game.map_data(source_key).get("data", {})
		for exit_data in source_data.get("exits", []):
			if str(exit_data.get("to", "")) == map_key:
				return Vector2(
					float(exit_data.get("spawnX", float(data.get("w", 1000)) * 0.5)),
					float(exit_data.get("spawnY", float(data.get("h", 800)) * 0.5))
				)

	return Vector2(float(data.get("w", 1000)) * 0.5, float(data.get("h", 800)) * 0.5)

func _near_boss_spawn(_main: Node, map_key: String, boss_key: String) -> Vector2:
	var world_graph: Dictionary = Game.world_graph()
	var map_entry: Dictionary = world_graph.get(map_key, {})
	var boss_entries: Dictionary = map_entry.get("bosses", {})
	var raw_position = boss_entries.get(boss_key, [])
	if typeof(raw_position) != TYPE_ARRAY or raw_position.size() < 2:
		return Vector2.INF

	var target_position := Vector2(float(raw_position[0]), float(raw_position[1]))
	var map_data: Dictionary = Game.map_data(map_key).get("data", {})
	var map_width := float(map_data.get("w", 1000))
	var map_height := float(map_data.get("h", 800))
	var other_boss_positions: Array[Vector2] = []
	for other_key in boss_entries:
		if str(other_key) == boss_key:
			continue
		var other_raw = boss_entries[other_key]
		if typeof(other_raw) == TYPE_ARRAY and other_raw.size() >= 2:
			other_boss_positions.append(Vector2(float(other_raw[0]), float(other_raw[1])))

	# Boss-stage smoke tests inspect the arena and send bounded inputs; they are
	# not combat tests. Pick a nearby unobstructed point so the player and selected
	# boss are both in view. The bootstrap holds this boss in parley in the
	# disposable copy; ordinary enemies are calmed separately during MCP startup.
	var best_candidate: Vector2 = Vector2.INF
	var best_score: float = -INF
	var radii: Array[float] = [220.0, 260.0, 300.0]
	for radius_index in range(radii.size()):
		var radius: float = radii[radius_index]
		for angle_index in range(24):
			var angle: float = TAU * float(angle_index) / 24.0
			var candidate: Vector2 = target_position + Vector2(cos(angle), sin(angle)) * radius
			if candidate.x < 64.0 or candidate.y < 64.0 or candidate.x > map_width - 64.0 or candidate.y > map_height - 64.0:
				continue

			var actor_rect := Rect2(candidate - Vector2(10, 20), Vector2(20, 20))
			var blocked := false
			for wall in map_data.get("walls", []):
				var wall_rect := Rect2(float(wall["x"]), float(wall["y"]), float(wall["w"]), float(wall["h"]))
				if actor_rect.intersects(wall_rect):
					blocked = true
					break
			if blocked:
				continue
			for hazard in map_data.get("hazards", []):
				var hazard_rect := Rect2(float(hazard["x"]), float(hazard["y"]), float(hazard["w"]), float(hazard["h"]))
				if actor_rect.intersects(hazard_rect):
					blocked = true
					break
			if blocked:
				continue

			var nearest_other_boss := INF
			for other_position in other_boss_positions:
				nearest_other_boss = min(nearest_other_boss, candidate.distance_to(other_position))
			if nearest_other_boss < 180.0:
				continue

			var target_distance: float = candidate.distance_to(target_position)
			var score: float = 1000.0 - abs(target_distance - 260.0) + nearest_other_boss * 0.05
			if score > best_score:
				best_score = score
				best_candidate = candidate

	return best_candidate
