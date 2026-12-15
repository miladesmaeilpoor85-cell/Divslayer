extends "res://tests/crypt_inscription_handoff_test.gd"
## Exact same encounter followed by lifecycle save and a second engine process.
## Seed only prerequisites in _route; thereafter drive the actual UI and combat entry.

func disk_feet(d: Dictionary) -> Vector2:
	return Vector2(float(d.state.x), float(d.state.y))

func ui_click(b: Button) -> bool:
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
		return false
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.pressed = down
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await frames(1)
	return true

func steer(dir: Vector2, n: int, stop_at := Vector2.INF) -> void:
	var pad: Control = main.hud.pad
	var t := pad.get_global_transform_with_canvas()
	var move_from := Vector2(pad.size.x - 110.0 if bool(Game.settings.get("left_hand", false)) else 110.0, pad.size.y - 100.0)
	var origin: Vector2 = t * move_from
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.position = origin
	touch.pressed = true
	get_viewport().push_input(touch, true)
	await frames(1)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = t * (move_from + dir.normalized() * 48.0)
	drag.relative = drag.position - origin
	get_viewport().push_input(drag, true)
	for i in n:
		if stop_at != Vector2.INF and main.player.global_position.distance_to(stop_at) < 70.0:
			break
		await frames(1)
	touch = InputEventScreenTouch.new()
	touch.index = 3
	touch.position = drag.position
	get_viewport().push_input(touch, true)

func run(m: Node) -> void:
	main = m
	var locale := "fa" if Game.has_arg("--fa") else "en"
	var closer := Game.has_arg("--close")
	var outside := Game.has_arg("--outside")
	get_tree().root.size = Vector2i(1280, 576)
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 1)
	Game.set_lang(locale)
	if Game.has_arg("--reload"):
		var save: Dictionary = Game.read_game_save(Game.SAVE_PATH)
		var proof: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://fight_proof.json"))
		var feet := Vector2(proof.entry[0], proof.entry[1])
		main.show_menu()
		await frames(9)
		var clicked := await ui_click(main.menu.find_child("Continue", true, false))
		if outside:
			check("fresh_title_reopened_actual_village", clicked and main.world.key == "village" and Game.fight.is_empty())
			check("fresh_title_uses_current_safe_position", clicked and main.player.global_position.distance_to(feet) < 0.1,
				[feet, main.player.global_position])
			get_tree().quit(0 if fails.is_empty() else 1)
			return
		var b: Node = main.world.ysort.get_node_or_null("Enemy_boss") if is_instance_valid(main.world) else null
		check("fresh_title_reopened_actual_crypt", clicked and is_instance_valid(b)
			and b.hp == b.max_hp and float(save.hp) == Game.hp and live_arzhang_count() == 1
			and Game.quest_step("q1") == "boss_ready" and not main.hud.dialogue.visible)
		check("fresh_title_places_player_at_fight_entry", clicked and main.player.global_position.distance_to(feet) < 10.0,
			[feet, main.player.global_position, disk_feet(save)])
		get_tree().quit(0 if fails.is_empty() else 1)
		return

	check("isolated_empty_profile", not Game.has_save())
	Game.new_game("warrior" if locale == "fa" else "rogue")
	main.start_world()
	await frames(9)
	if outside:
		Game.Tut.skip()
		var start: Vector2 = main.player.global_position
		await steer(Vector2.RIGHT, 34)
		var present: Vector2 = main.player.global_position
		check("calm_route_real_touch_changes_position", present.distance_to(start) > 40.0
			and main.world.key == "village" and Game.fight.is_empty(), [start, present])
		var safe_proof := FileAccess.open("user://fight_proof.json", FileAccess.WRITE)
		safe_proof.store_string(JSON.stringify({"entry":[present.x,present.y]}))
		safe_proof.close()
		main.notification(NOTIFICATION_WM_CLOSE_REQUEST if closer else NOTIFICATION_APPLICATION_PAUSED)
		var safe_save: Dictionary = Game.read_game_save(Game.SAVE_PATH)
		check("outside_encounter_lifecycle_saves_current_position", disk_feet(safe_save).distance_to(present) < 0.01,
			[present, disk_feet(safe_save)])
		get_tree().quit(0 if fails.is_empty() else 1)
		return
	await _route([locale, locale == "en", "warrior" if locale == "fa" else "rogue"])
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(b) or Game.fight.is_empty():
		get_tree().quit(2)
		return
	var feet: Vector2 = Game.fight["feet"]
	var aim: Vector2 = b.global_position
	await steer(main.player.global_position.direction_to(aim), 55, aim)
	var mid: Vector2 = main.player.global_position
	check("real_pad_moved_inside_arena_after_engage", mid.distance_to(feet) > 40.0
		and mid.distance_to(aim) < feet.distance_to(aim) - 25.0 and b.engaged and not main.player.dead,
		[feet, mid, aim])
	var proof := FileAccess.open("user://fight_proof.json", FileAccess.WRITE)
	proof.store_string(JSON.stringify({"entry":[feet.x,feet.y],"inside":[mid.x,mid.y]}))
	proof.close()
	if Game.has_arg("--pause-menu"):
		main.hud.open_pause()
		await frames(3)
		var quit: Button = null
		for child in main.hud.pause.nav.get_children():
			if child is Button and child.text == Game.t("Save & quit", "ذخیره و خروج"):
				quit = child
		var clicked := await ui_click(quit)
		check("explicit_pause_save_went_to_title", clicked and is_instance_valid(main.menu) and main.world == null)
	else:
		main.notification(NOTIFICATION_WM_CLOSE_REQUEST if closer else NOTIFICATION_APPLICATION_PAUSED)
		check("live_boss_and_pose_unchanged_by_save_notification", main.player.global_position.distance_to(mid) < 0.01
			and not Game.fight.is_empty() and not b.dead and b.engaged)
	var d: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	check("disk_preserves_engagement_checkpoint", disk_feet(d).distance_to(feet) < 0.01,
		[feet, mid, disk_feet(d)])
	get_tree().quit(0 if fails.is_empty() else 1)
