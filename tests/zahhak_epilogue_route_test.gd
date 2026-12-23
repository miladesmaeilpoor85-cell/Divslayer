extends "res://tests/wyrm_epilogue_route_test.gd"
## Walk the actual return route, then use Talk to finish Chapter III.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("ZAHHAK_RETURN_LANG") if OS.has_environment("ZAHHAK_RETURN_LANG") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", Game.lang == "en")
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = 19
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("jewels")
	for j in Game.Ch3.JEWELS:
		Game.Ch3.take_jewel(j)
	Game.Ch3.kaveh_lines()
	Game.Ch3.kaveh_done()
	Game.boss_defeated("zahhak")
	main.start_world()
	await frames(9)
	main.goto_map("zahhakcave", Vector2(620, 809) if Game.lang == "fa" else Vector2(742, 700))
	await clear_roamers()
	await verify_zahhak_return()

func verify_zahhak_return() -> void:
	var p: Node = main.player
	check("zahhak_epilogue_bound_points_to_zal", Game.Ch3.step() == "bound" and Game.is_defeated("zahhak")
		and Game.quest_target().get("map") == "village" and not Game.Ch4.open())
	for leg in [["zahhakcave", "damavand"], ["damavand", "peaks"], ["peaks", "forest"], ["forest", "village"]]:
		var start: Vector2 = p.global_position
		check("zahhak_epilogue_compass_target_" + leg[0], Game.compass_point(leg[0]).get("to") == leg[1])
		var damage: float = p.damage_taken
		var trip := await follow_return(leg[0])
		var before_transition: float = p.damage_taken
		for i in 55:
			if main.world.key != leg[0]:
				if leg[0] == "zahhakcave":
					var incoming := 0
					for j in 35:
						if p.damage_taken > before_transition:
							incoming = j + 1
							break
						await frames(1)
					check("zahhak_epilogue_brief_grace_at_damavand_gate",
						p.damage_taken == before_transition,
						[incoming, p.damage_taken - before_transition, main.hud.fade.modulate.a])
					check("zahhak_epilogue_gate_keeps_its_live_guards", get_tree().get_nodes_in_group("enemies").any(
						func(enemy): return enemy.world == main.world and enemy.type == "serpentguard" and not enemy.dead))
				for en in get_tree().get_nodes_in_group("enemies"):
					if en.world == main.world:
						en.queue_free()
				break
			await frames(1)
		await frames(40)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		if leg[0] == "zahhakcave" and arrived:
			check("zahhak_epilogue_arrival_grace_expires", p.invuln == 0.0, p.invuln)
		check("zahhak_epilogue_native_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		check("zahhak_epilogue_safe_path_" + leg[0], trip[1] == 0 and trip[2] == 0 and p.damage_taken == damage,
			[trip, before_transition - damage, p.damage_taken - damage, p.statuses])
		if not arrived:
			done()
			return
		await clear_roamers()
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var found := false
	for i in 550:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "elder":
			found = true
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("zahhak_epilogue_compass_reaches_zal", found, p.global_position)
	if not found:
		done()
		return
	var before := int(Game.state["gold"])
	check("zahhak_epilogue_zal_dialogue_uses_touch", await tap_sorush())
	check("zahhak_epilogue_zal_dialogue_is_chapter_three", main.hud.dialogue.lines.has(Game.Ch3.line("ep3")))
	await finish_dialogue()
	await frames(35)
	var end = main.hud.ending
	check("zahhak_epilogue_opens_ending_and_next_chapter", Game.Ch3.step() == "done" and Game.Ch4.open()
		and end.visible and end.chapter == 3 and end.title_l.text == Game.Ch3.line("end_title") and get_tree().paused)
	if end.visible:
		var button: Control = end.go_btn
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_transform_with_canvas() * (button.size / 2.0)
		event.pressed = true
		get_viewport().push_input(event, true)
		await frames(2)
		event.pressed = false
		get_viewport().push_input(event, true)
	await frames(3)
	check("zahhak_epilogue_button_returns_to_game", not get_tree().paused and not end.visible)
	check("zahhak_epilogue_ch4_not_started_until_intro", Game.Ch4.step().is_empty() and not Game.Ch4.path_open() and not Game.region_open("alborz") and Game.objective() == Game.Ch4.line("o_start"), [Game.Ch4.step(), Game.objective()])
	var balance := int(Game.state["gold"])
	check("zahhak_epilogue_repeat_talk_uses_touch", await tap_sorush())
	check("zahhak_next_zal_talk_really_explains_chapter4", main.hud.dialogue.lines == [Game.Ch4.line("intro1"), Game.Ch4.line("intro2"), Game.Ch4.line("intro3")] and not Game.Ch4.path_open(), main.hud.dialogue.lines)
	await finish_dialogue()
	await frames(32)
	check("zahhak_intro_completed_opens_only_pass", Game.Ch4.step()=="pass" and Game.Ch4.path_open() and not Game.Ch4.eyrie_open())
	check("zahhak_epilogue_no_duplicate_ending_or_payout", not end.visible and Game.Ch3.step() == "done"
		and balance == int(Game.state["gold"]), [before, balance, Game.state["gold"]])
	check("zahhak_epilogue_reload_keeps_chapter_and_banner", Game.load_game() and Game.Ch3.step() == "done"
		and Game.Ch3.st()["banner"] and Game.is_defeated("zahhak") and Game.Ch4.path_open() and Game.Ch4.step()=="pass", Game.quest_target())
	done()
