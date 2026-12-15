extends "res://tests/wyrm_door_route_test.gd"
## An isolated victory checkpoint, then actual movement, transitions and Talk.
## Roaming enemies are excluded to isolate wayfinding, not to simulate difficulty.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("EPILOGUE_LOCALE") if OS.has_environment("EPILOGUE_LOCALE") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("left_hand", Game.lang == "en")
	Game.state["level"] = 15
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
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
	Game.Ch2.set_step("descend")
	Game.boss_defeated("ancientwyrm")
	main.start_world()
	await frames(9)
	var start := Vector2(617, 929) if Game.lang == "fa" else Vector2(782, 963)
	main.goto_map("wyrmhollow", start)
	await clear_roamers()
	await verify_return()

func verify_return() -> void:
	var p: Node = main.player
	check("wyrm_epilogue_victory_points_to_zal", Game.Ch2.step() == "slain" and Game.Gear.has_relic("vengeance")
		and Game.quest_target().get("map") == "village")
	for leg in [["wyrmhollow", "sanctum"], ["sanctum", "peaks"], ["peaks", "forest"], ["forest", "village"]]:
		var start: Vector2 = p.global_position
		var point := Game.compass_point(leg[0])
		check("wyrm_epilogue_target_" + leg[0], point.get("to") == leg[1])
		var damage_before: float = p.damage_taken
		var trip := await follow_return(leg[0])
		await frames(55)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		check("wyrm_epilogue_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		if not arrived:
			done()
			return
		check("wyrm_epilogue_safe_" + leg[0], trip[1] == 0 and trip[2] == 0 and p.damage_taken == damage_before, [trip, p.damage_taken - damage_before])
		await clear_roamers()
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var found := false
	for i in 550:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "elder":
			found = true
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("wyrm_epilogue_compass_reaches_zal", found, p.global_position)
	if not found:
		done()
		return
	var purse := int(Game.state["gold"])
	check("wyrm_epilogue_zal_dialogue_uses_touch", await tap_sorush())
	await finish_dialogue()
	await frames(35)
	var end = main.hud.ending
	check("wyrm_epilogue_plays_chapter_two_card", Game.Ch2.step() == "done" and end.visible and end.chapter == 2
		and end.title_l.text == Game.Ch2.line("end_title") and get_tree().paused)
	if end.visible:
		var button: Control = end.go_btn
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_transform_with_canvas() * (button.size / 2.0)
		click.pressed = true
		get_viewport().push_input(click, true)
		await frames(2)
		var release := click.duplicate() as InputEventMouseButton
		release.pressed = false
		get_viewport().push_input(release, true)
	await frames(3)
	check("wyrm_epilogue_dismissal_resumes_play", not get_tree().paused and not end.visible)
	var balance := int(Game.state["gold"])
	check("wyrm_epilogue_zal_can_be_spoken_to_again", await tap_sorush())
	await finish_dialogue()
	await frames(32)
	check("wyrm_epilogue_no_duplicate_ending_or_payout", not end.visible and Game.Ch2.step() == "done"
		and balance == int(Game.state["gold"]), [purse, balance, Game.state["gold"]])
	check("wyrm_epilogue_reload_keeps_chapter_done", Game.load_game() and Game.Ch2.step() == "done"
		and Game.Gear.has_relic("vengeance") and Game.objective() != Game.Ch2.line("o_slain"),
		[Game.Ch2.step(), Game.objective()])
	await frames(90)
	done()

func follow_return(map_key: String) -> Array:
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var p: Node = main.player
	var ice := 0
	var lava := 0
	var last: Vector2 = p.global_position
	for i in 1400:
		if main.switching or main.world.key != map_key or p.dead:
			break
		last = p.global_position
		p.joy = Vector2.from_angle(arrow.rotation)
		if main.world.on_ice(p.body_rect()):
			ice += 1
		for h in main.world.hazards:
			if h["type"] == "lava" and h["rect"].intersects(p.body_rect()):
				lava += 1
				break
		await frames(1)
	p.joy = Vector2.ZERO
	return [last, ice, lava]
