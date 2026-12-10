extends "res://tests/damavand_temple_route_test.gd"
## From a post-chest checkpoint or the live temple puzzle, follow the compass to mobile Talk.

func run(m: Node) -> void:
	if OS.has_environment("QAREN_LIVE_TEMPLE"):
		await super.run(m)
		return
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("QAREN_LOCALE") if OS.has_environment("QAREN_LOCALE") else "fa")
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
	if OS.has_environment("QAREN_EARLY"):
		# Checkpoint equivalent to having defeated all ten guards before meeting Qaren.
		for i in 10:
			Game.Ch3.on_kill("serpentguard")
	main.start_world()
	await frames(9)
	main.goto_map("damavand", Vector2(1145, 828) if Game.lang == "fa" else Vector2(1138, 837))
	await clear_roamers()
	await verify_qaren()

func continue_after_temple() -> bool:
	if not OS.has_environment("QAREN_LIVE_TEMPLE"):
		return false
	await verify_qaren()
	return true

func verify_qaren() -> void:
	var p: Node = main.player
	var c = Game.Ch3
	var is_early := OS.has_environment("QAREN_EARLY")
	var point := Game.compass_point("damavand")
	check("qaren_is_tracked_after_the_chest", c.jewels_have() == 2 and point.get("pos") == Vector2(390, 830))
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var damage: float = p.damage_taken
	var lava := 0
	var found := false
	var path: Array[Vector2] = []
	for i in 1150:
		if i % 100 == 0:
			path.append(p.global_position)
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "qaren":
			found = true
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		for h in main.world.hazards:
			if h["type"] == "lava" and h["rect"].intersects(p.body_rect()):
				lava += 1
				break
		await frames(1)
	p.joy = Vector2.ZERO
	check("qaren_real_compass_reaches_talk_range", found, [p.global_position, path])
	check("qaren_compass_route_avoids_lava", lava == 0 and p.damage_taken == damage, [lava, p.damage_taken - damage])
	if not found:
		done()
		return
	var before := int(Game.state["gold"])
	var reward := int(round(200.0 * Game.gold_mul()))
	check("qaren_native_talk_opens", await tap_sorush())
	check("qaren_no_directions_for_already_collected_jewels",
		not main.hud.dialogue.lines.has(c.line("q3")) and not main.hud.dialogue.lines.has(c.line("q4")))
	check("qaren_briefing_matches_guard_progress", main.hud.dialogue.lines.has(c.line("q2")) != is_early)
	await finish_dialogue()
	if not is_early:
		check("qaren_first_talk_starts_task_without_reward", c.qaren()["st"] == "active"
			and int(Game.state["gold"]) == before and c.jewels_have() == 2)
		for i in 9:
			c.on_kill("serpentguard")
		check("qaren_other_enemies_do_not_complete_the_task", c.on_kill("wolf") == "" and c.qaren()["st"] == "active")
		c.on_kill("serpentarcher")
		check("qaren_ten_guards_mark_ready_and_track_return", c.qaren()["st"] == "ready"
			and Game.compass_point("damavand").get("pos") == Vector2(390, 830))
		check("qaren_returns_via_native_talk", await tap_sorush())
		await finish_dialogue()
	check("qaren_grants_third_jewel_at_first_eligible_talk", c.qaren()["st"] == "done"
		and c.jewels_have() == 3 and c.step() == "forge" and int(Game.state["gold"]) - before == reward
		and not c.gate_open() and Game.quest_target().get("map") == "village",
		[c.qaren(), c.jewels_have(), int(Game.state["gold"]) - before, Game.quest_target()])
	if is_early:
		var obsolete := c.fmt("t_qtask", [10, 10])
		check("qaren_precompleted_task_does_not_show_new_assignment",
			main.hud.notify.showing_text() != obsolete
			and main.hud.notify.queue.all(func(q): return q[0] != obsolete))
	check("qaren_reload_preserves_jewel_and_gold", Game.load_game() and c.jewels_have() == 3
		and c.step() == "forge" and int(Game.state["gold"]) - before == reward)
	check("qaren_repeat_talk_opens", await tap_sorush())
	await finish_dialogue()
	check("qaren_repeat_talk_cannot_pay_twice", c.qaren()["st"] == "done"
		and c.jewels_have() == 3 and int(Game.state["gold"]) - before == reward,
		[c.qaren(), c.jewels_have(), int(Game.state["gold"]) - before])
	done()
