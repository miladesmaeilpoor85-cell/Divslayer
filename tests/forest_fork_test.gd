extends "res://tests/questpointtest.gd"
## Follow the actual compass heading between clues, even when the arrow fades on screen.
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
			for offset in [Vector2(0, 24), Vector2(-24, 0), Vector2(24, 0), Vector2(0,-24), Vector2(-50,0), Vector2(50,0)]:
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
	main.goto_map("forest", POINTS[id] + offset)
	await frames(45)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world == main.world:
			e.queue_free()
	await frames(3)
	var clue := quest_point(id)
	var label := "%s_%s_%d_%d" % [locale, id, offset.x, offset.y]
	if not is_instance_valid(clue):
		check("live_first_clue_" + label, false)
		return
	main._on_interact(clue)
	await frames(2)
	await finish_dialogue()
	await frames(25)
	var p: Node = main.player


	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	var pin: Dictionary = compass.point
	var wanted := "forest_stone" if id == "forest_wagon" else "forest_wagon"
	if offset == Vector2(0, 24):
		main.hud.open_pause("map")
		await frames(3)
		var obj: Label = main.hud.pause.body.get_child(1) as Label
		check("fork_hint_" + label, obj != null and obj.text.contains(Game.t("Turquoise", "فیروزه‌ای")))
		main.hud.pause.close()
		await frames(3)
	var hp: float = Game.hp
	var wall_frames := 0
	var trail := []
	var steps := 0
	for i in 350:
		if main.switching or main.world.key != "forest":
			break
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","") == wanted:
			break
		p.joy = Vector2.from_angle(compass.rotation)
		if p.get_slide_collision_count() > 0:
			wall_frames += 1
		if i % 45 == 0:
			trail.append(p.global_position.round())
		steps+=1
		await frames(1)
	p.joy=Vector2.ZERO
	check("walk_" + label, pin.get("pos") == POINTS[wanted] and wall_frames == 0 and is_equal_approx(hp, Game.hp)
		and is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id", "") == wanted,
		[wanted, steps, wall_frames, hp - Game.hp, trail, p.global_position])
