extends Node
## Follow the on-character arrow from the real Forest entrance; isolate lava
## from enemy attacks without moving the spawn or granting any immunity.

const Compass = preload("res://scripts/fx/compass.gd")
var main: Node
var failures := 0

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "active")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true}
	main.start_world()
	await frames(9)
	for locale in ["fa", "en"]:
		Game.set_lang(locale)
		main.goto_map("forest", Vector2(1030, 445))
		main.player.revive()
		await frames(45)
		main.player.joy = Vector2.RIGHT
		for i in 75:
			if main.switching or main.world.key != "forest":
				break
			await frames(1)
		main.player.joy = Vector2.ZERO
		await frames(45)
		if main.world.key != "peaks":
			print("FAIL arrival ", main.world.key); get_tree().quit(1); return
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.world == main.world:
				e.queue_free()
		await frames(3)
		var hp: float = Game.hp
		var arrival: Vector2 = main.player.global_position
		var lowest: float = hp
		var danger := 0
		var compass: Node2D = main.world.fx.overlay.get_node("Compass")
		check("west_exit_remains_the_map_destination_" + locale, Game.compass_point("peaks").get("to") == "shadowfen"
			and Game.compass_point("peaks").get("pos") == Vector2(10, 660), arrival)
		for i in 340:
			if main.switching or main.world.key != "peaks":
				break
			main.player.joy = Vector2.from_angle(compass.rotation)
			for h in main.world.hazards:
				if h["rect"].intersects(main.player.body_rect()):
					danger += 1
			lowest = minf(lowest, Game.hp)
			await frames(1)
		main.player.joy = Vector2.ZERO
		await frames(55)
		check("walking_with_compass_reaches_west_exit_" + locale, main.world.key == "shadowfen", main.world.key)
		check("compass_does_not_route_the_hero_across_lava_" + locale, danger == 0 and is_equal_approx(hp, lowest), [danger, hp - lowest])
	var west := {"pos": Vector2(10, 660), "to": "shadowfen"}
	check("near_the_west_door_the_arrow_points_at_the_door", Compass.guidance_position("peaks", Vector2(73, 666), west) == west["pos"])
	var shrine := {"pos": Vector2(110, 288), "to": "shrine_fuse"}
	check("an_unrelated_destination_keeps_its_bearing", Compass.guidance_position("peaks", Vector2(573, 890), shrine) == shrine["pos"])
	get_tree().quit(1 if failures else 0)
