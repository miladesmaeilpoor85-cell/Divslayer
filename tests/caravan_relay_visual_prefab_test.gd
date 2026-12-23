extends "res://tests/questpointtest.gd"
## Native isolated art-prefab smoke test under the actual Caravanserai's
## YSort. Gameplay interactions and persistent relay are separately tested.

func _has_collision(n: Node) -> bool:
	if n is CollisionObject2D or n is CollisionShape2D:
		return true
	for c in n.get_children():
		if _has_collision(c):
			return true
	return false

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(9)
	main.goto_map("zabol_caravanserai", Vector2(740,95))
	await frames(35)
	check("actual_caravanserai_world", main.world.key == "zabol_caravanserai")
	var cargo: Node2D = load("res://scenes/stages/visuals/caravan_relay_visual.tscn").instantiate()
	cargo.set_mode("carried") # pre-ready use supported
	cargo.set_variant("contract")
	main.world.ysort.add_child(cargo)
	cargo.global_position = Vector2(420,820)
	await frames(2)
	var body: Node2D = cargo.get_node("Body")
	var sprite: Sprite2D = body.get_node("Crate")
	check("uses_registered_crate_art", sprite.texture.resource_path == "res://assets/art/MapObjects/g_crate.png" and sprite.texture.get_size() == Vector2(78,78))
	check("pre_ready_carried_state", body.visible and body.position == Vector2(0,-38) and body.scale.is_equal_approx(Vector2.ONE * 0.8) and body.z_index == 1)
	var contract_seal: Color = body.get_node("SealCloth").color
	cargo.set_variant("provisions")
	check("branch_specific_seal_color", contract_seal != body.get_node("SealCloth").color)
	cargo.set_mode("source")
	await frames(1)
	check("source_stationary_real_scale", body.visible and body.position == Vector2.ZERO and body.scale == Vector2.ONE and body.z_index == 0 and sprite.get_rect().size.x * sprite.scale.x > 32 and sprite.get_rect().size.x * sprite.scale.x < 34)
	cargo.set_mode("delivered")
	check("delivered_stationary_no_anchor_change", body.visible and body.position == Vector2.ZERO and cargo.global_position == Vector2(420,820))
	cargo.set_mode("inactive")
	check("inactive_cargo_hidden", not body.visible)
	cargo.set_mode("source")
	check("source_can_reappear", body.visible)
	check("cargo_no_collision_or_interaction_group", not _has_collision(cargo) and not cargo.is_in_group("npcs") and not cargo.is_in_group("quest_points"))
	var pads := []
	var specs := [[Vector2(420,820),"source"],[Vector2(750,650),"weigh"],[Vector2(1080,820),"destination"]]
	for spec in specs:
		var pad: Node2D = load("res://scenes/stages/visuals/caravan_relay_pad.tscn").instantiate()
		pad.set_mode(spec[1])
		main.world.add_child(pad)
		pad.global_position = spec[0]
		pads.append(pad)
	await frames(2)
	var good := 0
	for i in specs.size():
		var pad: Node2D = pads[i]
		if pad.global_position == specs[i][0] and pad.mode == specs[i][1] and pad.z_index == -2 and not _has_collision(pad) and not pad.is_in_group("npcs") and not pad.is_in_group("quest_points"):
			good += 1
	check("three_exact_noncolliding_ground_pads", good == 3, good)
	pads[0].set_mode("inactive")
	pads[1].set_mode("inactive")
	pads[2].set_mode("delivered")
	check("pad_delivery_modes_stay_at_actual_positions", pads[0].mode == "inactive" and pads[1].mode == "inactive" and pads[2].mode == "delivered" and pads[2].global_position == Vector2(1080,820))
	check("expected_cases", results.size() == 11)
	printerr("CARAVAN_RELAY_VISUAL_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
