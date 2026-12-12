extends "res://tests/questpointtest.gd"
## Real campaign boss and dash collision. Disable autonomous moves and mana regen.

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("en" if Game.has_arg("--en") else "fa")
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "boss_ready")
	Game.v18()["seen"]["boss"] = true
	main.start_world()
	await frames(5)
	for scenario in ["direct", "charge", "cap", "rehearsal"]:
		await encounter(scenario)
	Game.rehearsal = false
	print("ARZHANG_FIRST_PILLAR_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func encounter(scenario: String) -> void:
	Game.rehearsal = false
	main.quiet_until = main.clock + 10.0
	main.goto_map("dungeon", Vector2(640, 748))
	await frames(5)
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	check(scenario + "_boss", is_instance_valid(b))
	if not is_instance_valid(b):
		return
	b.set_physics_process(false)
	b.engaged = true
	b.ph = 2
	b.bfx.clear()
	main.player.caster.set_physics_process(false)
	main.player.global_position = Vector2(648, 748)
	Game.rehearsal = scenario == "rehearsal"
	Game.mp = Game.max_mp() - (1.0 if scenario == "cap" else 8.0)
	var start := float(Game.mp)
	column(b).vanish()
	check(scenario + "_cleanup_no_reward", is_equal_approx(Game.mp, start))
	if scenario == "charge":
		await crash(b, "first_charge", 4.2)
		direct(b)
		check("direct_after_charge_no_mana", is_equal_approx(Game.mp, start), [start, Game.mp])
	else:
		direct(b)
		var expected := start if Game.rehearsal else minf(start + 4.0, Game.max_mp())
		check(scenario + "_first_mana", is_equal_approx(Game.mp, expected), [expected, Game.mp])
		var after_first := float(Game.mp)
		direct(b)
		check(scenario + "_no_second_payout", is_equal_approx(Game.mp, after_first), Game.mp)
	await crash(b, scenario + "_normal_charge", 3.2)

func column(b: Node) -> Node:
	var pillar: Node = main.world.spawn_arena("gravepillar", Vector2(672, 654), {"hp": 45, "owner": b})
	b.pillars = [pillar]
	b.shield = 1
	return pillar

func direct(b: Node) -> void:
	var pillar := column(b)
	pillar.hurt(pillar.hp + 1.0, false, Vector2.RIGHT)

func crash(b: Node, label: String, seconds: float) -> void:
	var pillar := column(b)
	var before := float(Game.mp)
	b.global_position = Vector2(612, 654)
	b.staggered = 0.0
	b._dash(0.0, 7.6, 0.9, 1.3)
	for i in 12:
		await frames(1)
		if b._motion_step(1.0 / 60.0):
			break
	check(label + "_duration", pillar.dead and is_equal_approx(b.staggered, seconds), [pillar.dead, b.staggered])
	check(label + "_no_mana", is_equal_approx(Game.mp, before), [before, Game.mp])
