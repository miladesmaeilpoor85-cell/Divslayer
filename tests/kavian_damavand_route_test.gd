extends "res://tests/wyrm_epilogue_route_test.gd"
## Start beside Zal after the second chapter's ending; drive the actual
## first dialogue with Kavian and all overland transitions.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("KAVIAN_LOCALE") if OS.has_environment("KAVIAN_LOCALE") else "fa")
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
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true, "ancientwyrm": true}
	Game.Ch2.set_step("done")
	main.start_world()
	await frames(9)
	main.goto_map("village", Vector2(492, 349) if Game.lang == "fa" else Vector2(482, 320))
	await clear_roamers()
	await verify_kavian()

func verify_kavian() -> void:
	var p: Node = main.player
	check("kavian_opening_objective_and_road_gate_agree", Game.Ch3.open() and Game.Ch3.step() == ""
		and Game.objective() == Game.Ch3.line("o_kaveh") and Game.Ch3.has_news("smith")
		and not Game.Ch3.exit_block("damavand").is_empty())
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var found := false
	for i in 550:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "smith":
			found = true
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("kavian_reached_from_zal_by_compass", found, p.global_position)
	if not found:
		done()
		return
	var before := [Game.state["gold"], Game.state["weapon"], Game.state["armor"]]
	check("kavian_dialogue_opens_via_real_touch", await tap_sorush())
	check("kavian_road_stays_closed_until_dialogue_finishes", not Game.Ch3.road_open())
	await finish_dialogue()
	check("kavian_dialogue_unlocks_road_to_damavand", Game.Ch3.step() == "jewels" and Game.Ch3.road_open()
		and Game.Ch3.jewels_have() == 0 and Game.Ch3.next_jewel() == "kondrow"
		and Game.objective().begins_with(Game.Ch3.fmt("o_jewels", [0])))
	check("kavian_no_forge_purchase_or_resource_charge", before == [Game.state["gold"], Game.state["weapon"], Game.state["armor"]])
	check("kavian_new_chapter_state_survives_reload", Game.load_game() and Game.Ch3.road_open() and Game.Ch3.step() == "jewels")
	for leg in [["village", "forest"], ["forest", "peaks"], ["peaks", "damavand"]]:
		var start: Vector2 = p.global_position
		var point := Game.compass_point(leg[0])
		check("kavian_compass_destination_" + leg[0], point.get("to") == leg[1])
		var damage_before: float = p.damage_taken
		var trip := await follow_return(leg[0])
		await frames(55)
		var arrived: bool = main.world.key == leg[1] and not p.dead
		check("kavian_exit_" + leg[0], arrived, [start, trip, main.world.key, p.global_position])
		if not arrived:
			done()
			return
		check("kavian_safe_" + leg[0], trip[1] == 0 and trip[2] == 0 and p.damage_taken == damage_before, [trip, p.damage_taken - damage_before])
		if leg[1] != "damavand":
			await clear_roamers()
	check("kavian_damavand_arrival_targets_kondrow_not_zahhak", Game.Ch3.next_jewel() == "kondrow"
		and Game.compass_point("damavand").get("kind") == "boss" and not Game.Ch3.gate_open())
	done()
