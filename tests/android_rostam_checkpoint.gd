extends Node
## Generate a disposable halfway save with the production writer, then
## exercise the normal Continue button and the genuine yard input path.

const START := Vector2(530, 302)
var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func verify(ok: bool, label: String) -> bool:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
	return ok

func run(m: Node) -> void:
	main = m
	var folder := OS.get_environment("DIVSLAYER_ROSTAM_FIXTURE_DIR")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder) \
			or OS.get_environment("XDG_DATA_HOME").is_empty() or Game.has_save():
		verify(false, "rostam_needs_empty_isolated_profile_and_output")
		get_tree().quit(1)
		return
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_lang("fa")
	for k in ["sound", "music", "shake", "left_hand"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 1)
	Game.state["map"] = "village"
	Game.state["x"] = START.x
	Game.state["y"] = START.y
	Game.Tut.start()
	Game.Tut.st()["rolls"] = 1
	Game.Tut.set_step("roll")
	for pair in [[Game.SAVE_PATH, "save.json"], [Game.SETTINGS_PATH, "settings.json"]]:
		var data := FileAccess.get_file_as_bytes(pair[0])
		var file := FileAccess.open(folder.path_join(pair[1]), FileAccess.WRITE)
		if not verify(not data.is_empty() and file != null, "rostam_fixture_" + pair[1]):
			get_tree().quit(1)
			return
		file.store_buffer(data)
		file.close()

	main.show_menu()
	await frames(18)
	if not await _continue():
		get_tree().quit(1)
		return
	var before: float = Game.hp
	await _shot(folder, "yard.png")
	var first := await _warning()
	if not verify(first.get("kind") == "lane" and first.get("w") == 50.0
			and main.world.bossfx.in_lane(first), "rostam_continue_halfway_opens_lane_not_ring"):
		get_tree().quit(1)
		return
	var axis: Vector2 = (first["b"] - first["pos"]).normalized()
	var p: Node = main.player
	verify(absf(axis.dot(Vector2.DOWN)) > 0.99, "rostam_first_lane_is_vertical_from_seed")
	await _shot(folder, "lane.png")
	if not await _respond(first, axis):
		get_tree().quit(1)
		return
	verify(Game.Tut.step() == "roll" and Game.Tut.st()["rolls"] == 1
		and is_equal_approx(Game.hp, before), "rostam_parallel_touch_roll_does_not_pass")
	var second := await _warning()
	if not verify(second.get("kind") == "lane", "rostam_repeat_offers_lane"):
		get_tree().quit(1)
		return
	axis = (second["b"] - second["pos"]).normalized()
	if not await _respond(second, axis.orthogonal()):
		get_tree().quit(1)
		return
	var save: Variant = Game.read_game_save(Game.SAVE_PATH)
	verify(Game.Tut.step() == "block" and Game.Tut.st()["rolls"] == 2 and is_equal_approx(Game.hp, before)
		and typeof(save) == TYPE_DICTIONARY and save["state"]["tut"]["step"] == "block"
		and int(save["state"]["tut"]["rolls"]) == 2, "rostam_sideways_touch_roll_saves_next_drill_without_damage")
	await _shot(folder, "block.png")
	main._quit_to_title()
	await frames(18)
	if await _continue():
		verify(Game.Tut.step() == "block" and Game.Tut.st()["rolls"] == 2
			and is_equal_approx(Game.hp, before), "rostam_second_continue_keeps_next_drill")
	if not failures:
		print("DIVSLAYER_ROSTAM_CHECKPOINT_LOCAL_PASS")
	get_tree().quit(1 if failures else 0)

func _continue() -> bool:
	var button: Button = main.menu.find_child("Continue", true, false)
	if not verify(is_instance_valid(button) and button.is_visible_in_tree(), "rostam_real_continue_button"):
		return false
	var pos: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	print("ROSTAM_CONTINUE_FRACTION ", pos / get_viewport().get_visible_rect().size)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.pressed = down
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		get_viewport().push_input(e, true)
		await frames(1)
	await frames(24)
	return verify(is_instance_valid(main.world) and main.world.key == "village", "rostam_continue_loads_zabol")

func _warning() -> Dictionary:
	for i in 310:
		for mark in main.world.bossfx.tele:
			if mark.get("en") == null and not mark.get("done", false):
				return mark
		await frames(1)
	return {}

func _respond(mark: Dictionary, direction: Vector2) -> bool:
	for i in 100:
		if mark.get("done", false) or float(mark.get("t", 0.0)) < 0.25:
			break
		await frames(1)
	if not verify(not mark.get("done", false), "rostam_response_while_lane_live"):
		return false
	var p: Node = main.player
	var count: int = p.rolls_n
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("dodge", {})
	if not verify(not button.is_empty(), "rostam_native_dodge_control"):
		return false
	var xf: Transform2D = pad.get_global_transform_with_canvas()
	var home := Vector2(pad.size.x * 0.22, pad.size.y * 0.69)
	_touch(6, xf * home, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 6
	drag.position = xf * (home + direction * 60.0)
	get_viewport().push_input(drag, true)
	_touch(7, xf * button["pos"], true)
	await frames(1)
	_touch(7, xf * button["pos"], false)
	_touch(6, drag.position, false)
	for i in 90:
		if mark.get("done", false):
			break
		await frames(1)
	await frames(3)
	return verify(mark.get("done", false) and p.rolls_n == count + 1, "rostam_touch_roll_really_reached_game")

func _touch(idx: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.pressed = down
	e.position = pos
	get_viewport().push_input(e, true)

func _shot(folder: String, key: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(key))
