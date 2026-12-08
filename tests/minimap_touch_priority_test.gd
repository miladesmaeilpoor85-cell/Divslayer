extends "res://tests/touch_attack_cancel_test.gd"
## Real viewport events through gameplay HUD; no direct calls to minimap or TouchPad handlers.

func drag(index: int, from: Vector2, dest: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = dest
	ev.relative = dest - from
	get_viewport().push_input(ev, true)

func mouse(p: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = p
		ev.global_position = p
		ev.pressed = down
		get_viewport().push_input(ev, true)

func menu_is_map(menu: Control) -> bool:
	return menu.visible and menu.tab == "map" and get_tree().paused

func resume(menu: Control) -> void:
	if not menu.visible:
		return
	for node in menu.nav.get_children():
		if node is Button:
			var center: Vector2 = node.get_global_transform_with_canvas() * (node.size * 0.5)
			mouse(center)
			await frames(2)
			return

func run(main: Node) -> void:
	var lang := "fa" if Game.has_arg("--fa") else "en"
	get_tree().root.size = Vector2i(1280, 576) if lang == "fa" else Vector2i(854, 400)
	await frames(3)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang(lang)
	for key in ["music", "sound", "shake"]:
		Game.set_setting(key, false)
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 2 if lang == "en" else 1)
	main.start_world()
	await frames(12)
	for mirror in [false, true]:
		Game.set_setting("left_hand", mirror)
		await frames(4)
		await exercise(main, mirror, lang)
	print("MINIMAP_PRIORITY ", passed, " PASS ", failed, " FAIL")
	get_tree().quit(0 if failed == 0 and passed == 25 else 1)

func exercise(main: Node, mirror: bool, lang: String) -> void:
	var p: Node = main.player
	var map: Control = main.hud.minimap
	var menu: Control = main.hud.pause
	var pad: Control = main.hud.pad
	var mark: Vector2 = map.get_global_transform_with_canvas() * (map.size * 0.5)
	var xf: Transform2D = pad.get_global_transform_with_canvas()
	var stick: Vector2 = xf * Vector2(pad.size.x * (.82 if mirror else .24), pad.size.y * .57)
	var stick_move: Vector2 = stick + Vector2(18, 0)
	var suffix := "%s_%s" % [lang, "left" if mirror else "right"]
	var limit: Vector2 = xf.affine_inverse() * mark
	check("visible_minimap_fixture_" + suffix, map.is_visible_in_tree() and limit.y > 70.0
		and limit.x > pad.size.x * 0.5 and bool(Game.settings["left_hand"]) == mirror, [mark, limit, pad.size])
	var start: Vector2 = p.global_position
	touch(2, mark, true)
	check("minimap_touch_opens_real_map_without_claiming_move_" + suffix, menu_is_map(menu)
		and pad.joy_id == -1 and pad.held.is_empty() and p.joy == Vector2.ZERO)
	touch(2, mark, false)
	await frames(2)
	check("minimap_tap_remains_paused_until_resume_" + suffix, menu_is_map(menu) and p.global_position.is_equal_approx(start))
	if mirror and OS.has_environment("MINIMAP_SHOTS") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.save_png(OS.get_environment("MINIMAP_SHOTS").path_join(suffix + ".png")) != OK:
			failed += 1
	await resume(menu)
	check("real_resume_restores_world_" + suffix, not menu.visible and not get_tree().paused
		and p.global_position.is_equal_approx(start) and main.world.key == "village")

	# Existing mouse path, including Large mirrored UI, remains usable.
	mouse(mark)
	await frames(2)
	check("primary_mouse_still_opens_minimap_" + suffix, menu_is_map(menu))
	await resume(menu)

	# A movement finger owns drags and releases even when crossing the minimap.
	touch(4, stick, true)
	drag(4, stick, stick_move)
	check("ordinary_stick_outside_minimap_" + suffix, pad.joy_id == 4 and p.joy.x > 0.2
		and not menu.visible)
	drag(4, stick_move, mark)
	check("existing_stick_drag_across_minimap_does_not_open_it_" + suffix, pad.joy_id == 4 and p.joy.length() > 0.2 and not menu.visible)
	touch(4, mark, false)
	check("existing_stick_can_release_over_minimap_" + suffix, pad.joy_id == -1 and p.joy == Vector2.ZERO and not menu.visible)
	# A new deliberate minimap touch can pause while the other finger is held,
	# and the pre-existing pause cleanup clears both old motion and held actions.
	touch(4, stick, true)
	drag(4, stick, stick_move)
	await frames(3)
	var before_pause: Vector2 = p.global_position
	check("held_stick_moves_real_hero_before_pause_" + suffix, pad.joy_id == 4
		and p.global_position.x > start.x + .1, [p.global_position, start])
	touch(5, mark, true)
	check("second_finger_opens_map_and_releases_stick_" + suffix, menu_is_map(menu)
		and pad.joy_id == -1 and p.joy == Vector2.ZERO and pad.held.is_empty())
	touch(4, stick_move, false, true)
	touch(5, mark, false)
	await frames(2)
	await resume(menu)
	check("no_stale_movement_after_two_finger_resume_" + suffix, p.global_position.is_equal_approx(before_pause) and not get_tree().paused and pad.joy_id == -1)
	touch(6, stick, true)
	drag(6, stick, stick_move)
	check("fresh_stick_still_owns_after_resume_" + suffix, pad.joy_id == 6 and p.joy.x > 0.2 and not menu.visible)
	touch(6, stick_move, false, true)
	# A hidden widget must not turn its former location into a dead zone.
	if mirror:
		map.hide()
		touch(8, mark, true)
		check("hidden_minimap_does_not_intercept_movement_" + suffix, pad.joy_id == 8 and not menu.visible)
		touch(8, mark, false, true)
		map.show()
