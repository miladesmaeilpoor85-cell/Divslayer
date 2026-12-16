extends Node
## Exercise the integrated hint with live input events; no gamepad/touch hints or changed bindings.
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func keyboard() -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_W
		ev.keycode = KEY_W
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await frames(2)

func touch() -> void:
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 9
		ev.position = Vector2(600, 250)
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await frames(2)

func run(main: Node) -> void:
	await frames(2)
	Game.new_game("warrior")
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	get_tree().root.size = Vector2i(1280, 576)
	main.start_world()
	await frames(12)
	Game.Tut.start()
	Game.Tut.set_step("roll")
	main.player.global_position = Vector2(448, 263)
	await frames(10)
	var hud: Node = main.hud
	var row: Control = hud.root.find_child("RostamRollKeyboardHint", true, false)
	if not OS.has_feature("pc"):
		await keyboard()
		check(row == null, "non_pc_never_constructs_keyboard_hint")
		get_tree().quit(0 if failures == 0 else 1)
		return
	check(row != null, "desktop_constructs_keyboard_hint")
	if row == null:
		get_tree().quit(1)
		return
	check(not row.is_visible_in_tree(), "hidden_without_prior_input")
	for loc: String in ["fa", "en"]:
		Game.set_lang(loc)
		await touch()
		check(not row.is_visible_in_tree(), "hidden_for_touch_" + loc)
		await keyboard()
		check(row.is_visible_in_tree(), "shown_for_keyboard_during_roll_" + loc)
		var label: Label = row.get_child(1)
		var expected := "غلت با صفحه‌کلید" if loc == "fa" else "Roll (keyboard)"
		var rtl := loc == "fa"
		check(label.text == expected and row.is_layout_rtl() == rtl
			and hud.quest.get_global_rect().encloses(row.get_global_rect()), "language_and_layout_" + loc)
		var out := OS.get_environment("ROSTAM_KEY_HINT_SHOTS")
		if out != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(loc + "-keyboard.png"))
		await touch()
		check(not row.is_visible_in_tree(), "touch_hides_existing_hint_" + loc)
		if out != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(loc + "-touch.png"))
	Game.Tut.st()["rolls"] = 1
	Game.stats_changed.emit()
	await keyboard()
	check(row.is_visible_in_tree(), "also_shown_for_second_roll_drill")
	Game.Tut.set_step("block")
	await frames(3)
	check(not row.is_visible_in_tree(), "hidden_for_shield_drill")
	Game.Tut.set_step("roll")
	main.goto_map("forest", Vector2(530, 600))
	await frames(18)
	await keyboard()
	check(main.world.key == "forest" and not row.is_visible_in_tree(), "hidden_away_from_training")
	get_tree().quit(0 if failures == 0 else 1)
