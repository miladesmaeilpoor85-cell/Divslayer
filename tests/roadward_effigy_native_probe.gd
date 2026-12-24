extends "res://tests/questpointtest.gd"

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_game("rogue")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	main.goto_map("forest", Vector2(560,470))
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await frames(4)
	var p: Node = main.player
	p.invuln = 0.0
	p.sneaking = true
	# Choose a verified open patch for the stationary assertion rather than
	# spawning inside an existing wall and measuring the collision correction.
	var pair := Vector2.ZERO
	for x in range(120,1000,60):
		for y in range(140,650,60):
			var loc := Vector2(x,y)
			if not main.world.wall_hit(Rect2(loc-Vector2(45,50),Vector2(90,100))) and not main.world.wall_hit(Rect2(loc+Vector2(155,-50),Vector2(90,100))):
				pair = loc
				break
		if pair != Vector2.ZERO:
			break
	p.global_position = pair
	var e: Node = main.world.spawn_enemy("wolf", p.global_position + Vector2(200, 0))
	e.roadward_effigy = true
	e.calm = 0.0
	var home: Vector2 = e.global_position
	await frames(10)
	check("real_stealth_reduced_notice", not e.alert, [p.stealth_mul(), e.alert])
	p.sneaking = false
	await frames(10)
	check("real_visible_notice_no_chase", e.alert and e.global_position.is_equal_approx(home), [e.alert,e.global_position,home])
	p.global_position = e.global_position + Vector2(-12, 0)
	var hp0 := Game.hp
	await frames(80)
	check("native_effigy_never_contacts_player", Game.hp == hp0 and e.global_position.is_equal_approx(home), [Game.hp,hp0,e.global_position,home])
	p.sneaking = true
	e.alert = false
	e.hp = 100000.0
	e.max_hp = e.hp
	var xp0 := int(Game.state["xp"])
	var gold0 := int(Game.state["gold"])
	var ult0 := Game.ult()
	var ach0: Dictionary = Game.Ach.p()["stats"].duplicate(true)
	var mp0 := Game.mp
	var hits0: int = p.hits_landed
	var hits_spell0: int = p.caster.spell_hits
	var hp_ef: float = e.hp
	p._resolve_attack_impact({"heavy":false,"reach":40.0,"aim":Vector2.RIGHT,"facing":"right","target":e,"multiplier":1.0,"combo_level":0,"sneak_attack":true})
	check("real_melee_impact_no_economy_or_stats", e.hp < hp_ef and e.knock.length()>0.0 and int(Game.state["xp"])==xp0 and int(Game.state["gold"])==gold0 and Game.ult()==ult0 and Game.Ach.p()["stats"]==ach0 and Game.mp==mp0 and p.hits_landed==hits0,[hp_ef,e.hp,e.knock,Game.ult()])
	hp_ef=e.hp
	p.caster.hit(e, 7.0, Vector2.RIGHT, "stun", 1.0)
	check("real_spell_impact_no_economy_or_meter", e.hp < hp_ef and e.has_status("stun") and p.caster.spell_hits==hits_spell0 and Game.ult()==ult0 and Game.Ach.p()["stats"]==ach0,[hp_ef,e.hp,e.knock])
	# True death from damage, not dismissal; no rewards or normal defeat signal.
	var callbacks: Array = []
	e.normal_defeat_completed.connect(func(): callbacks.append(1))
	e.hurt(100001.0,false,Vector2.RIGHT)
	check("real_death_no_ordinary_rewards", e.dead and callbacks.is_empty() and int(Game.state["xp"])==xp0 and int(Game.state["gold"])==gold0 and Game.ult()==ult0 and Game.Ach.p()["stats"]==ach0)
	print("ROADWARD_EFFIGY_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
