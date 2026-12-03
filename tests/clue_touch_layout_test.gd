extends Node
## A real forest quest label must not tuck underneath the touch buttons.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func point(id: String) -> Node2D:
	for node in get_tree().get_nodes_in_group("quest_points"):
		if is_instance_valid(node) and node.get_meta("point_id", "") == id:
			return node
	return null

func screen_bounds(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

func over_buttons(rect: Rect2) -> bool:
	var pad: Control = main.hud.pad
	for spec in pad.buttons().values():
		var extent := Vector2.ONE * (float(spec["r"]) + 4.0)
		var bounds: Rect2 = pad.get_global_transform_with_canvas() * Rect2(Vector2(spec["pos"]) - extent, extent * 2.0)
		if rect.intersects(bounds):
			return true
	return false

func screenshot(label: String) -> void:
	var out := OS.get_environment("CLUE_SHOTS")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(out.path_join(label + ".png"))

func tap_talk() -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	if button.is_empty():
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await frames(1)
	return true

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "forest_clues")
	main.start_world()
	await frames(5)
	main.goto_map("forest", Vector2(761, 581))
	main.player.cam.position_smoothing_enabled = false
	for foe in get_tree().get_nodes_in_group("enemies"):
		foe.queue_free()
	await frames(30)

	var stone := point("forest_stone")
	var wagon := point("forest_wagon")
	if not is_instance_valid(stone) or not is_instance_valid(wagon):
		check("forest_clues_exist", false)
		get_tree().quit(1)
		return
	var plate := stone.get_node("NamePlate") as Label
	var wanted := stone.get_global_transform_with_canvas() * Rect2(Vector2(-plate.size.x * 0.5, -62.0), plate.size)
	check("real_forest_clue_authored_position_conflicts_with_touch", over_buttons(wanted), wanted)
	var stone_glyph: Node2D = stone.get_node("QuestGlyph")
	check("dense_persian_layout_keeps_clue_marker_but_never_draws_text_under_buttons",
		stone_glyph.is_visible_in_tree() and plate.text.contains("خاکستر")
			and (not plate.is_visible_in_tree() or not over_buttons(screen_bounds(plate))), [plate.visible, screen_bounds(plate)])
	var wagon_plate: Label = wagon.get_node("NamePlate")
	check("clear_clue_keeps_its_authored_nameplate",
		wagon_plate.is_visible_in_tree() and wagon_plate.position.is_equal_approx(Vector2(-wagon_plate.size.x * 0.5, -62.0)))
	await screenshot("persian_forest")

	# Find a matching real conflict with the mirrored action cluster. The camera
	# clamps at the east edge of this map; test a small grid rather than assuming
	# that a mirrored hard-coded camera coordinate is valid.
	Game.set_lang("en")
	Game.set_setting("left_hand", true)
	var mirrored_case := false
	for feet in [Vector2(580, 150), Vector2(625, 150), Vector2(600, 115), Vector2(620, 135),
			Vector2(545, 150), Vector2(555, 130), Vector2(625, 120)]:
		main.player.global_position = feet
		main.player.cam.reset_smoothing()
		await frames(4)
		var banner := point("forest_banner")
		var english := banner.get_node("NamePlate") as Label
		wanted = banner.get_global_transform_with_canvas() * Rect2(Vector2(-english.size.x * 0.5, -62.0), english.size)
		if not get_viewport().get_visible_rect().encloses(wanted) or not over_buttons(wanted):
			continue
		mirrored_case = true
		check("english_clue_title_avoids_mirrored_buttons", english.is_visible_in_tree()
			and not over_buttons(screen_bounds(english)) and english.text == "Torn Banner", screen_bounds(english))
		await screenshot("english_left")
		break
	check("found_mirrored_conflict_from_real_camera", mirrored_case)

	Game.set_lang("fa")
	Game.set_setting("left_hand", false)
	main.player.global_position = stone.global_position + Vector2(0, 24)
	main.player.cam.reset_smoothing()
	await frames(8)
	check("approaching_threatened_clue_restores_its_name_and_contextual_label",
		main.player.near_npc == stone and plate.is_visible_in_tree() and not over_buttons(screen_bounds(plate))
			and main.hud.pad._talk_target_label(stone).contains("خاکستر"))
	main.player.global_position = Vector2(761, 581)
	main.player.cam.reset_smoothing()
	await frames(8)
	var near_wagon: bool = main.player.near_npc == wagon
	var sent := await tap_talk()
	check("unchanged_touch_talk_opens_the_nearby_clue", near_wagon and sent
		and main.hud.dialogue.visible and main.hud.dialogue.name_l.text == "کاروان شکسته")
	get_tree().paused = false
	get_tree().quit(1 if failures else 0)
