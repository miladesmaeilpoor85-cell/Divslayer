extends "res://tests/bosstest.gd"
## Follow the post-Akvan route from a story checkpoint, then open the vault with
## native combat and movement. Roamers are removed to isolate wayfinding.

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("MEMORY_LOCALE") if OS.has_environment("MEMORY_LOCALE") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("left_hand", Game.lang == "en")
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true}
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	Game.Ch2.take_shard("frost")
	Game.Ch2.st()["heart"] = "have"
	main.start_world()
	await frames(9)
	main.goto_map("frostvale", Vector2(990, 507) if OS.get_environment("MEMORY_WEST") == "1" else Vector2(1155, 550))
	var p: Node = main.player
	await clear_roamers()
	var from := await follow("frostvale", 820)
	await frames(55)
	check("real_west_exit_returns_to_sanctum", main.world.key == "sanctum", from)
	check("westward_route_keeps_off_frozen_lake", int(from[1]) == 0, from)
	if main.world.key != "sanctum":
		done()
		return
	await clear_roamers()
	var v: Node = main.world.vault
	var gold0 := int(Game.state["gold"])
	var greater0 := int(Game.state.get("greater", 0))
	var next = await follow("sanctum", 400, 160.0)
	check("native_compass_reaches_the_vault_approach", p.global_position.y <= 160.0 and absf(p.global_position.x - 1143.0) < 70.0, next)
	check("ice_and_chest_are_still_intact_on_arrival", not v.is_open() and v.intact().size() == 5)
	var gate: Dictionary = v.cells[3]
	var pad: Control = main.hud.pad
	var attack_button: Dictionary = pad.buttons().get("attack", {})
	var charged := 0
	if not attack_button.is_empty():
		for i in 2:
			p.facing = "up"
			touch(4, attack_button["pos"], true)
			await frames(32)
			if p.hold_attack and p.charge >= p.HEAVY_AT:
				charged += 1
			touch(4, attack_button["pos"], false)
			await frames(36)
	check("two_real_touch_holds_charge_the_weapon", charged == 2, charged)
	check("two_touch_holds_open_southern_cell", gate["hp"] <= 0.0 and Game.Ch2.st()["vault"].has("vault3"), [gate["hp"], p.global_position])
	p.joy = Vector2.UP
	for i in 150:
		if v.is_open():
			break
		await frames(1)
	p.joy = Vector2.ZERO
	check("walking_through_cell_collects_third_shard", v.is_open() and Game.Ch2.shards_have() == 3 and Game.Ch2.step() == "forge", [v.is_open(), p.global_position, Game.Ch2.step()])
	var expected_gold := int(round(150.0 * Game.gold_mul()))
	check("chest_pays_gold_and_greater_potion_once", int(Game.state["gold"]) == gold0 + expected_gold and int(Game.state["greater"]) == greater0 + 1)
	var loaded := Game.load_game()
	var spot: Vector2 = p.global_position
	main.goto_map("sanctum", spot)
	await clear_roamers()
	check("vault_cell_shard_and_open_chest_survive_reload", loaded and main.world.vault.is_open() and Game.Ch2.st()["vault"].has("vault3") and Game.Ch2.shards_have() == 3)
	check("reentry_does_not_repeat_chest_rewards", int(Game.state["gold"]) == gold0 + expected_gold and int(Game.state["greater"]) == greater0 + 1)
	check("next_story_target_is_sorush", Game.quest_target().get("map") == "sanctum" and Game.quest_target().get("kind") == "npc"
		and Game.quest_target().get("pos") == Vector2(613, 534))
	done()

func clear_roamers() -> void:
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			en.queue_free()
	await frames(48)

func follow(map_key: String, cap: int, stop_y := -1.0) -> Array:
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var p: Node = main.player
	var ice := 0
	var last: Vector2 = p.global_position
	for i in cap:
		if main.switching or main.world.key != map_key or p.dead or (stop_y >= 0.0 and p.global_position.y <= stop_y):
			break
		last = p.global_position
		p.joy = Vector2.from_angle(arrow.rotation)
		if main.world.on_ice(p.body_rect()):
			ice += 1
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(4)
	return [last, ice]

func done() -> void:
	get_tree().quit(0 if fails.is_empty() else 1)
