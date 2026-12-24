extends Node
## Loads every registered runtime map through Main.goto_map() and validates
## map dimensions, exit targets, instantiated exit nodes, and exit bounds.
## Run: godot --headless --fixed-fps 60 --path . -- --test res://tests/mapintegritytest.gd

const SceneRegistry = preload("res://scripts/world_scene_registry.gd")

var main: Node
var results: Dictionary = {}
var fails: Array[String] = []
var loaded_maps: Array[String] = []

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))

func run(m: Node) -> void:
	main = m
	await frames(1)
	Game.lang = "en"
	Game.new_game("warrior")
	main.start_world()
	await frames(3)

	var graph: Dictionary = Game.world_graph()
	var map_keys: Array = graph.keys()
	map_keys.sort()
	check("map_registry_is_nonempty", not map_keys.is_empty(), {"registered_maps": map_keys.size()})
	var scene_keys: Array = SceneRegistry.SCENES.keys()
	scene_keys.sort()
	check("scene_registry_exactly_matches_world_graph", scene_keys == map_keys, scene_keys)
	var hero: Node = main.player
	var scene_failures: Array[String] = []
	var scene_paths: Array[String] = []

	var missing_targets: Array[String] = []
	for map_key in map_keys:
		var graph_node: Dictionary = graph.get(map_key, {})
		for exit_def in graph_node.get("exits", []):
			var target := str(exit_def.get("to", ""))
			if target == "" or not graph.has(target):
				missing_targets.append("%s -> %s" % [map_key, target])
	check("static_exit_targets_exist", missing_targets.is_empty(), missing_targets)

	var dimension_failures: Array[String] = []
	var load_failures: Array[String] = []
	var exit_failures: Array[String] = []
	var bounds_failures: Array[String] = []
	var exit_counts: Dictionary = {}
	var npc_counts: Dictionary = {}
	var boss_counts: Dictionary = {}

	for map_key in map_keys:
		var md: Dictionary = Game.map_data(str(map_key))
		var map_data: Dictionary = md.get("data", {})
		var expected_size := Vector2(float(map_data.get("w", 0)), float(map_data.get("h", 0)))
		var registry_node: Dictionary = graph.get(map_key, {})
		var registry_size := Vector2(float(registry_node.get("w", 0)), float(registry_node.get("h", 0)))
		if not expected_size.is_equal_approx(registry_size):
			dimension_failures.append("%s map data size %s differs from world graph %s" % [map_key, expected_size, registry_size])
		if expected_size.x <= 0.0 or expected_size.y <= 0.0:
			dimension_failures.append("%s has invalid data dimensions %s" % [map_key, expected_size])
			continue

		main.goto_map(str(map_key), expected_size * 0.5)
		await frames(2)
		var world: Node2D = main.world
		if not is_instance_valid(world) or world.key != str(map_key):
			load_failures.append("%s: Main.goto_map did not create the requested world" % map_key)
			continue
		loaded_maps.append(str(map_key))
		var scene_path: String = SceneRegistry.scene_path(str(map_key))
		if world.scene_file_path != scene_path or world.scene_map_key != str(map_key) or world.scene_data_path != "res://data/Maps/" + str(map_key) + ".json" or scene_path in scene_paths:
			scene_failures.append("%s has wrong/non-distinct map scene identity: %s" % [map_key, world.scene_file_path])
		scene_paths.append(scene_path)
		var ground := world.get_node_or_null("Ground") as Sprite2D
		var expected_ground := Game.ART + "Maps/" + str(md.get("groundFile", str(map_key) + "_ground.jpg"))
		if ground == null or ground.texture == null or ground.texture.resource_path != expected_ground or not ground.scale.is_equal_approx(Vector2.ONE / float(md.get("groundScale", 2.0))):
			scene_failures.append("%s scene ground does not match map" % map_key)
		var anchor := world.get_node_or_null("EntryFeet") as Marker2D
		var spawn: Variant = map_data.get("playerStart")
		var expected_feet := Vector2(float(spawn["x"]) + 13.0, float(spawn["y"]) + 34.0) if spawn is Dictionary else expected_size * 0.5
		if anchor == null or not anchor.position.is_equal_approx(expected_feet) or not world.start_feet().is_equal_approx(expected_feet):
			scene_failures.append("%s scene arrival marker does not match map" % map_key)
		if main.player != hero or main.player.get_parent() != world.ysort or get_tree().get_nodes_in_group("player").size() != 1:
			scene_failures.append("%s changed or duplicated the persistent hero" % map_key)
		if not world.size.is_equal_approx(expected_size):
			dimension_failures.append("%s expected %s but World built %s" % [map_key, expected_size, world.size])

		var actual_exits: Array[Node] = []
		for exit_node in get_tree().get_nodes_in_group("exits"):
			if is_instance_valid(exit_node) and exit_node.get_parent() == world:
				actual_exits.append(exit_node)
		exit_counts[map_key] = actual_exits.size()
		npc_counts[map_key] = int(world.stats.get("npcs", 0))
		boss_counts[map_key] = int(world.stats.get("enemies", 0))

		var graph_map: Dictionary = graph.get(map_key, {})
		var declared_exits: Array = graph_map.get("exits", [])
		var declared_exit_count: int = declared_exits.size()
		if actual_exits.size() < declared_exit_count:
			exit_failures.append("%s: built %d exits, registry declares %d" % [map_key, actual_exits.size(), declared_exit_count])
		if actual_exits.size() != int(world.stats.get("exits", -1)):
			exit_failures.append("%s: exit group count %d differs from World.stats %d" % [
				map_key, actual_exits.size(), int(world.stats.get("exits", -1))
			])

		for exit_node in actual_exits:
			var target := str(exit_node.get_meta("to", ""))
			if target == "" or not graph.has(target):
				exit_failures.append("%s has exit with unknown target %s" % [map_key, target])
			var rect: Rect2 = exit_node.get_meta("rect", Rect2())
			if rect.size.x <= 0.0 or rect.size.y <= 0.0 \
					or rect.position.x < -0.1 or rect.position.y < -0.1 \
					or rect.end.x > world.size.x + 0.1 or rect.end.y > world.size.y + 0.1:
				bounds_failures.append("%s -> %s at %s outside %s" % [map_key, target, rect, world.size])

	check("all_registered_maps_loaded", loaded_maps.size() == map_keys.size(), {
		"loaded": loaded_maps.size(), "registered": map_keys.size(), "failed": load_failures
	})
	check("all_maps_use_distinct_live_packed_scenes", scene_failures.is_empty() and scene_paths.size() == map_keys.size(), scene_failures)
	check("world_dimensions_match_map_data", dimension_failures.is_empty(), dimension_failures)
	check("all_instantiated_exits_have_valid_targets_and_counts", exit_failures.is_empty(), exit_failures)
	check("all_instantiated_exit_rectangles_are_in_bounds", bounds_failures.is_empty(), bounds_failures)

	printerr("MAPINTEGRITY_JSON " + JSON.stringify({
		"registered_maps": map_keys.size(),
		"loaded_maps": loaded_maps,
		"exit_counts": exit_counts,
		"npc_counts": npc_counts,
		"enemy_counts": boss_counts,
		"failures": fails,
		"results": results
	}))
	get_tree().quit(1 if not fails.is_empty() else 0)
