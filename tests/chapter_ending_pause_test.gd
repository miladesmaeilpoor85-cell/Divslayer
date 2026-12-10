extends "res://tests/questpointtest.gd"
## Play Zal's authored final conversation and interrupt the ending-card delay
## with the real Pause button. Pause owns the screen until Resume.

func _touch_point(point: Vector2) -> void:
	var position := get_tree().root.get_final_transform() * point
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = position
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame

func _tap(button: Button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	await _touch_point(button.get_global_transform_with_canvas() * (button.size / 2.0))
	return true

func _move_key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_D
	ev.keycode = KEY_D
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	var loc := "fa" if Game.has_arg("--fa") else "en"
	var chapter := 3 if Game.has_arg("--three") else 2
	var pause_case := Game.has_arg("--pause")
	var quit_case := Game.has_arg("--quit")
	var tag := "%s_ch%d_%s" % [loc, chapter, "quit" if quit_case else ("pause" if pause_case else "normal")]
	get_tree().root.size = Vector2i(1280, 576)
	Game.set_lang(loc)
	Game.set_setting("left_hand", loc == "en")
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 1)
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.new_game("warrior")
	Game.Tut.skip()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.Ch2.set_step("slain" if chapter == 2 else "done")
	if chapter == 3:
		Game.Ch3.set_step("bound")
	main.start_world()
	await frames(9)
	var elder := npc("elder") as Node2D
	main.player.global_position = elder.global_position + Vector2(0, 32)
	await frames(6)
	await _real_talk(tag, chapter)
	if fails.size() > 0:
		get_tree().quit(1)
		return
	if quit_case:
		await _quit_case(tag, chapter)
	else:
		await _ending_case(tag, chapter, pause_case)
	get_tree().quit(0 if fails.is_empty() else 1)

func _real_talk(tag: String, chapter: int) -> void:
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("talk", {})
	check("real_zal_contextual_talk_" + tag, not action.is_empty() and main.player.near_npc == npc("elder"))
	if action.is_empty():
		return
	await _touch_point(pad.get_global_transform_with_canvas() * action["pos"])
	var dialogue: Control = main.hud.dialogue
	var text := Game.Ch3.line("ep3") if chapter == 3 else Game.Ch2.line("ep3")
	check("zal_tells_actual_epilogue_" + tag, dialogue.visible and dialogue.lines.has(text), dialogue.lines)
	if not dialogue.visible:
		return
	for _i in 12:
		if not dialogue.visible:
			break
		dialogue.skip_typing()
		var delay := int(dialogue._block_until) - Time.get_ticks_msec()
		if delay >= 0:
			OS.delay_msec(delay + 1)
		await _touch_point(dialogue.panel.get_global_rect().get_center())
	var done := Game.Ch3.step() == "done" if chapter == 3 else Game.Ch2.step() == "done"
	check("last_real_tap_commits_chapter_before_card_" + tag, done and not dialogue.visible
		and not main.hud.ending.visible and not get_tree().paused)

func _ending_case(tag: String, chapter: int, pause_case: bool) -> void:
	var hud: Node = main.hud
	var ending: Control = hud.ending
	var pause_menu: Control = hud.pause
	if pause_case:
		var paused := await _tap(hud.menu_btn)
		check("menu_button_reaches_pause_in_delay_" + tag, paused and pause_menu.visible
			and get_tree().paused and not ending.visible)
		await frames(68)
		check("pause_does_not_stack_ending_card_" + tag, pause_menu.visible
			and get_tree().paused and not ending.visible)
		var resume := pause_menu.nav.get_child(0) as Button
		var resumed := await _tap(resume)
		check("real_resume_closes_pause_" + tag, resumed and not pause_menu.visible)
	for _i in 80:
		if ending.visible:
			break
		await frames(1)
	var expected := Game.Ch3.line("end_title") if chapter == 3 else Game.Ch2.line("end_title")
	check("ending_still_appears_and_pauses_" + tag, ending.visible and ending.chapter == chapter
		and ending.title_l.text == expected and not pause_menu.visible and get_tree().paused)
	var p: Node2D = main.player
	var start := p.global_position
	_move_key(true)
	await frames(20)
	_move_key(false)
	var during := p.global_position.distance_to(start)
	check("hero_cannot_move_behind_ending_" + tag, during <= 0.1, during)
	var dismissed := await _tap(ending.go_btn)
	check("real_ending_continue_resumes_play_" + tag, dismissed and not ending.visible
		and not pause_menu.visible and not get_tree().paused)
	var pos := p.global_position
	_move_key(true)
	await frames(15)
	_move_key(false)
	check("fresh_input_moves_after_card_" + tag, p.global_position.distance_to(pos) > 20.0)


func _quit_case(tag: String, chapter: int) -> void:
	var hud: Node = main.hud
	var menu := await _tap(hud.menu_btn)
	check("real_pause_before_title_" + tag, menu and hud.pause.visible and not hud.ending.visible)
	if not hud.pause.visible:
		return
	var quit: Button
	for option in hud.pause.nav.get_children():
		if option is Button and option.text == Game.t("Save & quit", "ذخیره و خروج"):
			quit = option
			break
	var quit_tapped := await _tap(quit)
	await frames(2)
	check("real_save_quit_reaches_title_" + tag, quit_tapped and main.menu != null and main.hud == null)
	if main.menu == null:
		return
	var continued := await _tap(main.menu.find_child("Continue", true, false))
	check("real_title_continue_loads_ended_chapter_" + tag, continued and main.hud != null and main.menu == null
		and ((chapter == 3 and Game.Ch3.step() == "done") or (chapter == 2 and Game.Ch2.step() == "done")))
	if main.hud == null:
		return
	await frames(72)
	check("previous_session_card_does_not_open_in_continue_" + tag, not main.hud.ending.visible and not get_tree().paused)
