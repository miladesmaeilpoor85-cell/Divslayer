extends "res://tests/questpointtest.gd"
## Compare first notice in the real Peaks AI at staged trail junctions.
## Stay west to kite a lone elephant or split the eagle from its slower ally east.

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_q(1, "done")
	Game.set_q(2, "active")
	Game.v18()["seen"]["boss2"] = true
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(8)
	main.quiet_until = main.clock + 20.0
	await approach("forest_arrival", Vector2(573, 890), [])
	var roster := []
	var clear := true
	for e in main.world.camp_foes():
		roster.append(e.type)
		if main.world.wall_hit(e.hit_rect()):
			clear = false
		for h in main.world.hazards:
			if h.rect.intersects(e.hit_rect()):
				clear = false
	roster.sort()
	check("unchanged_roster", roster == ["bat", "bat", "bat", "boss2", "golem", "golem", "imp", "imp"], roster)
	check("no_spawn_on_lava_or_rock", clear)
	# Walk the south lane without clearing foes, skipping combat or granting immunity.
	var hp := float(Game.hp)
	var first: Array = []
	for i in 115:
		main.player.joy = Vector2.UP
		await frames(1)
		first = threats()
		if not first.is_empty():
			break
	main.player.joy = Vector2.ZERO
	check("first_scout", first == ["imp"] and is_equal_approx(hp, Game.hp), [first, main.player.global_position])
	await approach("west_elephant", Vector2(195, 510), ["golem"])
	await approach("east_mixed_pair", Vector2(795, 664), ["bat", "golem"])
	await approach("forge_threshold", Vector2(935, 854), [])
	await approach("alborz_return", Vector2(943, 64), [])
	await approach("king_without_fast_adds", Vector2(550, 210), ["boss2"])
	print("PEAKS_ENCOUNTER_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func approach(label: String, feet: Vector2, expected: Array) -> void:
	seed(42)
	main.goto_map("peaks", feet)
	await frames(6)
	var alerted := threats()
	check(label, alerted == expected, alerted)

func threats() -> Array:
	var alerted := []
	for e in main.world.camp_foes():
		if (e.engaged if e.boss else e.alert):
			alerted.append(e.type)
	alerted.sort()
	return alerted
