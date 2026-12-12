extends "res://tests/forest_wagon_compass_test.gd"
## Stage the key handoff, then use Talk and the real Jamshid choice buttons.

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	var en := Game.has_arg("--en")
	get_tree().root.size = Vector2i(1280, 576) if en else Vector2i(854, 400)
	Game.set_lang("en" if en else "fa")
	Game.set_setting("left_hand", en)
	Game.set_setting("music", false)
	Game.set_setting("sound", false)
	for route in ["north", "south"]:
		Game.new_game("warrior")
		Game.Tut.skip()
		Game.set_q(1, "done")
		Game.brann_set("anvil")
		main.start_world()
		await frames(32)
		await exercise(route)
		main.world.queue_free()
		main.hud.queue_free()
		main.world = null
		main.player = null
		main.hud = null
		get_tree().paused = false
		await frames(4)
	print("JAMSHID_WATER_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func exercise(route: String) -> void:
	var smith := npc("brann")
	check(route + "_jamshid_with_key", is_instance_valid(smith) and Game.brann_key())
	if not is_instance_valid(smith):
		return
	main.player.global_position = smith.global_position + Vector2(0, 24)
	await frames(8)
	var d: Control = main.hud.dialogue
	for slot in [2, 0 if route == "north" else 1]:
		await tap_talk()
		check(route + "_talk_" + str(slot), d.visible and main.player.near_npc == smith)
		await finish_dialogue()
		var offered: bool = d.visible and d.choosing() and d._choice_box.get_child_count() == 3
		check(route + "_offer_" + str(slot), offered and main.player.near_npc == smith)
		if not offered:
			return
		var button: Button = d._choice_box.get_child(slot)
		d._choice_scroll.ensure_control_visible(button)
		await frames(4)
		var point := get_tree().root.get_final_transform() * (button.get_global_transform_with_canvas() * (button.size / 2.0))
		d._block_until = 0
		for down in [true, false]:
			var event := InputEventScreenTouch.new()
			event.index = 3
			event.position = point
			event.pressed = down
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await frames(2)
		await finish_dialogue()
		check(route + "_touch_" + str(slot), not d.visible and not d.choosing(), button.text)
		if slot == 2:
			check(route + "_defer", Game.state.get("forge_water", "") == "" and Game.brann_key())
	check(route + "_committed", Game.state.get("forge_water") == route and Game.brann_key())
	Game.state.erase("forge_water")
	check(route + "_reload", Game.load_game() and Game.state.get("forge_water") == route and Game.brann_key())
	await tap_talk()
	check(route + "_talk_again", d.visible)
	await finish_dialogue()
	check(route + "_no_repeat", not d.choosing() and Game.state.get("forge_water") == route
		and Game.brann() == "anvil" and Game.brann_key())
