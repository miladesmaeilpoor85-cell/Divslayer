extends "res://tests/crypt_inscription_handoff_test.gd"
## Disposable known state, before interacting with Hom. No production data is read.
const POSITION := Vector2(294, 886)

func run(m: Node) -> void:
	main = m
	var out := OS.get_environment("DIVSLAYER_HOM_FIXTURE_DIR")
	if out.is_empty() or not DirAccess.dir_exists_absolute(out) \
			or OS.get_environment("XDG_DATA_HOME").is_empty() or Game.has_save():
		check("hom_uses_only_empty_qa_profile", false)
		get_tree().quit(1)
		return
	await frames(2)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("fa")
	for k in ["sound", "music", "shake", "left_hand"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 2)
	for id in ["q1", "q2", "q3"]:
		Game.state[id] = "done"
	Game.state["map"] = "frostvale"
	Game.state["x"] = POSITION.x
	Game.state["y"] = POSITION.y
	Game.state["c2"] = {"step": "shards", "shards": {"judgement": true, "frost": false, "memory": true}}
	var h: Dictionary = Game.Ch2.hesk()
	h["met"] = true
	h["pages"] = 3
	h["pages_route"] = "review"
	h["pages_st"] = "ready"
	h["wolves_route"] = "trail"
	h["wolves_st"] = "active"
	var items: Array = Game.map_data("frostvale")["data"]["items"]
	var taken: Array = []
	for i in items.size():
		if str(items[i].get("type")).begins_with("page"):
			taken.append("frostvale:%d" % i)
	Game.state["picked"] = taken
	Game.save_game()
	check("qa_ready_to_review_all_three_pages", Game.Ch2.expedition_review_pending() and taken.size() == 3)
	for pair in [[Game.SAVE_PATH, "save.json"], [Game.SETTINGS_PATH, "settings.json"]]:
		var data := FileAccess.get_file_as_bytes(pair[0])
		var file := FileAccess.open(out.path_join(pair[1]), FileAccess.WRITE)
		if data.is_empty() or file == null:
			check("hom_fixture_writes_" + pair[1], false)
			get_tree().quit(1)
			return
		file.store_buffer(data)
		file.close()
		check("hom_fixture_writes_" + pair[1], true)
	main.show_menu()
	await frames(16)
	var next: Button = main.menu.find_child("Continue", true, false)
	check("hom_title_has_real_continue", next != null and next.is_visible_in_tree())
	if next == null:
		get_tree().quit(1)
		return
	await _capture(out, "title.png")
	var menu_pos := next.get_global_transform_with_canvas() * (next.size * 0.5)
	print("HOM_CONTINUE_FRACTION ", menu_pos / get_viewport().get_visible_rect().size)
	next.pressed.emit()
	await frames(22)
	var near: Node = main.player.near_npc
	check("hom_loaded_near_the_actual_npc", main.world.key == "frostvale"
		and is_instance_valid(near) and near.get_meta("id") == "hesk")
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("talk", {})
	if action.is_empty():
		check("hom_has_real_talk_target", false)
		get_tree().quit(1)
		return
	var target: Vector2 = pad.get_global_transform_with_canvas() * action["pos"]
	print("HOM_TALK_FRACTION ", target / get_viewport().get_visible_rect().size)
	await _tap_talk()
	await frames(12)
	await get_tree().process_frame
	var dlg: Control = main.hud.dialogue
	if not dlg.choosing():
		check("hom_touch_opens_real_review", false)
		get_tree().quit(1)
		return
	var scroll: ScrollContainer = dlg._choice_scroll
	var options: VBoxContainer = dlg._choice_box
	var before: Rect2 = options.get_child(0).get_global_rect()
	check("hom_touch_opens_real_review", options.get_child_count() == 5 and scroll.get_v_scroll_bar().visible)
	check("no_journal_mark_reveals_any_answer", not dlg.page_badge.visible)
	await _capture(out, "before.png")
	# Match the Android runner's gesture in viewport coordinates, starting on a row.
	var view := get_viewport().get_visible_rect().size
	var start := view * Vector2(0.5, 0.463)
	var finish := view * Vector2(0.5, 0.237)
	check("hom_swipe_begins_over_a_choice", Rect2(Vector2.ZERO, scroll.size).has_point(scroll.get_global_transform_with_canvas().affine_inverse() * start))
	await _swipe(view * Vector2(0.5, 0.79), start)
	check("hom_swipe_starting_outside_choices_leaves_scroll_alone", scroll.scroll_vertical == 0 and dlg.choosing())
	await _swipe(start, finish)
	check("hom_swipe_keeps_the_same_question_open", dlg.choosing() and scroll.scroll_vertical > 0)
	await frames(8)
	var last: Button = options.get_child(4)
	check("hom_fixture_can_reach_last_option", scroll.scroll_vertical > 0
		and scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()))
	check("hom_first_row_really_moves", options.get_child(0).get_global_rect().position.y < before.position.y - 20)
	await _capture(out, "after.png")
	dlg._block_until = 0
	var last_center: Vector2 = last.get_global_transform_with_canvas() * (last.size * 0.5)
	await _choice_tap(last_center, true)
	check("hom_cancelled_touch_does_not_pick_an_answer", dlg.choosing())
	await _choice_tap(last_center, false)
	await frames(5)
	check("hom_later_keeps_evidence_and_opens_shop", main.hud.shop.visible and Game.Ch2.expedition_review_pending())
	await _capture(out, "later.png")
	if fails.is_empty():
		print("DIVSLAYER_HOM_CHECKPOINT_LOCAL_PASS")
	get_tree().quit(0 if fails.is_empty() else 1)

func _choice_tap(at: Vector2, canceled: bool) -> void:
	for pressed in [true, false]:
		# Android dispatches the synthetic mouse event before the native touch.
		var mouse := InputEventMouseButton.new()
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = at
		mouse.pressed = pressed
		mouse.canceled = not pressed and canceled
		get_viewport().push_input(mouse, true)
		if not main.hud.dialogue.choosing():
			return
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		event.canceled = not pressed and canceled
		get_viewport().push_input(event, true)
		await frames(1)

func _swipe(start: Vector2, finish: Vector2) -> void:
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = start
	down.pressed = true
	get_viewport().push_input(down, true)
	await frames(1)
	var previous := start
	for i in range(1, 21):
		var drag := InputEventScreenDrag.new()
		drag.index = down.index
		drag.position = start.lerp(finish, i / 20.0)
		drag.relative = drag.position - previous
		drag.screen_relative = drag.relative
		previous = drag.position
		get_viewport().push_input(drag, true)
		await frames(1)
	var up := InputEventScreenTouch.new()
	up.index = down.index
	up.position = finish
	get_viewport().push_input(up, true)

func _capture(out: String, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name))
