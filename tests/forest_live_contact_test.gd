extends "res://tests/forest_wagon_compass_test.gd"
## Follow the live compass without attacking; at the wagon wait for a named hit.

func run(m: Node) -> void:
	main = m
	var en := Game.has_arg("--en")
	get_tree().root.size = Vector2i(1280, 576) if en else Vector2i(854, 400)
	for hero in ["warrior", "rogue", "mage", "paladin"]:
		await follow_trail(hero, en)
		main.world.queue_free()
		main.hud.queue_free()
		main.world = null
		main.player = null
		main.hud = null
		await frames(4)
	print("FOREST_LIVE_CONTACT_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func follow_trail(hero: String, en: bool) -> void:
	Game.new_game(hero)
	seed(42)
	Game.Tut.skip()
	Game.set_lang("en" if en else "fa")
	Game.set_setting("left_hand", en)
	Game.set_setting("compass", 1)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(44)
	main.player.global_position = npc("elder").global_position + Vector2(0, 24)
	await frames(6)
	await tap_talk()
	await finish_dialogue()
	main.player.global_position = Vector2(806, 334)
	await frames(5)
	await walk_out("village", Vector2.RIGHT, 125)
	await frames(8)
	check(hero + "_live_forest", main.world.key == "forest" and Game.quest_step("q1") == "forest_clues"
		and get_tree().get_nodes_in_group("enemies").any(func(e): return e.world == main.world and not e.dead))
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	var p: Node = main.player
	var hp := float(Game.hp)
	for i in 445:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id", "") == "forest_wagon":
			break
		p.joy = Vector2.from_angle(compass.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check(hero + "_reaches_wagon", is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id", "") == "forest_wagon", p.global_position)
	check(hero + "_unhurt", is_equal_approx(hp, Game.hp), [hp, Game.hp])
	hp = Game.hp
	for i in 480:
		await frames(1)
		if Game.hp < hp:
			break
	var labels: Array[String] = []
	for child in main.world.fx.texts.get_children():
		if child.get_script() == preload("res://scripts/float_text.gd"):
			labels.append(child.get_child(0).text)
	check(hero + "_idle_named_hit", Game.hp < hp and labels.any(func(s):
		return Game.t("Boar", "گراز") in s or Game.t("Sorcerer", "جادوگر") in s), [hp, Game.hp, labels])
