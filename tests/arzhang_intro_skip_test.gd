extends Node
## First encounter name card must not skip on scrolling or other mouse buttons.
## Stage the story quest before its inscription, then use the real proximity engagement.
var failures := 0
var finished := 0
var unhandled_mouse_presses := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func check(name: String, ok: bool, detail = null) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + name + " " + str(detail))

func mouse(button: MouseButton, point: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.position = point
		ev.global_position = point
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames(1)

func tap(point: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 3
		ev.position = point
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames(1)

func keyboard(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await frames(1)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		unhandled_mouse_presses += 1

func counted() -> void:
	finished += 1

func run(main: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var locale := "fa" if Game.has_arg("--fa") else "en"
	get_tree().root.size = Vector2i(1280, 576) if locale == "fa" else Vector2i(854, 400)
	await frames(5)
	Game.new_game("warrior")
	Game.set_lang(locale)
	Game.rehearsal = false
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "crypt_inscription")
	Game.Tut.skip()
	main.start_world()
	await frames(6)
	# Exercise the stock quest point transition, not direct creation of a boss or intro.
	var inscription := Game.quest_point_interact("dungeon", "crypt_inscription")
	check("actual_crypt_inscription_opens_path_" + locale, not inscription.is_empty())
	var intro: Control = main.hud.intro
	intro.done.connect(counted)
	for mode in ["up", "down", "right", "middle", "touch", "key", "auto"]:
		Game.v18()["seen"].erase("boss")
		main.goto_map("dungeon", Vector2(693, 685))
		main.player.invuln = 999.0
		await frames(14)
		var boss: Node = main.world.ysort.get_node_or_null("Enemy_boss")
		var tag := locale + "_" + str(mode)
		var nameplate: Label = intro.name_l
		var point := get_tree().root.get_final_transform() * (
			nameplate.get_global_transform_with_canvas() * (nameplate.size * 0.5)
		)
		var count_before := finished
		check("real_story_enters_cinematic_" + tag, is_instance_valid(boss) and boss.engaged
			and Game.fight.get("type", "") == "boss" and intro.on and intro.visible and get_tree().paused
			and intro.name_l.text == Game.boss_name("boss") and not Game.v18()["seen"].has("boss"))
		var open_save = Game.read_safe(Game.SAVE_PATH)
		check("opening_leaves_disk_unseen_" + tag, open_save is Dictionary
			and not open_save.get("state", {}).get("v18", {}).get("seen", {}).has("boss"))
		var previous_backup:= FileAccess.get_file_as_string(Game.SAVE_PATH + ".bak")
		if mode in ["up", "down", "right", "middle"]:
			var kinds := {"up": MOUSE_BUTTON_WHEEL_UP, "down": MOUSE_BUTTON_WHEEL_DOWN,
				"right": MOUSE_BUTTON_RIGHT, "middle": MOUSE_BUTTON_MIDDLE}
			var prior_presses := unhandled_mouse_presses
			var before_pos: Vector2 = main.player.global_position
			var before_hp := Game.hp
			await mouse(kinds[mode], point)
			check("incidental_mouse_keeps_intro_and_pause_" + tag, intro.on and intro.visible
				and get_tree().paused and finished == count_before)
			check("incidental_title_press_stays_in_modal_" + tag,
				unhandled_mouse_presses == prior_presses and not main.hud.pause.visible
				and main.player.global_position == before_pos and Game.hp == before_hp)
			await mouse(MOUSE_BUTTON_LEFT, point)
		elif mode == "touch":
			await tap(point)
		elif mode == "key":
			await keyboard(KEY_E)
		else:
			await frames(100)
			check("auto_card_stays_until_normal_timeout_" + tag, intro.on and get_tree().paused
				and finished == count_before)
			await frames(80)
		check("intentional_skip_or_timeout_unpauses_once_" + tag, not intro.on
			and not get_tree().paused and finished == count_before + 1)
		var ack_save = Game.read_safe(Game.SAVE_PATH)
		check("finished_intro_saved_seen_" + tag, Game.v18()["seen"].has("boss") and ack_save is Dictionary
			and ack_save.get("state", {}).get("v18", {}).get("seen", {}).has("boss"))
		check("finished_intro_preserves_pre_ack_backup_" + tag,
			FileAccess.get_file_as_string(Game.SAVE_PATH + ".bak") == previous_backup)
		# Let any earlier ordinary timer expire before starting the next fresh encounter.
		await frames(190)
		check("card_remains_closed_and_fight_intact_" + tag, not intro.visible and not get_tree().paused
			and finished == count_before + 1 and Game.fight.get("type", "") == "boss")


	Game.v18()["seen"].clear()
	var witness: Array[String] = []
	intro.acknowledged.connect(func(boss_type: String): witness.append(boss_type))
	intro.play("boss")
	await frames(60)
	intro.play("zahhak")
	await frames(116)
	check("replaced_intro_timer_cannot_end_active_card_" + locale, intro.on and witness.is_empty())
	await frames(63)
	check("only_active_intro_is_acknowledged_" + locale, not intro.on and witness == ["zahhak"]
		and Game.v18()["seen"].has("zahhak") and not Game.v18()["seen"].has("boss"))
	print("ARZHANG_INTRO_SKIP_FAILURES ", failures)
	get_tree().quit(0 if failures == 0 else 1)
