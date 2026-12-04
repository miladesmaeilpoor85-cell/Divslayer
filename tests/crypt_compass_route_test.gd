extends "res://tests/questpointtest.gd"
## Follow the actual compass heading from the second clue through the north exit.
## Enemies are removed to isolate wayfinding; no repositioning after the clue.

const POINTS := {"forest_banner": Vector2(420, 250), "forest_wagon": Vector2(760, 560),
	"forest_stone": Vector2(950, 730)}

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	var saved: Dictionary = Game.settings.duplicate()
	var saved_lang: String = Game.lang
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_setting("compass", 1)
	main.start_world()
	await frames(9)
	for locale in ["fa", "en"]:
		Game.set_lang(locale)
		Game.set_setting("left_hand", locale == "en")
		for id in POINTS:
			for offset in [Vector2(0, 24), Vector2(-24, 0), Vector2(24, 0)]:
				await _walk(locale, id, offset)
	for k in ["sound", "music", "shake", "fx", "compass", "left_hand"]:
		Game.set_setting(k, saved[k])
	Game.set_lang(saved_lang)
	get_tree().quit(0 if fails.is_empty() else 1)

func _walk(locale: String, id: String, offset: Vector2) -> void:
	Game.new_game("warrior")
	Game.Tut.skip()
	main.player.revive()
	Game.elder_lines()
	var first := "forest_banner" if id != "forest_banner" else "forest_wagon"
	Game.quest_point_interact("forest", first)
	main.goto_map("forest", POINTS[id] + offset)
	await frames(45)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world == main.world:
			e.queue_free()
	await frames(3)
	var clue := quest_point(id)
	var label := "%s_%s_%d_%d" % [locale, id, offset.x, offset.y]
	if not is_instance_valid(clue):
		check("live_second_clue_" + label, false)
		return
	main._on_interact(clue)
	await frames(2)
	await finish_dialogue()
	await frames(25)
	var p: Node = main.player
	var start: Vector2 = p.global_position
	var cp := Game.compass_point("forest")
	check("second_clue_targets_northern_gate_" + label, Game.q1_crypt_open() and Game.quest_step("q1") == "crypt_entry"
		and cp.get("pos") == Vector2(560, 10) and cp.get("exit"), [cp, start])
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	check("heading_visible_at_clue_" + label, compass.visible)
	var hp: float = Game.hp
	var danger := 0
	var wall_frames := 0
	var near_gate := Vector2.ZERO
	var steps := 0
	var trail: Array[Vector2] = []
	for i in 445:
		if main.switching or main.world.key != "forest":
			break
		p.joy = Vector2.from_angle(compass.rotation)
		for h in main.world.hazards:
			if h["rect"].intersects(p.body_rect()):
				danger += 1
		if p.get_slide_collision_count() > 0:
			wall_frames += 1
		near_gate = p.global_position
		if i % 45 == 0:
			trail.append(near_gate.round())
		steps = i + 1
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(50)
	check("compass_walk_reaches_crypt_" + label, main.world.key == "dungeon"
		and Game.quest_step("q1") == "crypt_inscription" and live_arzhang_count() == 0,
		[main.world.key, steps, near_gate.round(), trail])
	check("compass_walk_does_not_scrape_walls_" + label, wall_frames == 0, wall_frames)
	check("compass_walk_avoids_ground_hazards_" + label, danger == 0 and is_equal_approx(hp, Game.hp),
		[danger, hp - Game.hp])
