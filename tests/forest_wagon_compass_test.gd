extends "res://tests/questpointtest.gd"
## Real Zal and both world exits; only unrelated Forest roamers are removed.
const WAGON:=Vector2(760,560)

func tap_talk()->void:
	var pad:Control=main.hud.pad
	var point:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=point
		e.pressed=down
		get_viewport().push_input(e,true)
		await frames(2)

func walk_out(map_key:String,dir:Vector2,limit:int)->void:
	for i in limit:
		if main.switching or main.world.key!=map_key:break
		main.player.joy=dir
		await frames(1)
	main.player.joy=Vector2.ZERO
	await frames(55)

func run(m:Node)->void:
	main=m
	var en:=Game.has_arg("--en")
	get_tree().root.size=Vector2i(1280,576) if en else Vector2i(854,400)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("en" if en else "fa")
	Game.set_setting("left_hand",en)
	Game.set_setting("compass",1)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	main.start_world()
	await frames(44)
	var zal:=npc("elder")
	check("found_actual_zal",is_instance_valid(zal))
	if not is_instance_valid(zal):get_tree().quit(2);return
	main.player.global_position=zal.global_position+Vector2(0,24)
	await frames(6)
	await tap_talk()
	check("real_talk_opens_zal",main.hud.dialogue.visible)
	await finish_dialogue()
	check("zal_sets_first_stage",Game.quest_step("q1")=="forest_clues" and Game.quest_collection("q1","forest_clues").is_empty())
	# Stage only the beginning of the village road, before its real door.
	main.player.global_position=Vector2(806,334)
	await frames(5)
	await walk_out("village",Vector2.RIGHT,125)
	check("actual_east_exit_delivers_authored_forest_feet",main.world.key=="forest" and main.player.global_position.distance_to(Vector2(53,334))<1.,[main.world.key,main.player.global_position])
	if main.world.key!="forest":get_tree().quit(2);return
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world:e.queue_free()
	await frames(8)
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	var shrine:=Rect2()
	for e in get_tree().get_nodes_in_group("exits"):
		if e.get_parent()==main.world and e.get_meta("to","")=="shrine_embers":shrine=e.get_meta("rect")
	check("preserves_actual_map_pin_and_optional_door",Game.compass_point("forest").get("pos")==WAGON and shrine.has_area())
	check("initial_compass_is_visible",compass.visible)
	var hp:=float(Game.hp)
	var overlap:=0
	var last:=Vector2.ZERO
	var trace:Array[Vector2]=[]
	for i in 445:
		if main.switching or main.world.key!="forest":break
		var p:Node=main.player
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="forest_wagon":break
		p.joy=Vector2.from_angle(compass.rotation)
		if shrine.intersects(p.body_rect()):overlap+=1
		last=p.global_position
		if i%45==0:trace.append(last.round())
		await frames(1)
	main.player.joy=Vector2.ZERO
	await frames(49)
	check("first_clue_arrow_does_not_enter_optional_shrine",main.world.key=="forest" and overlap==0,[main.world.key,overlap,last.round(),trace])
	var at_wagon:bool=main.world.key=="forest" and is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="forest_wagon"
	check("reaches_actual_wagon_without_damage",at_wagon and is_equal_approx(hp,Game.hp),[main.world.key,last.round(),hp,Game.hp])
	if at_wagon:
		await tap_talk()
		check("phone_talk_opens_real_wagon",main.hud.dialogue.visible)
		await finish_dialogue()
		check("first_clue_once_and_crypt_sealed",Game.quest_collection("q1","forest_clues")==["wagon"] and not Game.q1_crypt_open())
		await frames(24)
		check("both_trails_at_wagon",compass.point.get("pos")==Vector2(950,730) and compass.point.get("alternate")==Vector2(420,250),compass.point)
		for i in 210:
			var p:Node=main.player
			if is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="forest_stone":break
			p.joy=Vector2.from_angle(compass.rotation)
			await frames(1)
		main.player.joy=Vector2.ZERO
		await frames(4)
		var near:Node=main.player.near_npc
		check("walk_to_ash_stone",is_instance_valid(near) and near.get_meta("point_id","")=="forest_stone",main.player.global_position)
		if is_instance_valid(near):
			await tap_talk()
			await finish_dialogue()
			await frames(24)
			check("stone_replaces_fork_with_gate",Game.q1_crypt_open() and compass.point.get("exit",false) and not compass.point.has("alternate"))
	if main.world.key!="forest":
		main.goto_map("forest",Vector2(330,459))
	else:
		main.player.global_position=Vector2(330,459)
	await frames(45)
	await walk_out("forest",Vector2.UP,85)
	check("intentional_optional_shrine_entry_still_available",main.world.key=="shrine_embers")
	get_tree().quit(0 if fails.is_empty() else 1)
