extends "res://tests/wyrm_door_route_test.gd"
## Walk through the actual pass, fight its authored guard squad and talk to the scout.

func run(m: Node) -> void:
	main = m
	seed(OS.get_environment("ALBORZ_SCOUT_SEED").to_int() if OS.has_environment("ALBORZ_SCOUT_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("ALBORZ_SCOUT_LANG") if OS.has_environment("ALBORZ_SCOUT_LANG") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", Game.lang == "en")
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = 20
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true,
		"ancientwyrm": true, "kondrow": true, "zahhak": true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.set_step("pass")
	main.start_world()
	await frames(9)
	main.goto_map("peaks", Vector2(985, 226))
	await clear_roamers()
	await follow("peaks", 330)
	await frames(42)
	var p: Node = main.player
	check("scout_live_enters_from_the_real_peaks_door", main.world.key == "alborz" and Game.Ch4.step() == "rescue",
		[main.world.key, p.global_position])
	if main.world.key != "alborz":
		done()
		return
	var initial := guards()
	check("scout_live_starts_with_three_authored_guards_and_locked_eyrie",
		initial.size() == 3 and not Game.Ch4.guards_cleared(main.world)
		and not Game.Ch4.exit_block("alborz_eyrie").is_empty())
	if OS.has_environment("SCOUT_REJOIN_FROM_SHELTER"):
		await verify_scout_shelter_rejoin(p, initial)
		done()
		return
	var route_only := OS.has_environment("SCOUT_ROUTE_ONLY")
	if route_only:
		for en in initial:
			en.queue_free()
		await frames(2)
	var w: Node = main.world
	var wind = w.wind_zones[0]["controller"]
	var stages := {}
	var active_frames := 0
	var max_drift := 0.0
	var arrow: Node2D = w.fx.overlay.get_node("Compass")
	var path: Array[Vector2] = []
	var found := false
	var hunt_remaining := false
	var cooldown := 0.0
	var start_gold := int(Game.state["gold"])
	for i in 2350:
		if i % 140 == 0:
			path.append(p.global_position)
		if p.dead:
			break
		var at_scout: bool = is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "alborz_scout"
		if at_scout:
			if guards().is_empty():
				found = true
				break
			# The test player must seek a remaining guard rather than follow
			# the rescue arrow in place. The real quest still requires all three.
			hunt_remaining = true
		p.joy = Vector2.from_angle(arrow.rotation)
		var drift: Vector2 = w.wind_drift(p.global_position, false)
		if Rect2(360, 350, 840, 440).has_point(p.global_position):
			stages[wind.phase_name()] = true
			if drift.x > 0.0:
				active_frames += 1
				max_drift = maxf(max_drift, drift.x)
		if not route_only:
			var target: Node = null
			var distance := INF if hunt_remaining else 150.0
			for en in guards():
				var d: float = p.pc().distance_to(en.center())
				if d < distance:
					distance = d
					target = en
			if is_instance_valid(target):
				var to: Vector2 = target.center() - p.pc()
				p.facing = p._dir_name(to)
				p.joy = to.normalized() if distance > 47.0 else Vector2.ZERO
				# Use open ground north of the lower pillar when returning
				# from the scout to a guard that retreated east of it.
				if hunt_remaining and p.global_position.x < 625.0 and target.global_position.x > 619.0:
					p.joy = (Vector2(628.0, 583.0) - p.global_position).normalized()
				if distance < 63.0:
					p.attack()
			if Game.hp < Game.max_hp() * 0.35 and int(Game.state["potions"]) > 0 and cooldown <= 0.0:
				p.drink()
				cooldown = 1.0
			cooldown -= 1.0 / 60.0
		await frames(1)
	p.joy = Vector2.ZERO
	check("scout_live_compass_reaches_scout_alive", found, [p.global_position, path, guards().size(), Game.hp, p.damage_taken])
	check("scout_live_crossing_sees_warning_and_real_drift", stages.has("warning") and stages.has("active")
		and active_frames > 0 and is_equal_approx(max_drift, 44.0), [stages, active_frames, max_drift])
	if not found or route_only:
		done()
		return
	check("scout_live_three_guard_deaths_use_normal_combat", initial.all(func(en): return not is_instance_valid(en) or en.dead)
		and guards().is_empty() and int(Game.state["gold"]) > start_gold and p.damage_taken >= 0.0)
	var purse := int(Game.state["gold"])
	check("scout_live_tap_opens_rescue_dialogue", await tap_sorush()
		and main.hud.dialogue.lines.has(Game.Ch4.line("s_free1")) and Game.Ch4.step() == "rescue")
	await finish_dialogue()
	check("scout_live_rescue_switches_to_zal_without_payout", Game.Ch4.step() == "return"
		and Game.Ch4.st()["scout_rescued"] and Game.quest_target().get("map") == "village" and int(Game.state["gold"]) == purse)
	check("scout_live_repeat_talk_does_not_duplicate_rescue", await tap_sorush())
	await finish_dialogue()
	check("scout_live_no_repeat_payout", int(Game.state["gold"]) == purse and Game.Ch4.step() == "return")
	check("scout_live_rescue_and_objective_survive_reload", Game.load_game() and Game.Ch4.step() == "return"
		and Game.Ch4.st()["scout_rescued"] and Game.objective() == Game.Ch4.line("o_return"))
	if fails.is_empty() and OS.has_environment("SCOUT_VERIFY_REPORT"):
		var report := preload("res://tests/alborz_report_route_test.gd").new()
		add_child(report)
		report.main = main
		await report.verify_report()
		return
	# Independent stationary probes after the continuous combat/dialogue. Start
	# points isolate the physical wind at the center of the authored shelter
	# and on open ground; only the real map and physics move the player.
	var exposed := await wind_timing(p, wind, Vector2(1062, 555))
	var sheltered := await wind_timing(p, wind, Vector2(918, 555))
	check("scout_live_wind_warning_does_not_move_player", absf(exposed.x) < 0.1 and absf(sheltered.x) < 0.1,
		[exposed, sheltered])
	check("scout_live_stone_shelter_attenuates_actual_displacement",
		exposed.y > 20.0 and exposed.y < 24.0 and sheltered.y > 2.0 and sheltered.y < 2.5
		and sheltered.y < exposed.y * 0.15, [exposed, sheltered])
	done()

## Reproduce the feet positions reached by combat near the central baffle.
## Only the start position is seeded; the live arrow, wind, and walls move the hero.
func verify_scout_shelter_rejoin(p: Node, initial: Array) -> void:
	for en in initial:
		en.queue_free()
	await frames(3)
	var w: Node = main.world
	var arrow: Node2D = w.fx.overlay.get_node("Compass")
	var wind = w.wind_zones[0]["controller"]
	for start in [Vector2(889.08, 571.0), Vector2(945.0, 615.0), Vector2(918.0, 480.0)]:
		p.global_position = start
		p.joy = Vector2.ZERO
		wind.reset()
		await frames(5)
		var contacts := 0
		var reached := false
		for i in 410:
			if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "alborz_scout":
				reached = true
				break
			if p.get_slide_collision_count() > 0:
				contacts += 1
			p.joy = Vector2.from_angle(arrow.rotation)
			await frames(1)
		p.joy = Vector2.ZERO
		check("shelter_rejoins_scout_route_%d_%d" % [start.x, start.y],
			reached and contacts == 0 and not p.dead and Game.Ch4.step() == "rescue",
			[p.global_position, contacts])

func wind_timing(p: Node, wind: WindGust, start: Vector2) -> Vector2:
	# Restart an isolated cycle here, not during the full passage.
	wind.reset()
	p.global_position = start
	p.joy = Vector2.ZERO
	await frames(24)
	var warning: float = p.global_position.x - start.x
	for i in 65:
		if wind.is_active():
			break
		await frames(1)
	var before: float = p.global_position.x
	await frames(30)
	return Vector2(warning, p.global_position.x - before)

func guards() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(en):
		return en.world == main.world and en.type in Game.Ch4.GUARDS and not en.dead)
