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
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	var t := 0.0
	var low: float = Game.hp
	var active := 0
	var before := int(Game.state["gold"])
	var reward := int(round(float(b.gold) * Game.gold_mul()))
	var stats := [Game.lvl(), Game.max_hp(), Game.atk(), Game.defense(), b.max_hp]
	for i in 60 * 190:
		if p.dead or b.dead or get_tree().paused:
			break
		t += 1.0 / 60.0
		low = minf(low, Game.hp)
		if main.world.wind_drift(p.global_position, false).length() > 0.0:
			active += 1
		if i % 6 == 0:
			_bot_step(b, p, bfx, st, t)
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	check("gale_full_hp_single_life_win", won and b.ph == 3 and b.phase_at.has(3),
		[stats, snappedf(t, 0.01), low, Game.hp, b.hp, b.phase_at, b.moves, bfx.dmg_by, st["dodges"], Game.state["potions"]])
	# A high-tier critical can skip the middle health band. Still cover
	# all three phases with a separate, ordinary lower-tier equipment run.
	if modest_gear:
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
