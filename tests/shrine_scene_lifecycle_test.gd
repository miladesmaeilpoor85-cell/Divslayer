extends "res://tests/questpointtest.gd"
## Verify the ten independently authored puzzle controller scenes, not just
## the existence of files. Existing puzzle tests cover their actual solutions.
const Registry = preload("res://scripts/shrine_scene_registry.gd")

func run(m: Node) -> void:
	main = m
	if Game.has_save():
		check("fresh_disposable_profile", false)
		get_tree().quit(2)
		return
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("fx", 0)
	var expected: Array = Game.SHRINE_ORDER.duplicate()
	expected.append_array(["shrine_glen_storehouse", "shrine_crypt_lightgallery", "shrine_sanctum_icearchive"])
	var keys: Array = Registry.SCENES.keys()
	keys.sort()
	expected.sort()
	check("all_ten_puzzle_keys", keys == expected and keys.size() == 10, [keys, expected])
	var player_id: int = main.player.get_instance_id()
	var previous: Node = null
	var paths := {}
	for key: String in keys:
		var pieces: Array = Game.map_data(key).get("v16objs", [])
		var authored: Node2D = Registry.instantiate_shrine(key)
		var path: String = Registry.scene_path(key)
		check("authored_scene_" + key, is_instance_valid(authored) and authored.scene_file_path == path and authored.scene_shrine_key == key)
		if authored == null:
			continue
		var anchors: Node2D = authored.get_node("PieceAnchors")
		check("owned_draw_layers_" + key, authored.get_node("ShrineFloor").owner == authored and authored.get_node("Beam").owner == authored and anchors.owner == authored)
		check("authored_piece_count_" + key, anchors.get_child_count() == pieces.size() and authored.authored_piece_definitions(pieces).size() == pieces.size())
		var marker: Marker2D = anchors.get_child(0)
		marker.position.x += 1.0
		check("mismatched_marker_rejected_" + key, authored.authored_piece_definitions(pieces).is_empty())
		authored.free()
		var d: Dictionary = Game.map_data(key).get("data", {})
		var spawn: Dictionary = d.get("playerStart", {"x":327,"y":443})
		main.goto_map(key, Vector2(float(spawn["x"])+13.0,float(spawn["y"])+34.0))
		await frames(10)
		var sh: Node = main.world.shrine
		check("real_live_controller_" + key, is_instance_valid(sh) and sh.scene_file_path == path and sh.get_parent() == main.world and sh.floor_node == sh.get_node("ShrineFloor") and sh.beam_node == sh.get_node("Beam"))
		if not is_instance_valid(sh):
			continue
		paths[path] = true
		var expected_pieces := pieces.filter(func(p): return str(p.get("t", "")) != "water")
		var geometry_ok: bool = sh.objs.size() == expected_pieces.size()
		var differences: Array = []
		for i in mini(sh.objs.size(), expected_pieces.size()):
			var src: Dictionary = expected_pieces[i]
			var rect := Rect2(float(src["x"]), float(src["y"]), float(src["w"]), float(src["h"]))
			# Existing barrel rule snaps its physical footprint to the full cell.
			if str(src["t"]) == "barrel":
				rect = sh.cell_rect(Vector2i(int(src["cx"]), int(src["cy"])))
			if sh.objs[i]["t"] != src["t"] or sh.objs[i]["rect"] != rect:
				differences.append([src["t"],rect,sh.objs[i]["rect"]])
				geometry_ok = false
		check("native_piece_geometry_" + key, geometry_ok, [sh.objs.size(), expected_pieces.size(), differences])
		check("one_player_and_prior_controller_freed_" + key, main.player.get_instance_id() == player_id and get_tree().get_nodes_in_group("player").size() == 1 and not is_instance_valid(previous))
		previous = sh
	main.goto_map("village", Game.ZABOL_RESPAWN)
	await frames(10)
	check("all_unique_puzzle_scenes_and_clean_return", paths.size() == 10 and main.world.shrine == null and not is_instance_valid(previous) and main.player.get_instance_id() == player_id)
	check("all_expected_checks", results.size() == 72)
	printerr("SHRINE_SCENE_LIFECYCLE_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
