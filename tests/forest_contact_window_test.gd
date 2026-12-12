extends "res://tests/questpointtest.gd"
## Stage contact at the wagon with one real foe. No contact attack may carry
## partial progress across a gap, stun or loss of its target.
func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(8)
	main.goto_map("forest", Vector2(709, 564))
	await frames(4)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world == main.world:
			e.queue_free()
	await frames(4)
	var p: Node = main.player
	for kind in ["slime", "wraith"]:
		var start: Vector2 = p.global_position + Vector2(-19, -3)
		var foe: Node = main.world.spawn_enemy(kind, start)
		foe.teleport_cooldown = 99
		p.invuln = 0.0
		var hp := float(Game.hp)
		await frames(18)
		check(kind + "_warns_before_hit", is_instance_valid(foe.contact_cue) and foe.contact_cue.visible and Game.hp == hp)
		check(kind + "_holds_position", start.distance_to(foe.global_position) < 1.0)
		foe.global_position = start - Vector2(70, 0)
		await frames(3)
		check(kind + "_escape", not foe.contact_cue.visible and foe.contact_age == 0.0 and Game.hp == hp)
		foe.global_position = start
		await frames(18)
		check(kind + "_fresh_warning", foe.contact_cue.visible and Game.hp == hp)
		foe.apply_status("stun", 0.2)
		await frames(4)
		check(kind + "_stun_cancels", not foe.contact_cue.visible and foe.contact_age == 0.0)
		await frames(26)
		check(kind + "_no_early_hit", Game.hp == hp)
		await frames(16)
		var damage := Game.incoming(foe.dmg, "forest")
		check(kind + "_one_hit", Game.hp == hp - damage and not foe.contact_cue.visible, [Game.hp, hp, damage])
		await frames(55)
		check(kind + "_repeat_cadence", Game.hp == hp - 2 * damage)
		foe.queue_free()
		await frames(3)
	print("FOREST_WINDOW_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
