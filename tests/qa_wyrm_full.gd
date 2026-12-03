extends "res://tests/wyrm_door_route_test.gd"
## Single-life regression beginning with a prepared post-vault checkpoint.
## Native door, combat, and rewards. Only authored roaming foes are isolated.

func run(m: Node) -> void:
	main = m
	seed(int(OS.get_environment("WYRM_SEED")) if OS.has_environment("WYRM_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("WYRM_LANG") if OS.has_environment("WYRM_LANG") else "fa")
	Game.set_setting("fx", 0)
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = SPEC["ancientwyrm"][2]
	Game.state["weapon"] = SPEC["ancientwyrm"][3]
	Game.state["armor"] = SPEC["ancientwyrm"][4]
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true}
	Game.Ch2.set_step("shards")
	for shard in ["judgement", "frost", "memory"]:
		Game.Ch2.take_shard(shard)
	Game.Ch2.st()["heart"] = "have"
	Game.Ch2.st()["vault"] = ["vault3"]
	Game.Ch2.st()["vault_open"] = true
	main.start_world()
	await frames(9)
	main.goto_map("sanctum", Vector2(1141, 96))
	await clear_roamers()
	var p: Node = main.player
	if not await to_sorush(p) or not await tap_sorush():
		check("wyrm_live_can_speak_to_sorush", false, p.global_position)
		done()
		return
	await finish_dialogue()
	await follow("sanctum", 720)
	await frames(55)
	if main.world.key != "wyrmhollow":
		check("wyrm_live_enters_from_native_door", false, main.world.key)
		done()
		return
	check("wyrm_live_enters_from_native_door", true, p.global_position)
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "ancientwyrm":
				b = en
			else:
				en.queue_free()
	await frames(40)
	if not is_instance_valid(b):
		check("wyrm_live_spawn", false)
		done()
		return
	# Same type as a brood summon, but not spawned by the dragon.
	var ordinary: Node = main.world.spawn_enemy("wyrmling", Vector2(165, 895))
	ordinary.set_physics_process(false)
	var spawn: Vector2 = b.global_position
	var bfx: Node = main.world.bossfx
	var initial_hp: float = Game.hp
	var early_moves := {}
	var early_hp := 0.0
	var early_motion := 0.0
	var pause_frames := 0
	var ice := 0
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	for i in 800:
		if b.engaged or p.dead:
			break
		if main.world.on_ice(p.body_rect()):
			ice += 1
		early_moves = b.moves.duplicate()
		early_hp = initial_hp - Game.hp
		early_motion = maxf(early_motion, spawn.distance_to(b.global_position))
		# Let a cautious player read the arena without charging into it.
		var gap: float = (p.global_position + Vector2(0, -17)).distance_to(b.center())
		if p.global_position.y > 732.0 and gap <= 435.0 and gap > 330.0 and pause_frames < 125:
			pause_frames += 1
			p.joy = Vector2.ZERO
		else:
			p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("wyrm_live_reaches_encounter", b.engaged and not p.dead, [p.global_position, b.global_position])
	check("wyrm_live_no_premature_motion_telegraph_or_damage", early_moves.is_empty() and early_hp == 0.0 and early_motion < 1.0, [early_moves, early_hp, early_motion, pause_frames])
	check("wyrm_live_grotto_reaches_lair_without_ice", p.global_position.y >= 750.0 and ice == 0, [p.global_position, ice])
	if not b.engaged:
		done()
		return
	await frames(2)
	check("wyrm_live_first_encounter_uses_localized_intro", main.hud.intro.on and get_tree().paused
		and main.hud.intro.name_l.text == Game.boss_name("ancientwyrm") and b.moves.is_empty())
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
	check("wyrm_live_intro_touch_resumes_fight", not get_tree().paused and not main.hud.intro.on)
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	var t := 0.0
	var low: float = Game.hp
	var peak := 0
	var saw_flight := false
	var start := {"level": Game.lvl(), "hp": Game.max_hp(), "atk": Game.atk(), "def": Game.defense(), "boss_hp": b.max_hp}
	for i in 60 * 190:
		if p.dead or b.dead or get_tree().paused:
			break
		t += 1.0 / 60.0
		low = minf(low, Game.hp)
		peak = maxi(peak, b._alive_minions())
		saw_flight = saw_flight or b.cloaked
		if i % 6 == 0:
			_bot_step(b, p, bfx, st, t)
			if b.cloaked and p.joy == Vector2.ZERO:
				p.joy = Vector2.RIGHT if p.global_position.x < 790.0 else Vector2.LEFT
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	var after: int = b._alive_minions()
	check("wyrm_live_full_three_phase_single_life_win", won and b.ph == 3 and b.phase_at.has(2) and b.phase_at.has(3),
		{"start": start, "time": snapped(t, 0.01), "low": low, "hp": Game.hp, "boss_left": b.hp, "phases": b.phase_at, "moves": b.moves, "dodges": st["dodges"], "potions": Game.state["potions"], "damage": bfx.dmg_by})
	check("wyrm_live_native_brood_flight_and_storm", peak > 0 and saw_flight and b.moves.has("storm"), [peak, saw_flight, b.moves])
	if won:
		check("wyrm_live_clears_effects_and_own_brood", not bfx.busy() and bfx.laters.is_empty() and after == 0, [after, bfx.laters.size()])
		check("wyrm_live_keeps_unrelated_wyrmling", is_instance_valid(ordinary) and not ordinary.dead)
		var damage_before: float = p.damage_taken
		if OS.get_environment("WYRM_CONTACT") == "1" and after > 0:
			p.invuln = 0.0
			for i in 45:
				if not is_instance_valid(b) or b._alive_minions() == 0:
					break
				p.global_position = b.minions[0].global_position
				await frames(1)
		await frames(100)
		check("wyrm_live_no_after_damage_from_brood", p.damage_taken == damage_before, p.damage_taken - damage_before)
		check("wyrm_live_victory_and_relic_persist", Game.load_game() and Game.is_defeated("ancientwyrm")
			and Game.Ch2.step() == "slain" and Game.Gear.has_relic("vengeance") and Game.quest_target().get("map") == "village",
			[Game.Ch2.step(), Game.quest_target()])
	if won and fails.is_empty() and OS.get_environment("WYRM_VERIFY_EPILOGUE") == "1":
		var epilogue := preload("res://tests/wyrm_epilogue_route_test.gd").new()
		add_child(epilogue)
		epilogue.main = main
		await epilogue.verify_return()
		return
	done()
