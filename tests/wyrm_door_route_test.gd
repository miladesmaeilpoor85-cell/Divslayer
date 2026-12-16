extends "res://tests/bosstest.gd"
## Post-vault checkpoint through native Talk and the northern Sanctum exit.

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
	Game.Ch2.take_shard("memory")
	Game.Ch2.st()["vault"] = ["vault3"]
	Game.Ch2.st()["vault_open"] = true
	main.start_world()
	await frames(9)
	main.goto_map("sanctum", Vector2(662, 95))
	await clear_roamers()
	var p: Node = main.player
	check("wyrm_door_is_locked_with_untendered_shards", not Game.Ch2.door_open() and Game.Ch2.step() == "forge")
	var blocked := [0]
	main.world.message.connect(func(_value: String): blocked[0] += 1)
	p.joy = Vector2.UP
	await frames(36)
	p.joy = Vector2.ZERO
	check("real_exit_rejects_hero_before_sorush", main.world.key == "sanctum" and not main.switching and blocked[0] > 0, blocked[0])
	main.goto_map("sanctum", Vector2(1141, 96) if OS.get_environment("WYRM_ALT") != "1" else Vector2(1127, 99))
	await clear_roamers()
	var native_nav := await to_sorush(p)
	check("following_compass_reaches_sorush_from_vault", native_nav, p.global_position)
	if not native_nav:
		done()
		return
	var before := [Game.state["weapon"], Game.state["armor"], Game.state["gold"]]
	check("sorush_dialog_opens_from_touch", await tap_sorush())
	await finish_dialogue()
	check("sorush_makes_key_with_no_gear_or_gold_charge", Game.Ch2.door_open() and Game.Ch2.step() == "descend"
		and Game.Ch2.st()["heart"] == "have" and before == [Game.state["weapon"], Game.state["armor"], Game.state["gold"]])
	check("opened_door_survives_reload", Game.load_game() and Game.Ch2.door_open() and Game.Ch2.step() == "descend")
	await frames(30)
	var map_mark := Game.compass_point("sanctum")
	check("map_keeps_marking_the_original_north_door", map_mark.get("to") == "wyrmhollow" and map_mark.get("pos") == Vector2(660, 8))
	var route := await follow("sanctum", 720)
	await frames(55)
	check("native_north_door_enters_ancient_wyrm_region", main.world.key == "wyrmhollow", [main.world.key, route])
	check("the_route_to_the_door_does_not_cross_map_ice", int(route[1]) == 0, route)
	done()

func to_sorush(p: Node) -> bool:
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	for i in 560:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "keeper":
			p.joy = Vector2.ZERO
			return true
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	return false

func tap_sorush() -> bool:
	var button: Dictionary = main.hud.pad.buttons().get("talk", {})
	if button.is_empty():
		return false
	touch(4, button["pos"], true)
	await frames(1)
	touch(4, button["pos"], false)
	await frames(2)
	return main.hud.dialogue.visible

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	for i in 12:
		if not d.visible:
			break
		d.skip_typing()
		d._block_until = 0
		d.advance()
	await frames(2)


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
