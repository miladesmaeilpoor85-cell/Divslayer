extends "res://tests/bosstest.gd"
## Follow the quest arrow from the real east Sanctum exit to Akvan's engagement.
## By default isolate navigation from regular enemies; VALE_OPEN=1 keeps them.
const Compass = preload("res://scripts/fx/compass.gd")

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("VALE_LOCALE") if OS.get_environment("VALE_LOCALE") != "" else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("music", false)
	Game.set_setting("sound", false)
	Game.state["level"] = 12
	Game.state["weapon"] = 4
	Game.state["armor"] = 2
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true}
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	main.start_world()
	await frames(9)
	main.goto_map("sanctum", Vector2(1020, 520))
	await frames(36)
	var p: Node = main.player
	p.joy = Vector2.RIGHT
	for i in 200:
		if main.switching or main.world.key != "sanctum":
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(40)
	check("native_east_link", main.world.key == "frostvale", [main.world.key, p.global_position])
	if main.world.key != "frostvale":
		get_tree().quit(1)
		return
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "glaciertitan":
				b = en
			elif OS.get_environment("VALE_OPEN") != "1":
				en.queue_free()
	await frames(40)
	if not is_instance_valid(b):
		get_tree().quit(1)
		return
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var target := Game.compass_point("frostvale")
	var authored: Vector2 = Game.Ch2.target()["pos"]
	check("map_target_still_marks_akvans_spawn", target.get("pos") == authored and target.get("kind") == "boss")
	var alternative := {"pos": Vector2(296, 862), "kind": "npc"}
	var returning := {"pos": Vector2(10, 540), "kind": "exit", "to": "sanctum"}
	check("hom_and_the_west_exit_keep_their_normal_bearings",
		Compass.guidance_position("frostvale", p.global_position, alternative) == alternative["pos"]
		and Compass.guidance_position("frostvale", p.global_position, returning) == returning["pos"])
	var ice := 0
	var visible_detour_frames := 0
	var last: Vector2 = p.global_position
	for i in 800:
		if b.engaged or p.dead:
			break
		last = p.global_position
		p.joy = Vector2.from_angle(arrow.rotation)
		if main.world.on_ice(p.body_rect()):
			ice += 1
		if arrow.visible and Compass.guidance_position("frostvale", last, target) != authored:
			visible_detour_frames += 1
		await frames(1)
	p.joy = Vector2.ZERO
	check("following_compass_reaches_akvan", b.engaged and not p.dead, [last, b.global_position, "ice frames", ice, "hp", Game.hp, "moves", b.moves])
	check("the_north_bank_guidance_is_visible_before_engagement", visible_detour_frames > 0, visible_detour_frames)
	check("following_the_bank_does_not_cross_ice", ice == 0, ice)
	get_tree().quit(0 if fails.is_empty() else 1)
