extends "res://tests/wyrm_door_route_test.gd"
## Real optional gate, entrance telegraphs and an untuned three-phase fight.

func run(m: Node) -> void:
	main = m
	seed(int(OS.get_environment("GALE_SEED")) if OS.has_environment("GALE_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("GALE_LANG") if OS.has_environment("GALE_LANG") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", Game.lang == "en")
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	var modest_gear := OS.has_environment("GALE_MODEST_GEAR")
	Game.state["level"] = 19 if modest_gear else 20
	Game.state["weapon"] = 4 if modest_gear else 6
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
	Game.Ch4.st()["scout_rescued"] = true
	Game.Ch4.set_step("done")
	main.start_world()
	await frames(9)
	main.goto_map("alborz", Vector2(1328, 553))
	await clear_roamers()

	var p: Node = main.player
	var hp_before: float = Game.hp
	await follow("alborz", 220)
	await frames(45)
	check("gale_real_gate_enters_high_eyrie", main.world.key == "alborz_eyrie" and not p.dead,
		[main.world.key, p.global_position])
	if main.world.key != "alborz_eyrie":
		done()
		return
	var b: Node
	for en in get_tree().get_nodes_in_group("bosses"):
		if en.world == main.world and en.type == "alborzwarden":
			b = en
	check("gale_encounter_starts_with_authored_boss", is_instance_valid(b) and not b.dead and b.hp == b.max_hp)
	if not is_instance_valid(b):
		done()
		return
	var spawn := Vector2(499, 318)
	var bfx: Node = main.world.bossfx
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var path: Array[Vector2] = []
	var early_motion: float = b.global_position.distance_to(spawn)
	var early_moves: Dictionary = b.moves.duplicate()
	var pause_frames := 0
	for i in 800:
		if b.engaged or p.dead:
			break
		if i % 90 == 0:
			path.append(p.global_position)
		early_motion = maxf(early_motion, b.global_position.distance_to(spawn))
		early_moves = b.moves.duplicate()
		if p.global_position.x >= 233.0 and p.global_position.x < 313.0 and pause_frames < 125:
			pause_frames += 1
			p.joy = Vector2.ZERO
		else:
			p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("gale_reaches_arena_instead_of_introducing_behind_wall", b.engaged and not p.dead and p.global_position.x >= 365.0,
		[p.global_position, b.global_position, path])
	check("gale_waits_while_hero_observes_entrance", early_moves.is_empty() and early_motion < 1.0 and Game.hp == hp_before
		and pause_frames == 125, [early_moves, early_motion, hp_before - Game.hp, pause_frames])
	if not b.engaged:
		done()
		return
	await frames(2)
	var boss_ui = main.hud.boss_ui
	check("gale_localized_hud_keeps_optional_fight_nonmodal", boss_ui.boss == b and boss_ui.showing()
		and boss_ui.name_l.text.begins_with(Game.boss_name("alborzwarden"))
		and not main.hud.intro.on and not get_tree().paused)
	# Hold mid-range before attacking; the late-game weapon otherwise skips
	# the earliest wind attack by pushing through phases too quickly.
	for i in 145:
		if b.moves.has("crosswind") or p.dead:
			break
		var distance: float = p.pc().distance_to(b.center())
		p.joy = Vector2.DOWN if distance < 200.0 else Vector2.ZERO
		await frames(1)
	p.joy = Vector2.ZERO
	var lanes: int = bfx.tele.filter(func(cue): return cue.get("src") == "crosswind" and cue.get("kind") == "lane").size()
	check("gale_native_crosswind_marks_three_lanes", lanes == 3, [b.moves, lanes, bfx.tele.size()])
	var check_vortex := OS.has_environment("GALE_CHECK_VORTEX")
	if check_vortex:
		await _exercise_native_vortex(b, p, bfx)
	var fan_case := OS.get_environment("GALE_FAN_CASE")
	var before := int(Game.state["gold"])
	var reward := int(round(float(b.gold) * Game.gold_mul()))
	var stats := [Game.lvl(), Game.max_hp(), Game.atk(), Game.defense(), b.max_hp]
	if not fan_case.is_empty():
		await _exercise_phase_three_fixture(b, p, bfx, fan_case == "escape")
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	var t := 0.0
	var low: float = Game.hp
	var active := 0
	for i in 60 * 190:
		if p.dead or b.dead or get_tree().paused:
			break
		t += 1.0 / 60.0
		low = minf(low, Game.hp)
		if main.world.wind_drift(p.global_position, false).length() > 0.0:
			active += 1
		if i % 6 == 0:
			# In this coverage run, use patient single strikes rather than a
			# damage race. A critical combo can kill the Warden before the
			# final phase; the unpaced scenario above still covers a normal win.
			var phase_probe: bool = modest_gear and fan_case.is_empty() and b.ph < 3
			_bot_step(b, p, bfx, st, t, not phase_probe or p.combo_t <= 0.0)
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	check("gale_full_hp_single_life_win" if fan_case.is_empty() else "gale_fixture_finishes_after_the_native_fan", won,
		[stats, snappedf(t, 0.01), low, Game.hp, b.hp, b.phase_at, b.moves, bfx.dmg_by, st["dodges"], Game.state["potions"]])
	# The ordinary modest-gear playthrough still has to exercise all phases
	# without fixture hits. The fan fixture separately asserts natural
	# transitions after each of its two controlled damage events.
	if modest_gear and fan_case.is_empty():
		check("gale_modest_gear_exercises_all_three_phases", b.phase_at.has(2) and b.phase_at.has(3), b.phase_at)
	check("gale_native_wind_and_crosswind_are_exercised", active > 0 and b.moves.has("crosswind"), [active, b.moves])
	if won:
		check("gale_victory_clears_combat_telegraphs", not bfx.busy() and bfx.laters.is_empty())
		check("gale_rewards_and_optional_progress_survive_reload", Game.load_game() and Game.is_defeated("alborzwarden")
			and Game.Ch4.step() == "done" and Game.Ch4.objective().is_empty() and int(Game.state["gold"]) - before == reward,
			[int(Game.state["gold"]) - before, reward, Game.Ch4.objective(), Game.quest_target()])
		main.goto_map("alborz_eyrie", Vector2(61, 584))
		await frames(36)
		check("gale_reentry_does_not_respawn_boss_or_repeat_payout", int(Game.state["gold"]) - before == reward
			and get_tree().get_nodes_in_group("bosses").all(func(other):
				return other.world != main.world or other.type != "alborzwarden" or other.dead))
	done()

## The continuous fight is a separate scenario. A rapid kill (including
## burn already in flight) can legitimately end it before the fan. In the
## focused probe, two ordinary damage events cross the stock thresholds
## with HP in reserve. The AI, invulnerability, wind and timers stay live.
func _exercise_phase_three_fixture(b: Node, p: Node, bfx: Node, escape: bool) -> void:
	var thresholds: Array = b.cfg.get("phases", [])
	if thresholds.size() < 2:
		check("gale_fixture_has_two_native_thresholds", false, thresholds)
		return
	var initial := float(b.hp)
	var phase2_hp := float(b.max_hp) * lerpf(float(thresholds[1]), float(thresholds[0]), 0.5)
	var phase3_hp := float(b.max_hp) * float(thresholds[1]) * 0.65
	b.global_position += Vector2(500, 335) - b.center()
	p.global_position = Vector2(500, 557)
	p.joy = Vector2.ZERO
	b.hurt(float(b.hp) - phase2_hp, false, Vector2.ZERO)
	for i in 110:
		if b.ph == 2 and b.inv <= 0.0:
			break
		await frames(1)
	check("gale_fixture_reaches_real_phase_two_from_full_hp", is_equal_approx(initial, float(b.max_hp))
		and b.phase_at.has(2) and b.ph == 2 and not b.dead and b.inv <= 0.0, [initial, b.hp, b.phase_at, b.inv])
	if b.ph != 2 or b.dead or b.inv > 0.0:
		return
	b.hurt(float(b.hp) - phase3_hp, false, Vector2.ZERO)
	await frames(2)
	check("gale_fixture_enters_real_phase_three_with_health_to_spare", b.ph == 3 and b.phase_at.has(3)
		and b.hp >= phase3_hp - 0.1 and b.inv > 0.0 and b.est.is_empty(), [b.hp, b.phase_at, b.inv, b.est])
	if b.ph != 3 or b.dead:
		return
	# Rearm the clear lane once, then steer gently south if the wind slides
	# us in. Do not write a position or a cooldown during the warning.
	b.global_position += Vector2(500, 335) - b.center()
	p.global_position = Vector2(500, 557)
	for i in 270:
		if b.moves.has("gale_fan") or b.dead or p.dead:
			break
		var distance: float = p.pc().distance_to(b.center())
		p.joy = Vector2.DOWN if distance < 202.0 and p.global_position.y < 575.0 else Vector2.ZERO
		await frames(1)
	p.joy = Vector2.ZERO
	check("gale_phase_three_fan_exercised_at_mid_range", b.moves.has("gale_fan"),
		[b.phase_at, b.moves, b.hp, b.inv, p.pc().distance_to(b.center())])
	if b.moves.has("gale_fan"):
		await _exercise_native_fan(b, p, bfx, escape)

## Both branches observe the actual phase-III windup and resolution.
func _exercise_native_fan(b: Node, p: Node, bfx: Node, escape: bool) -> void:
	var cues: Array = bfx.tele.filter(func(cue): return cue.get("src") == "gale_fan" and cue.get("kind") == "cone")
	check("gale_fan_marks_the_player_before_damage", b.ph == 3 and cues.size() == 1
		and bfx.in_cone(cues[0]) and float(cues[0]["t"]) > 0.7
		and is_equal_approx(float(cues[0]["total"]), 0.92) and not bfx.dmg_by.has("gale_fan"), [p.pc(), b.center(), bfx.dmg_by])
	if cues.size() != 1:
		return
	var cue: Dictionary = cues[0]
	var lateral := Vector2.from_angle(float(cue["a"])).orthogonal()
	# Walk out of the side of the wind arc; this does not rely on invulnerability.
	for i in 75:
		if bool(cue["done"]) or p.dead:
			break
		p.joy = lateral if escape and bfx.in_cone(cue) else Vector2.ZERO
		await frames(1)
	p.joy = Vector2.ZERO
	var fan_damage := float(bfx.dmg_by.get("gale_fan", 0.0))
	check("gale_fan_resolves_and_rewards_leaving_arc" if escape else "gale_fan_resolves_and_hits_inside_arc",
		bool(cue["done"]) and not p.dead and (fan_damage == 0.0 and not bfx.in_cone(cue) if escape else fan_damage > 0.0),
		[fan_damage, p.pc(), bfx.in_cone(cue), cue["done"]])

## Let the live AI choose the ordinary close-range circle before damage to the boss.
func _exercise_native_vortex(b: Node, p: Node, bfx: Node) -> void:
	var ring: Dictionary = {}
	for i in 280:
		for cue in bfx.tele:
			if cue.get("src") == "vortex" and cue.get("kind") == "circle":
				ring = cue
				break
		if not ring.is_empty() or p.dead:
			break
		var to: Vector2 = b.center() - p.pc()
		p.joy = to.normalized() if to.length() > 84.0 else Vector2.ZERO
		await frames(1)
	p.joy = Vector2.ZERO
	check("gale_vortex_is_chosen_by_native_close_range_ai", not ring.is_empty() and not p.dead,
		[b.moves, p.pc(), b.center()])
	if ring.is_empty():
		return
	var before := float(bfx.dmg_by.get("vortex", 0.0))
	var action: Label = main.hud.boss_ui.action_l
	await get_tree().process_frame
	await get_tree().process_frame
	check("gale_vortex_hud_shows_live_ring_action_without_stale_lanes",
		action.visible and action.text == Game.t("Roll toward open ground", "به فضای باز غلت بزن")
		and main.hud.notify.showing_text().is_empty(), [action.text, main.hud.notify.showing_text()])
	check("gale_vortex_warning_includes_contact_margin", bfx.in_circle(ring)
		and is_equal_approx(bfx._circle_warning_radius(ring), float(ring["r"]) + bfx.CIRCLE_CONTACT_PAD))
	for i in 75:
		if bool(ring["done"]) or p.dead:
			break
		await frames(1)
	await get_tree().process_frame
	await get_tree().process_frame
	check("gale_vortex_action_expires_with_native_warning", bool(ring["done"]) and not action.visible
		and float(bfx.dmg_by.get("vortex", 0.0)) > before, [bfx.dmg_by, action.text])
