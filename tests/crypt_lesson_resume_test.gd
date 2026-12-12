extends "res://tests/crypt_inscription_handoff_test.gd"
## Two fresh engine processes share only an isolated player profile.

func run(m: Node) -> void:
	main = m
	var locale := "fa" if Game.has_arg("--fa") else "en"
	var completed := Game.has_arg("--completed")
	var reading := Game.has_arg("--read")
	var abrupt := Game.has_arg("--abrupt")
	Game.set_lang(locale)
	Game.set_setting("left_hand", locale == "en")
	get_tree().root.size = Vector2i(1280, 576)
	if not reading:
		check("isolated_empty_profile", not Game.has_save())
		if Game.has_save():
			get_tree().quit(2)
			return
		Game.new_game("warrior" if locale == "fa" else "rogue")
		Game.Tut.skip()
		Game.elder_lines()
		Game.quest_point_interact("forest", "forest_banner")
		Game.quest_point_interact("forest", "forest_wagon")
		main.start_world()
		main.goto_map("dungeon", Vector2(760, 615))
		await frames(9)
		var point := quest_point("crypt_inscription")
		main.player.joy = Vector2.UP
		for i in 45:
			if main.player.near_npc == point:
				break
			await frames(1)
		main.player.joy = Vector2.ZERO
		check("actual_crypt_point_nearby", is_instance_valid(point) and main.player.near_npc == point)
		var tapped := await _tap_talk()
		var ui: Control = main.hud.dialogue
		check("touch_opened_two_page_lesson", tapped and ui.visible and ui.idx == 0 and ui.lines.size() == 2)
		if completed:
			await finish_dialogue()
			check("completed_lesson_closed", not ui.visible)
		elif not abrupt:
			ui.skip_typing()
			ui._block_until = 0
			ui.advance()
			check("interrupted_on_unread_counter_page", ui.visible and ui.idx == 1 and not ui.typing_done(), ui.idx)
		if not abrupt:
			main.notification(NOTIFICATION_APPLICATION_PAUSED)
		check("saved_dungeon_boss_ready_before_exit", Game.has_save() and Game.quest_step("q1") == "boss_ready"
			and not main.hud.intro.on and Game.fight.is_empty() and live_arzhang_count() == 1)
	else:
		check("disk_save_exists", Game.has_save())
		main._on_start("", true)
		await frames(9)
		var ui: Control = main.hud.dialogue
		var lesson := Game.t("The pillars shield him. Break the first for 4 mana, or lure his charge into it for an extra second of stagger.",
			"ستون‌ها سپرِ اویند. اولی را بشکن تا ۴ مانا بگیری، یا یورشش را به آن بکشان تا یک ثانیه بیشتر گیج بماند.")
		check("continue_stays_in_crypt_with_one_idle_boss", main.world.key == "dungeon"
			and Game.quest_step("q1") == "boss_ready" and not main.hud.intro.on and Game.fight.is_empty()
			and live_arzhang_count() == 1 and absf(main.player.global_position.x - 760.0) < 3.0
			and main.player.global_position.y < 592.0, main.player.global_position)
		if completed:
			check("finished_lesson_is_not_replayed", not ui.visible and not get_tree().paused)
		else:
			var expected_pages := 2 if abrupt else 1
			check("unfinished_lesson_visible_after_continue", ui.visible and get_tree().paused
				and ui.lines.size() == expected_pages and ui.lines.back() == lesson, [ui.visible, ui.lines])
			if ui.visible:
				await finish_dialogue()
			check("finishing_resumed_lesson_returns_control", not ui.visible and not get_tree().paused
				and not main.hud.intro.on and live_arzhang_count() == 1)
			main._quit_to_title()
			await frames(6)
			main._on_start("", true)
			await frames(9)
			check("resumed_lesson_stays_finished_on_second_continue", not main.hud.dialogue.visible
				and not get_tree().paused and live_arzhang_count() == 1)
	get_tree().quit(0 if fails.is_empty() else 1)
