extends "res://tests/crypt_inscription_handoff_test.gd"
## Follow the newly painted inlay using the actual forest exit, ordinary
## movement, real contextual Talk input; remove only roaming enemies to
## isolate the static terrain and the canonical quest sequence.
const WAYPOINTS := [
	Vector2(460, 742), Vector2(465, 714), Vector2(492, 681),
	Vector2(536, 664), Vector2(606, 664), Vector2(656, 647),
	Vector2(697, 605), Vector2(732, 574), Vector2(760, 558)
]

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(9)
	for cls in ["warrior", "mage", "rogue", "paladin"]:
		await walk_landmark(cls)
	var memory: Node = load("res://scenes/rush_memories/boss.tscn").instantiate()
	var memory_ground: Sprite2D = memory.get_node_or_null("Ground")
	check("rush_memory_retains_original_ground", memory_ground != null and memory_ground.texture.resource_path == "res://assets/art/Maps/dungeon_ground.jpg")
	memory.free()
	check("expected_checks", results.size() == 25)
	printerr("CRYPT_LANDMARK_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func walk_landmark(cls: String) -> void:
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.elder_lines()
	Game.quest_point_interact("forest", "forest_banner")
	Game.quest_point_interact("forest", "forest_wagon")
	main.goto_map("forest", Vector2(560, 127))
	await frames(45)
	var p: Node = main.player
	p.joy = Vector2.UP
	for i in 115:
		if main.switching or main.world.key != "forest":
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(47)
	check("actual_crypt_entry_" + cls, main.world.key == "dungeon" and Game.quest_step("q1") == "crypt_inscription" and live_arzhang_count() == 0, p.global_position)
	if main.world.key != "dungeon":
		return
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world:
			foe.queue_free()
	await frames(4)
	var g: Sprite2D = main.world.get_node("Ground")
	check("native_ground_binding_" + cls, g.visible and g.texture.resource_path == "res://assets/art/Maps/dungeon_inscription_route.webp" and g.texture.get_size() == Vector2(2000,1600) and g.scale == Vector2(0.5, 0.5))
	check("static_rectangles_unchanged_" + cls, Game.map_data("dungeon")["data"]["walls"].size() == 4 and main.world.hazards.is_empty() and Game.map_data("dungeon")["data"]["exits"].size() == 3)
	var point := quest_point("crypt_inscription")
	var slides := 0
	var reached := false
	var walked := true
	for target: Vector2 in WAYPOINTS:
		var step_ok := false
		for i in 130:
			if p.near_npc == point and is_instance_valid(point):
				reached = true
				step_ok = true
				break
			var delta: Vector2 = target - p.global_position
			if delta.length() < 5.0:
				step_ok = true
				break
			p.joy = delta.normalized()
			await frames(1)
			slides += p.get_slide_collision_count()
		if not step_ok:
			walked = false
			break
		if reached:
			break
	p.joy = Vector2.ZERO
	await frames(3)
	check("inlay_walk_reaches_real_inscription_" + cls, walked and slides == 0 and is_instance_valid(point) and p.near_npc == point, [p.global_position,slides])
	check("no_premature_quest_progress_" + cls, Game.quest_step("q1") == "crypt_inscription" and not main.hud.dialogue.visible and live_arzhang_count() == 0)
	var tapped := false
	if p.near_npc == point and is_instance_valid(point):
		tapped = await _tap_talk()
	check("actual_touch_still_advances_only_here_" + cls, tapped and main.hud.dialogue.visible and Game.quest_step("q1") == "boss_ready" and live_arzhang_count() == 1 and not main.hud.intro.on)
	if main.hud.dialogue.visible:
		await finish_dialogue()
