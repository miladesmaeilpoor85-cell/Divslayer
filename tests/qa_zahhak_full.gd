extends "res://tests/wyrm_door_route_test.gd"
## Real gate, compass, intro touch and full native single-life battle.

func run(m: Node) -> void:
	main = m
	seed(int(OS.get_environment("ZAHHAK_SEED")) if OS.has_environment("ZAHHAK_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("ZAHHAK_LANG") if OS.has_environment("ZAHHAK_LANG") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", Game.lang == "en")
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = SPEC["zahhak"][2]
	Game.state["weapon"] = SPEC["zahhak"][3]
	Game.state["armor"] = SPEC["zahhak"][4]
	Game.state["potions"] = 5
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
	main.start_world()
	await frames(9)
	main.goto_map("damavand", Vector2(760, 116) if Game.lang == "fa" else Vector2(745, 121))
	await clear_roamers()
	await follow("damavand", 250)
	await frames(52)
	var p: Node = main.player
	check("zahhak_live_uses_real_gate", main.world.key == "zahhakcave" and not p.dead, [main.world.key, p.global_position])
	if main.world.key != "zahhakcave":
		done()
		return
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "zahhak":
				b = en
			else:
				en.queue_free()
	await frames(4)
	check("zahhak_live_has_story_boss", is_instance_valid(b))
	if not is_instance_valid(b):
		done()
		return
	var hp_before: float = Game.hp
	var spawn: Vector2 = b.global_position
	var early_motion := 0.0
	var early_moves := {}
	var pause_frames := 0
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var path: Array[Vector2] = []
	for i in 950:
		if b.engaged or p.dead:
			break
		if i % 100 == 0:
			path.append(p.global_position)
		early_moves = b.moves.duplicate()
		early_motion = maxf(early_motion, spawn.distance_to(b.global_position))
		var gap: float = (p.global_position + Vector2(0, -17)).distance_to(b.center())
		if p.global_position.y > 470.0 and gap > 190.0 and gap < 325.0 and pause_frames < 125:
			pause_frames += 1
			p.joy = Vector2.ZERO
		else:
			p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("zahhak_live_reaches_encounter", b.engaged and not p.dead, [p.global_position, b.global_position, path])
	check("zahhak_live_no_premature_motion_telegraph_or_damage",
		early_moves.is_empty() and hp_before == Game.hp and early_motion < 1.0 and pause_frames == 125,
		[early_moves, hp_before - Game.hp, early_motion, pause_frames])
	if not b.engaged:
		done()
		return
	await frames(2)
	check("zahhak_live_localized_intro", main.hud.intro.on and get_tree().paused
		and main.hud.intro.name_l.text == Game.boss_name("zahhak") and p.global_position.y >= 505.0)
	var intro_tap := InputEventScreenTouch.new()
	intro_tap.index = 3
	intro_tap.position = Vector2(427, 200)
	intro_tap.pressed = true
	get_viewport().push_input(intro_tap, true)
	await frames(9)
	var release := intro_tap.duplicate() as InputEventScreenTouch
	release.pressed = false
	get_viewport().push_input(release, true)
	await frames(9)
	check("zahhak_live_intro_touch_resumes_fight", not get_tree().paused and not main.hud.intro.on)
	var bfx: Node = main.world.bossfx
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	var t := 0.0
	var low: float = Game.hp
	var peak := 0
	var start := {"level": Game.lvl(), "hp": Game.max_hp(), "atk": Game.atk(), "def": Game.defense(), "boss_hp": b.max_hp}
	for i in 60 * 190:
		if p.dead or b.dead or get_tree().paused:
			break
		t += 1.0 / 60.0
		low = minf(low, Game.hp)
		peak = maxi(peak, b._alive_minions())
		if i % 6 == 0:
			_bot_step(b, p, bfx, st, t)
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	check("zahhak_live_full_three_phase_single_life_win", won and b.ph == 3 and b.phase_at.has(2) and b.phase_at.has(3),
		{"start": start, "time": snapped(t, 0.01), "low": low, "hp": Game.hp, "boss_left": b.hp, "phases": b.phase_at,
		"moves": b.moves, "dodges": st["dodges"], "potions": Game.state["potions"], "damage": bfx.dmg_by, "minions": peak})
	if not won:
		done()
		return
	var leftovers: int = b._alive_minions()
	check("zahhak_live_clears_effects_and_own_summons", not bfx.busy() and bfx.laters.is_empty() and leftovers == 0,
		[leftovers, bfx.laters.size()])
	var damage_after: float = p.damage_taken
	var damage_log_after: Dictionary = bfx.dmg_by.duplicate()
	var existing_statuses: Array = p.statuses.keys()
	await frames(350)
	var dlg = main.hud.dialogue
	check("zahhak_live_sorush_confirms_the_binding", dlg.visible and get_tree().paused
		and dlg.speaker == Game.t("Sorush", "سروش") and dlg.lines.has(Game.Ch3.line("s3")))
	await finish_dialogue()
	check("zahhak_live_sorush_dialogue_resumes", not dlg.visible and not get_tree().paused)
	var status_ticks: float = float(bfx.dmg_by.get("status", 0.0)) - float(damage_log_after.get("status", 0.0))
	# Poison already applied by a hit may tick to expiry. That is not a new
	# post-victory attack: do not clear unrelated player statuses just to pass.
	check("zahhak_live_no_new_attack_after_victory", p.damage_taken - damage_after == status_ticks
		and (status_ticks == 0.0 or not existing_statuses.is_empty()) and p.statuses.is_empty(),
		[existing_statuses, status_ticks, p.damage_taken - damage_after])
	check("zahhak_live_victory_binds_and_saves", Game.load_game() and Game.is_defeated("zahhak")
		and Game.Ch3.step() == "bound" and Game.quest_target().get("map") == "village",
		[Game.Ch3.step(), Game.quest_target()])
	if fails.is_empty() and OS.has_environment("ZAHHAK_VERIFY_RETURN"):
		var epilogue := preload("res://tests/zahhak_epilogue_route_test.gd").new()
		add_child(epilogue)
		epilogue.main = main
		await epilogue.verify_zahhak_return()
		return
	done()
