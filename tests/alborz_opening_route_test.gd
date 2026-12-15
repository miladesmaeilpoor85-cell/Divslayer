extends "res://tests/wyrm_epilogue_route_test.gd"
## Chapter IV's actual Elder interaction and all exits to the Alborz arrival.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("ALBORZ_OPENING_LANG") if OS.has_environment("ALBORZ_OPENING_LANG") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", Game.lang == "en")
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = 20
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true,
		"ancientwyrm": true, "kondrow": true, "zahhak": true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	main.start_world()
	await frames(9)
	main.goto_map("peaks", Vector2(970, 95))
	await clear_roamers()
	var p: Node = main.player
	var notices: Array[String] = []
	main.world.message.connect(func(message: String): notices.append(message))
	var lock_start: Vector2 = p.global_position
	for i in 145:
		if not notices.is_empty() or main.world.key != "peaks":
			break
		p.joy = (Vector2(990, 34) - p.global_position).normalized()
		await frames(1)
	p.joy = Vector2.ZERO
	check("alborz_native_door_is_locked_before_zal", main.world.key == "peaks" and not main.switching
		and notices.has(Game.Ch4.line("g_speak")) and not Game.Ch4.path_open(), [lock_start, p.global_position, notices])
	main.goto_map("village", Vector2(492, 349) if Game.lang == "fa" else Vector2(483, 319))
	await clear_roamers()
	check("alborz_chapter_starts_at_zal", Game.Ch4.open() and Game.Ch4.step().is_empty()
		and Game.objective() == Game.Ch4.line("o_start") and Game.quest_target().get("map") == "village")
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	for i in 200:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "elder":
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	var talked := await tap_sorush()
	check("alborz_uses_native_touch_to_talk_to_zal", talked)
	if not talked:
		done()
		return
	check("alborz_warning_mentions_stone_shelters_and_gate_stays_closed_mid_dialogue",
		main.hud.dialogue.lines.has(Game.Ch4.line("intro3")) and not Game.Ch4.path_open())
	var directions := "شمال‌شرقی" if Game.lang == "fa" else "north-eastern"
	var landmark := "قله‌های خاکستر" if Game.lang == "fa" else "Ashen Peaks"
	check("alborz_live_talk_names_the_north_east_peaks_route", main.hud.dialogue.lines.any(
		func(line): return line.contains(directions) and line.contains(landmark)))
	await finish_dialogue()
	check("alborz_zal_unlocks_pass_but_not_eyrie", Game.Ch4.step() == "pass" and Game.Ch4.path_open()
		and Game.region_open("alborz") and Game.Ch4.exit_block("alborz_eyrie") != ""
		and Game.objective() == Game.Ch4.line("o_pass"))
	check("alborz_opened_pass_persists", Game.load_game() and Game.Ch4.step() == "pass" and Game.Ch4.path_open())
	for leg in [["village", "forest"], ["forest", "peaks"], ["peaks", "alborz"]]:
		var start: Vector2 = p.global_position
		var point := Game.compass_point(leg[0])
		# When the target lies directly on this map, the point stores no destination map.
		var tagged: bool = point.get("to") == leg[1] or (leg[0] == "peaks" and point.get("pos") == Vector2(990, 10))
		check("alborz_compass_target_" + leg[0], tagged, point)
		var damage: float = p.damage_taken
		var trip := await follow_return(leg[0])
		var before_transition: float = p.damage_taken
		await frames(50)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		check("alborz_native_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		check("alborz_route_without_lava_ice_or_damage_" + leg[0],
			trip[1] == 0 and trip[2] == 0 and before_transition == damage, [trip, before_transition - damage])
		if not arrived:
			done()
			return
		if leg[1] != "alborz":
			await clear_roamers()
	check("alborz_arrival_tracks_rescue_and_keeps_real_guards",
		Game.Ch4.step() == "rescue" and Game.quest_target().get("map") == "alborz"
		and Game.objective() == Game.Ch4.line("o_scout") and not Game.Ch4.guards_cleared(main.world)
		and not Game.Ch4.st()["scout_rescued"], [p.global_position, Game.quest_target()])
	check("alborz_arrival_and_rescue_target_persist", Game.load_game() and Game.state["map"] == "alborz"
		and Game.Ch4.step() == "rescue" and not Game.Ch4.st()["scout_rescued"])
	done()
