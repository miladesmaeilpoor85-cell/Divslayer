extends "res://tests/crypt_inscription_handoff_test.gd"
## Generate a disposable, unstarted inscription fixture and calibrate the visual check.

func run(m: Node) -> void:
	main = m
	var out := OS.get_environment("DIVSLAYER_CRYPT_FIXTURE_DIR")
	if out.is_empty() or not DirAccess.dir_exists_absolute(out) \
			or OS.get_environment("XDG_DATA_HOME").is_empty() or Game.has_save():
		get_tree().quit(2)
		return
	await frames(2)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("fa")
	for k in ["sound", "music", "shake", "left_hand"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 1)
	Game.elder_lines()
	Game.quest_point_interact("forest", "forest_banner")
	Game.quest_point_interact("forest", "forest_wagon")
	Game.state["map"] = "dungeon"
	Game.state["x"] = 760.0
	Game.state["y"] = 572.0
	Game.on_map_entered("dungeon")
	Game.save_game()
	for pair in [[Game.SAVE_PATH, "save.json"], [Game.SETTINGS_PATH, "settings.json"]]:
		var data := FileAccess.get_file_as_bytes(pair[0])
		var target := FileAccess.open(out.path_join(pair[1]), FileAccess.WRITE)
		if data.is_empty() or target == null:
			get_tree().quit(2)
			return
		target.store_buffer(data)
		target.close()
	main.show_menu()
	await frames(16)
	var next: Button = main.menu.find_child("Continue", true, false)
	check("real_continue_on_fixture", next != null and next.is_visible_in_tree())
	if next == null:
		get_tree().quit(1)
		return
	print("CRYPT_CONTINUE_FRACTION ", (next.get_global_transform_with_canvas() * (next.size * 0.5)) / get_viewport().get_visible_rect().size)
	next.pressed.emit()
	await frames(20)
	var point := quest_point("crypt_inscription")
	check("known_inscription_is_in_interaction_range", point != null and main.player.near_npc == point)
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("talk", {})
	if action.is_empty():
		get_tree().quit(1)
		return
	print("CRYPT_TALK_FRACTION ", (pad.get_global_transform_with_canvas() * action["pos"]) / get_viewport().get_visible_rect().size)
	await _capture(out, "before")
	var tapped := await _tap_talk()
	var d: Control = main.hud.dialogue
	check("real_touch_opens_two_pages", tapped and d.visible and d.idx == 0 and d.lines.size() == 2)
	d.skip_typing()
	await _capture(out, "first")
	d._block_until = 0
	d.advance()
	d.skip_typing()
	await _capture(out, "counter")
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	main._quit_to_title()
	await frames(6)
	main._on_start("", true)
	await frames(9)
	d = main.hud.dialogue
	check("real_continue_recovers_counter_and_not_a_fight", d.visible and d.lines.size() == 1
		and "ستون‌ها سپرِ اویند" in d.lines[0] and Game.fight.is_empty() and not main.hud.intro.on)
	if d.visible:
		d.skip_typing()
	await _capture(out, "resumed")
	if fails.is_empty():
		print("DIVSLAYER_CRYPT_FIXTURE_LOCAL_PASS")
	get_tree().quit(0 if fails.is_empty() else 1)

func _capture(out: String, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var v := get_viewport()
	var image := v.get_texture().get_image()
	image.save_png(out.path_join(name + ".png"))
	var rect: Rect2 = main.hud.dialogue.text_l.get_global_rect()
	print("CRYPT_TEXT_RECT ", name, " ", rect, " IMAGE ", image.get_size())
