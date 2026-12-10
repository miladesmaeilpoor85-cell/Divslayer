extends "res://tests/wyrm_epilogue_route_test.gd"
## Third jewel checkpoint to Kavian's real forge dialogue. Keep the actual exits.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("BANNER_LOCALE") if OS.has_environment("BANNER_LOCALE") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("left_hand", Game.lang == "en")
	Game.state["level"] = 15
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("jewels")
	Game.boss_defeated("kondrow")
	Game.Ch3.st()["altars_lit"] = true
	Game.Ch3.temple_open()
	Game.Ch3.qaren().merge({"met": true, "kills": 10, "st": "ready"}, true)
	main.start_world()
	await frames(9)
	# Isolated pre-banner probe of the same physical gate used at the end.
	main.goto_map("damavand", Vector2(760, 116))
	await clear_roamers()
	var locks: Array[String] = []
	main.world.message.connect(func(message: String): locks.append(message))
	var p: Node = main.player
	p.joy = Vector2.UP
	await frames(32)
	p.joy = Vector2.ZERO
	check("banner_native_gate_refuses_entry_before_forging", main.world.key == "damavand"
		and not main.switching and locks.has(Game.Ch3.line("g_gate")), [p.global_position, locks])
	# The continuous round trip begins beside Qaren, before the third jewel.
	main.goto_map("damavand", Vector2(385, 783) if Game.lang == "fa" else Vector2(389, 853))
	await clear_roamers()

	var to_qaren: Node2D = main.world.fx.overlay.get_node("Compass")
	for i in 200:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "qaren":
			break
		p.joy = Vector2.from_angle(to_qaren.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	var did_talk := await tap_sorush()
	check("banner_uses_real_qaren_talk_for_third_jewel", did_talk, p.global_position)
	if not did_talk:
		done()
		return
	await finish_dialogue()
	check("banner_third_jewel_targets_kavian_but_gate_stays_closed", Game.Ch3.jewels_have() == 3
		and Game.Ch3.step() == "forge" and Game.quest_target().get("map") == "village" and not Game.Ch3.gate_open())
	for leg in [["damavand", "peaks"], ["peaks", "forest"], ["forest", "village"]]:
		var start: Vector2 = p.global_position
		check("banner_compass_target_" + leg[0], Game.compass_point(leg[0]).get("to") == leg[1])
		var damage: float = p.damage_taken
		var trip := await follow_return(leg[0])
		await frames(55)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		check("banner_native_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		check("banner_safe_path_" + leg[0], trip[1] == 0 and trip[2] == 0 and p.damage_taken == damage, trip)
		if not arrived:
			done()
			return
		await clear_roamers()
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var found := false
	for i in 550:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "smith":
			found = true
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("banner_compass_reaches_kavian", found, p.global_position)
	if not found:
		done()
		return
	var before := [Game.state["gold"], Game.state["weapon"], Game.state["armor"]]
	check("banner_actual_touch_opens_kavian_forge_story", await tap_sorush())
	check("banner_gate_remains_locked_mid_dialogue", not Game.Ch3.gate_open()
		and main.hud.dialogue.lines.has(Game.Ch3.line("kf3")))
	await finish_dialogue()
	check("banner_granted_without_purchase_or_lost_gear", Game.Ch3.gate_open() and Game.Ch3.st()["banner"]
		and Game.Ch3.step() == "descend" and Game.Ch3.jewels_have() == 3
		and before == [Game.state["gold"], Game.state["weapon"], Game.state["armor"]])
	check("banner_advances_to_real_cave_objective", Game.objective() == Game.Ch3.line("o_descend")
		and Game.quest_target().get("map") == "zahhakcave")
	check("banner_survives_reload", Game.load_game() and Game.Ch3.gate_open()
		and Game.Ch3.st()["banner"] and Game.Ch3.jewels_have() == 3)
	check("banner_repeat_dialogue_opens", await tap_sorush())
	var dlg = main.hud.dialogue
	if dlg.choosing():
		var leave: Button = dlg._choice_box.get_child(dlg._choice_box.get_child_count() - 1)
		dlg._block_until = 0
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = leave.get_global_transform_with_canvas() * (leave.size / 2.0)
		click.pressed = true
		get_viewport().push_input(click, true)
		await frames(2)
		click.pressed = false
		get_viewport().push_input(click, true)
	await frames(4)
	check("banner_can_leave_repeat_shop_menu", not dlg.visible and not get_tree().paused)
	check("banner_repeat_does_not_change_resources", before == [Game.state["gold"], Game.state["weapon"], Game.state["armor"]]
		and Game.Ch3.step() == "descend" and Game.Ch3.st()["banner"])
	await frames(22)
	for leg in [["village", "forest"], ["forest", "peaks"], ["peaks", "damavand"], ["damavand", "zahhakcave"]]:
		var start: Vector2 = p.global_position
		check("banner_return_compass_target_" + leg[0], Game.compass_point(leg[0]).get("to") == leg[1])
		var damage: float = p.damage_taken
		var trip := await follow_return(leg[0])
		await frames(55)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		check("banner_return_native_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		check("banner_return_safe_path_" + leg[0], trip[1] == 0 and trip[2] == 0 and p.damage_taken == damage, trip)
		if not arrived:
			done()
			return
		if leg[1] != "zahhakcave":
			await clear_roamers()
	check("banner_real_gate_arrives_at_zahhak_entrance", p.global_position.distance_to(Vector2(600, 94)) < 20.0
		and Game.compass_point("zahhakcave").get("kind") == "boss" and Game.fight.is_empty(), p.global_position)
	done()
