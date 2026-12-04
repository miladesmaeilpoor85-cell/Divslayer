extends "res://tests/wyrm_epilogue_route_test.gd"
## Post-Kondrow checkpoint through the native compass and native swings.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("TEMPLE_LOCALE") if OS.has_environment("TEMPLE_LOCALE") else "fa")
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
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true, "ancientwyrm": true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("jewels")
	Game.boss_defeated("kondrow")
	main.start_world()
	await frames(9)
	main.goto_map("damavand", Vector2(280, 362) if Game.lang == "fa" else Vector2(322, 310))
	await clear_roamers()
	await verify_temple()

func verify_temple() -> void:
	var p: Node = main.player
	var al: Node = main.world.altars
	var chest_center: Vector2 = al.chest["rect"].get_center() + Vector2(0, 8)
	check("temple_after_kondrow_has_correct_map_point", Game.Ch3.jewels_have() == 1
		and Game.Ch3.next_jewel() == "temple" and Game.compass_point("damavand").get("pos") == Vector2(1145, 830))
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var temple_notices: Array[String] = []
	main.world.notice.connect(func(message: String, _icon: String): temple_notices.append(message))
	var together := "هم‌زمان" if Game.lang == "fa" else "together"
	check("temple_objective_teaches_simultaneous_lighting", main.hud.quest_l.text.contains(together))
	var damage_before: float = p.damage_taken
	var lava := 0
	var origin: Vector2 = p.global_position
	for i in 1450:
		if p.global_position.distance_to(chest_center) < 60.0 or p.dead:
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		for h in main.world.hazards:
			if h["type"] == "lava" and h["rect"].intersects(p.body_rect()):
				lava += 1
				break
		await frames(1)
	p.joy = Vector2.ZERO
	var arrived: bool = p.global_position.distance_to(chest_center) < 60.0 and not p.dead
	check("temple_real_compass_reaches_temple", arrived, [origin, p.global_position, lava, p.damage_taken - damage_before])
	check("temple_approach_avoids_lava_and_damage", lava == 0 and p.damage_taken == damage_before)
	if not arrived:
		done()
		return
	check("temple_unsolved_chest_refuses_walkup", await walk(chest_center) and not al.is_open() and not al.solved)
	check("temple_touch_lights_only_first_altar", await light_by_touch(al.altars[0]) and al.lit_count() == 1)
	await frames(410)
	check("temple_single_flame_expires_without_unlock", al.lit_count() == 0 and not al.solved and not al.is_open())
	var before_gold := int(Game.state["gold"])
	var bag := accessory_count()
	var expected_gold := int(round(180.0 * Game.gold_mul()))
	var all_lit := true
	for a in al.altars:
		if not await light_by_touch(a):
			all_lit = false
			break
	check("temple_three_native_swing_hits_solve_timed_puzzle", all_lit and al.solved and al.lit_count() == 3, p.global_position)
	check("temple_objective_switches_to_the_chest", not al.is_open()
		and main.hud.quest_l.text.ends_with(Game.Ch3.line("o_temple_chest")))
	var obsolete := [Game.Ch3.fmt("t_altar", [1]), Game.Ch3.fmt("t_altar", [2])]
	check("temple_no_obsolete_progress_toast_after_unlock",
		not obsolete.has(main.hud.notify.showing_text())
		and main.hud.notify.queue.all(func(q): return not obsolete.has(q[0])))
	check("temple_walkup_collects_second_jewel_and_single_reward", await walk(chest_center) and al.is_open()
		and Game.Ch3.jewels_have() == 2 and Game.Ch3.next_jewel() == "qaren"
		and int(Game.state["gold"]) - before_gold == expected_gold and accessory_count() == bag + 1
		and not Game.Ch3.gate_open(), [Game.Ch3.jewels_have(), Game.state["gold"], before_gold])
	check("temple_does_not_repeat_the_solved_notice_on_payout", temple_notices.count(Game.Ch3.line("t_temple")) == 1,
		temple_notices.count(Game.Ch3.line("t_temple")))
	check("temple_saved_then_reentry_cannot_duplicate_reward", Game.load_game() and Game.Ch3.st()["altars_lit"] and Game.Ch3.st()["altars_done"]
		and Game.Ch3.jewels_have() == 2 and Game.Ch3.next_jewel() == "qaren")
	if await continue_after_temple():
		return
	main.goto_map("damavand", Vector2(1150, 857))
	await clear_roamers()
	await walk(chest_center)
	check("temple_reentry_preserves_open_chest_and_gold", main.world.altars.is_open() and Game.Ch3.jewels_have() == 2
		and int(Game.state["gold"]) - before_gold == expected_gold and accessory_count() == bag + 1)
	done()

func continue_after_temple() -> bool:
	return false

func accessory_count() -> int:
	var n: int = Game.Gear.bag().size()
	for item in Game.Gear.eq().values():
		if item is Dictionary and not item.is_empty():
			n += 1
	return n

func walk(where: Vector2) -> bool:
	var p: Node = main.player
	for i in 360:
		var to: Vector2 = where - p.global_position
		if to.length() < 7.0 or p.dead:
			break
		p.joy = to.normalized()
		await frames(1)
	p.joy = Vector2.ZERO
	return not p.dead and p.global_position.distance_to(where) < 7.0

func light_by_touch(a: Dictionary) -> bool:
	var p: Node = main.player
	var feet: Vector2 = a["pos"]
	if not await walk(feet + Vector2(0, 43)):
		return false
	p.facing = "up"
	var atk: Dictionary = main.hud.pad.buttons().get("attack", {})
	if atk.is_empty():
		return false
	touch(5, atk["pos"], true)
	await frames(29)
	touch(5, atk["pos"], false)
	await frames(33)
	return float(a["left"]) > 0.0
