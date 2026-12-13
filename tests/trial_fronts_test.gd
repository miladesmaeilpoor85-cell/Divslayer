extends "res://tests/trialtest.gd"

func run(m: Node) -> void:
	main = m
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	await get_tree().process_frame
	var p = await hero("warrior")
	var tr = main.world.trial
	for origin in [Vector2(550, 630), Vector2(115, 120), Vector2(960, 310)]:
		p.global_position = origin
		for n in [1, 2, 3, 4, 5, 15, 20]:
			tr.wave = n - 1
			tr.start_wave()
			var pl := Trial.plan(n)
			var safe: bool = tr.foes.size() == pl.count + int(pl.champion)
			var fronts := {}
			var slots := []
			for e in tr.foes:
				var pos: Vector2 = e.position
				safe = safe and pos.distance_to(origin) > 220 and main.world.free_spot(pos, Vector2(30, 30))
				for last in slots:
					safe = safe and pos.distance_to(last) >= 70
				slots.append(pos)
				fronts["north" if pos.y <= 260 else ("west" if pos.x < 550 else "east")] = true
				e.queue_free()
			var label := str(origin) + "_" + str(n)
			check("safe_formation_" + label, safe, slots)
			check("fronts_" + label, fronts.size() == mini(n, 3) and fronts.has("north") == (n != 2), fronts)
			if n == 4:
				check("northern_shooter_" + label, tr.foes[0].type == "archer" and not tr.foes[0].shoots.is_empty() and tr.foes[0].position.y <= 260)
			if n == 4 and origin.x == 550:
				var archer = tr.foes[0]
				archer.shoot_t = 0.0
				archer._shooter(0.1, Vector2.DOWN * 180, 180, p)
				check("one_slow_bolt", main.world.bossfx.shots.size() == 1 and main.world.bossfx.shots[0].src == "archer:bolt")
	await frames(3)
	get_tree().quit(0 if fails.is_empty() else 1)
