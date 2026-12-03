extends Node
## Generate a synthetic save from current game state and verify that the real
## title-screen Continue route opens the actual story encounter. Never use a player save.

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func click(vp: Viewport, point: Vector2) -> void:
	for down in [true, false]:
		var evt := InputEventMouseButton.new()
		evt.button_index = MOUSE_BUTTON_LEFT
		evt.position = point
		evt.pressed = down
		vp.push_input(evt, true)
		await get_tree().process_frame

func shot(folder: String, name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(name))

func run(main: Node) -> void:
	var folder := OS.get_environment("DIVSLAYER_ANDROID_FIXTURE_DIR")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder) or OS.get_environment("XDG_DATA_HOME").is_empty():
		printerr("ANDROID_MATRIARCH_FIXTURE_REQUIRES_ISOLATED_XDG_AND_OUTPUT")
		get_tree().quit(1)
		return
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("shake", false)
	Game.set_setting("ui", 1)
	Game.set_setting("left_hand", false)
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "active")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true}
	Game.state["level"] = 9
	Game.state["weapon"] = 3
	Game.state["armor"] = 2
	Game.state["potions"] = 5
	Game.state["map"] = "shadowfen"
	Game.state["x"] = 775.0
	Game.state["y"] = 136.0
	Game.hp = Game.max_hp()
	Game.mp = Game.max_mp()
	Game.save_game()
	for pair in [[Game.SAVE_PATH, "save.json"], [Game.SETTINGS_PATH, "settings.json"]]:
		var bytes := FileAccess.get_file_as_bytes(pair[0])
		var out := FileAccess.open(folder.path_join(pair[1]), FileAccess.WRITE)
		if bytes.is_empty() or out == null:
			printerr("ANDROID_MATRIARCH_FIXTURE_WRITE_FAILED")
			get_tree().quit(1)
			return
		out.store_buffer(bytes)
		out.close()

	main.show_menu()
	await frames(20)
	var cont: Button = main.menu.find_child("Continue", true, false)
	if not is_instance_valid(cont) or not cont.is_visible_in_tree():
		printerr("ANDROID_MATRIARCH_FIXTURE_NO_CONTINUE")
		get_tree().quit(1)
		return
	var vp := get_viewport()
	var tr := cont.get_global_transform_with_canvas()
	var pos: Vector2 = tr * (cont.size * 0.5)
	var norm := pos / vp.get_visible_rect().size
	print("ANDROID_MATRIARCH_CONTINUE ", norm, " rect ", cont.get_global_rect())
	await shot(folder, "title.png")
	await click(vp, pos)

	var seen_intro := false
	var activated := false
	for i in 45:
		if main.hud != null and main.world != null and main.world.key == "shadowfen":
			var tracked: Node = main.hud.boss_ui.boss
			if is_instance_valid(tracked) and tracked.type == "matriarch" and tracked.engaged and main.hud.boss_ui.bar.visible:
				activated = true
				seen_intro = main.hud.intro.on
				break
		await frames(1)
	if not activated:
		printerr("ANDROID_MATRIARCH_FIXTURE_WRONG_ENCOUNTER")
		get_tree().quit(1)
		return
	if main.hud.intro.on:
		main.hud.intro.finish()
	await frames(54)
	var hp_fill: Rect2 = main.hud.boss_ui.hp.get_global_rect()
	print("ANDROID_MATRIARCH_BOSS_BAR ", hp_fill, " / ", vp.get_visible_rect().size, " intro ", seen_intro)
	await shot(folder, "arena.png")
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("dodge", {})
	if button.is_empty():
		printerr("ANDROID_MATRIARCH_FIXTURE_NO_DODGE_CONTROL")
		get_tree().quit(1)
		return
	var touch: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	var st_before: float = main.player.stamina
	var count: int = main.player.rolls_n
	for down in [true, false]:
		var evt := InputEventScreenTouch.new()
		evt.index = 3
		evt.position = touch
		evt.pressed = down
		get_viewport().push_input(evt, true)
		await frames(1)
	await frames(7)
	var lost: float = st_before - main.player.stamina
	if main.player.rolls_n != count + 1 or lost < 15.0:
		printerr("ANDROID_MATRIARCH_FIXTURE_DODGE_NOT_REGISTERED")
		get_tree().quit(1)
		return
	print("ANDROID_MATRIARCH_DODGE_LOCAL normalized ", touch / vp.get_visible_rect().size,
		" stamina before ", st_before, " cost_remaining ", lost)
	await shot(folder, "arena-roll.png")
	await frames(100)
	await shot(folder, "arena-recovered.png")
	print("DIVSLAYER_MATRIARCH_CHECKPOINT_CONTINUE_PASS")
	get_tree().quit()
