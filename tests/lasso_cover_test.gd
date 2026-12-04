extends "res://tests/clue_touch_layout_test.gd"
## Isolate one spawned foe while retaining the real Frostvale terrain.

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true}
	main.start_world()
	await frames(4)
	for setup in [[true, true], [false, true], [true, false], [false, false]]:
		await _probe(bool(setup[0]), bool(setup[1]))
	if not OS.has_environment("DIVSLAYER_LASSO_BASELINE"):
		await _probe(true, false, true)
	get_tree().quit(1 if failures else 0)

func _probe(blocked: bool, held: bool, alternate := false) -> void:
	var y := 266.0 if blocked else 325.0
	main.player.revive()
	main.goto_map("frostvale", Vector2(618, y))
	for foe in get_tree().get_nodes_in_group("enemies"):
		foe.queue_free()
	await frames(5)
	var p: Node = main.player
	p.shove_cd = 0.0
	p.attacking = 0.0
	p.stamina = Game.max_stamina()
	p.facing = "left"
	var foe: Node = main.world.spawn_enemy("frostwolf", Vector2(512, y))
	var other: Node = main.world.spawn_enemy("frostwolf", Vector2(618, y + 145.0)) if alternate else null
	await frames(1)
	var a: Vector2 = p.global_position + Vector2(0, -17)
	var b: Vector2 = foe.center()
	var space: PhysicsDirectSpaceState2D = p.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(a, b, 1)
	var result := space.intersect_ray(query)
	check("real_geometry_matches_fixture_" + str([blocked, held]), result.is_empty() == not blocked, [a, b])
	var pre: int = p.sig_uses
	if held:
		p.joy = (b-a).normalized()
	var pressed := await _press_lasso()
	p.joy = Vector2.ZERO
	var stun: bool = foe.has_status("stun")
	print("LASSO_COVER ", [blocked, held, not result.is_empty(), stun, p.sig_uses-pre])
	check("native_lasso_was_used", pressed and p.sig_uses == pre + 1)
	var expect := not blocked or OS.has_environment("DIVSLAYER_LASSO_BASELINE")
	check("lasso_cover_contact_" + str([blocked, held]), stun == expect)
	if alternate:
		check("blocked_nearest_does_not_steal_assisted_lasso", other.has_status("stun") and not stun)
	elif blocked and not OS.has_environment("DIVSLAYER_LASSO_BASELINE"):
		var tethers: Array = main.world.spells.tethers
		var cast_end := a + (b-a).normalized() * 200.0 if held else a + Vector2.LEFT * 200.0
		var cast_contact := space.intersect_ray(PhysicsRayQueryParameters2D.create(a, cast_end, 1))
		check("unattached_rope_ends_at_wall", not tethers.is_empty() and not cast_contact.is_empty()
			and (tethers.back()["b"] as Vector2).is_equal_approx(cast_contact["position"]))

func _press_lasso() -> bool:
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("shove", {})
	if action.is_empty():
		return false
	var pos: Vector2 = pad.get_global_transform_with_canvas() * action["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = pos
		event.pressed = down
		get_viewport().push_input(event, true)
		await frames(1)
	return true
