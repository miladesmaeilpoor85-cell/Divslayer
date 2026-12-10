extends "res://tests/wyrm_epilogue_route_test.gd"
## Scout's report to Zal via actual exits and native Talk. The optional gate
## probes are separate from the continuous return.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("ALBORZ_REPORT_LANG") if OS.has_environment("ALBORZ_REPORT_LANG") else "fa")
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
	Game.Ch4.st()["scout_rescued"] = true
	Game.Ch4.set_step("return")
	main.start_world()
	await frames(9)

	await gate_probe(false)
	await legacy_eyrie_departure()
	main.goto_map("alborz", Vector2(284, 575) if Game.lang == "fa" else Vector2(221, 603))
	await clear_roamers()
	await verify_report()

func gate_probe(should_open: bool) -> void:
	main.goto_map("alborz", Vector2(1328, 553))
	await clear_roamers()
	var p: Node = main.player
	var lock_messages: Array[String] = []
	main.world.message.connect(func(message: String): lock_messages.append(message))
	for i in 95:
		if main.switching or not lock_messages.is_empty():
			break
		p.joy = Vector2.RIGHT
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(50)
	if should_open:
		check("report_native_eyrie_entrance_opens_after_zal", main.world.key == "alborz_eyrie"
			and not p.dead and Game.region_open("alborz_eyrie"), [main.world.key, p.global_position])
	else:
		check("report_native_eyrie_entrance_is_locked_until_zal_hears_report", main.world.key == "alborz"
			and lock_messages.has(Game.Ch4.line("g_eyrie_locked")) and not Game.region_open("alborz_eyrie"),
			[main.world.key, p.global_position, lock_messages, Game.region_open("alborz_eyrie")])

func legacy_eyrie_departure() -> void:
	# A save created before the fix may already be inside. It must not be trapped.
	main.goto_map("alborz_eyrie", Vector2(102, 584))
	await clear_roamers()
	var p: Node = main.player
	p.joy = Vector2.LEFT
	for i in 95:
		if main.switching:
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(50)
	check("report_old_eyrie_save_can_leave_before_zal", main.world.key == "alborz"
		and not p.dead and Game.Ch4.step() == "return", [main.world.key, p.global_position])

func verify_report() -> void:
	var p: Node = main.player
	check("report_rescue_tracks_zal_before_payout", Game.Ch4.step() == "return" and Game.Ch4.st()["scout_rescued"]
		and Game.objective() == Game.Ch4.line("o_return") and Game.quest_target().get("map") == "village")
	for leg in [["alborz", "peaks"], ["peaks", "forest"], ["forest", "village"]]:
		var start: Vector2 = p.global_position
		check("report_compass_target_" + leg[0], Game.compass_point(leg[0]).get("to") == leg[1])
		var damage: float = p.damage_taken
		var trip := await follow_return(leg[0])
		var before_transition: float = p.damage_taken
		await frames(55)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		check("report_native_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		check("report_route_avoids_ground_hazards_" + leg[0], trip[1] == 0 and trip[2] == 0 and before_transition == damage,
			[trip, before_transition - damage])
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
	check("report_compass_reaches_zal", found, p.global_position)
	if not found:
		done()
		return
	var before := int(Game.state["gold"])
	check("report_native_talk_starts_zals_debrief", await tap_sorush()
		and main.hud.dialogue.lines.has(Game.Ch4.line("e_return2")) and Game.Ch4.step() == "return")
	var done_balances: Array[int] = []
	var watch_done := func():
		if Game.Ch4.step() == "done":
			done_balances.append(int(Game.state["gold"]) - before)
	Game.stats_changed.connect(watch_done)
	await finish_dialogue()
	Game.stats_changed.disconnect(watch_done)
	check("report_completion_and_gold_are_visible_together", not done_balances.is_empty()
		and done_balances.all(func(gold): return gold == 180), done_balances)
	check("report_zal_awards_exactly_180_gold_and_optional_eyrie", int(Game.state["gold"]) - before == 180
		and Game.Ch4.step() == "done" and Game.objective() == Game.Ch4.line("o_warden")
		and Game.quest_target().get("map") == "alborz_eyrie" and Game.region_open("alborz_eyrie"),
		[int(Game.state["gold"]) - before, Game.Ch4.step(), Game.quest_target()])
	check("report_repeat_talk_uses_touch", await tap_sorush())
	await finish_dialogue()
	check("report_repeat_awards_no_extra_gold", int(Game.state["gold"]) - before == 180 and Game.Ch4.step() == "done")
	check("report_reload_keeps_payout_and_unlock", Game.load_game() and int(Game.state["gold"]) - before == 180
		and Game.Ch4.step() == "done" and Game.Ch4.st()["scout_rescued"] and Game.region_open("alborz_eyrie"))
	await gate_probe(true)
	done()
