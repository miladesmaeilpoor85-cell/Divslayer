extends "res://tests/questpointtest.gd"
## Playable Forest choice: actual phone Talk and movement over authored geometry.
## Removes ordinary foes *after* verifying story spawn population to isolate wayfinding,
## not to claim live combat balance. Ash-wheel ambush and existing gates remain active.

const WAGON := Vector2(760,560)
const BANNER := Vector2(420,250)
const STONE := Vector2(950,730)

func tap_talk() -> void:
	var pad: Control=main.hud.pad
	var point: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index=5
		e.position=point
		e.pressed=down
		get_viewport().push_input(e,true)
		await frames(2)

func walk_to(target: Vector2, limit := 400) -> bool:
	for i in limit:
		if main.switching or main.world.key != "forest":
			break
		var offset: Vector2 = target - main.player.global_position
		if offset.length() <= 5.0:
			main.player.joy=Vector2.ZERO
			await frames(3)
			return true
		main.player.joy=offset.normalized()
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func toward_compass(target_id: String) -> bool:
	var compass: Node2D=main.world.fx.overlay.get_node("Compass")
	for i in 445:
		if main.switching or main.world.key!="forest":
			break
		var n: Node=main.player.near_npc
		if is_instance_valid(n) and n.get_meta("point_id","")==target_id:
			main.player.joy=Vector2.ZERO
			await frames(3)
			return true
		main.player.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	for cls in ["warrior","mage","rogue","paladin"]:
		for banner_route in [false,true]:
			await _route(cls,banner_route)
	get_tree().quit(0 if fails.is_empty() else 1)

func _route(cls: String,banner_route: bool) -> void:
	var key: String = cls + ("_banner" if banner_route else "_stone")
	seed(2084)
	Game.new_game(cls)
	Game.Tut.skip()
	# Exercise the ordinary Zal quest start. Stage at the caravan approach;
	# the west-road entry and first compass are isolated in forest_wagon_compass_test.
	Game.elder_lines()
	main.player.revive()
	Game.set_lang("fa" if banner_route else "en")
	Game.set_setting("left_hand",banner_route)
	get_tree().root.size=Vector2i(854,400) if banner_route else Vector2i(1280,576)
	main.goto_map("forest",Vector2(740,580))
	await frames(45)
	var boars := 0
	var sorcerers := 0
	# The forest expansion moved the wraith to the far southeast. Check
	# the actual authored body-foot location and clearance, not the old
	# hand-entered coordinates from the smaller map.
	var right_home := false
	var authored: Array = main.world.data.get("enemySpawns", []).filter(func(s): return str(s.get("type", "")) == "wraith")
	var expected_home := Vector2.INF
	if authored.size() == 1:
		var def: Dictionary = Game.enemy_def("wraith")
		var raw := Vector2(float(authored[0]["x"]), float(authored[0]["y"]))
		if raw == Vector2(1050, 790):
			expected_home = raw + Vector2(float(def.get("w", 24)) * 0.5, float(def.get("h", 24)))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world:
			boars += int(e.type=="slime")
			sorcerers += int(e.type=="wraith")
			if e.type == "wraith":
				var collision_height: float = minf(e.box.y, 18.0)
				var spawn_body := Rect2(e.home - Vector2(e.box.x * 0.5, collision_height), Vector2(e.box.x, collision_height))
				right_home = e.home == expected_home and Rect2(Vector2.ZERO, main.world.size).encloses(spawn_body) and not main.world.wall_hit(spawn_body)
				if not right_home:
					print("SORCERER_HOME expected=", expected_home, " actual=", e.home, " body=", spawn_body)
			e.queue_free()
	await frames(5)
	check("story_population_" + key,boars==5 and sorcerers==1 and right_home,[boars,sorcerers,right_home])
	check("grass_banner_" + key,main.world.in_grass(Vector2(395,248)))
	check("first_suggestion_is_caravan_" + key,Game.compass_point("forest").get("pos")==WAGON)
	await tap_talk()
	check("real_caravan_talk_" + key,main.hud.dialogue.visible)
	await finish_dialogue()
	await frames(24)
	check("choice_not_yet_open_" + key,Game.quest_collection("q1","forest_clues")==["wagon"] and not Game.q1_crypt_open())
	check("both_alternatives_available_" + key,Game.quest_point_available("forest","forest_banner") and Game.quest_point_available("forest","forest_stone"))
	check("nearby_stone_suggested_" + key,Game.compass_point("forest").get("pos")==STONE)
	var hp: float=Game.hp
	var reached:bool
	if banner_route:
		reached=true
		for point in [Vector2(700,500),Vector2(560,500),Vector2(560,300),Vector2(445,250)]:
			if not await walk_to(point):
				reached=false
				break
		await frames(24)
		check("banner_suggestion_takes_over_" + key,Game.compass_point("forest").get("pos")==BANNER)
	else:
		reached=await toward_compass("forest_stone")
	var expected: String="forest_banner" if banner_route else "forest_stone"
	var target:Node=main.player.near_npc
	check("chosen_route_reaches_clue_" + key,reached and is_instance_valid(target) and target.get_meta("point_id","")==expected,[main.player.global_position,main.world.key])
	check("route_avoids_ambush_injury_" + key,is_equal_approx(hp,Game.hp),[hp,Game.hp])
	if is_instance_valid(target) and target.get_meta("point_id","")==expected:
		await tap_talk()
		await finish_dialogue()
		await frames(5)
	check("either_choice_opens_north_gate_" + key,Game.q1_crypt_open() and Game.quest_collection("q1","forest_clues").size()==2 and Game.compass_point("forest").get("pos")==Vector2(560,10))
