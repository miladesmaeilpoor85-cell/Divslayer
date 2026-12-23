extends "res://tests/crypt_gallery_independent_qa.gd"

func follow(id:String,to_exit:bool)->Dictionary:
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	var slides:=0
	var steps:=0
	for i in 2000:
		if main.switching or main.world.key != HALL:break
		if not to_exit and is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")==id:break
		if main.player.get_slide_collision_count()>0:slides+=1
		main.player.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
		steps+=1
	main.player.joy=Vector2.ZERO
	await frames(48)
	return {"steps":steps,"slides":slides,"feet":main.player.global_position,"map":main.world.key}

func run(m:Node)->void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	Game.elder_lines()
	Game.quest_point_interact("forest","forest_banner")
	Game.quest_point_interact("forest","forest_wagon")
	check("entered",await real_hall_entry())
	await frames(35)
	var tablet:=await follow("tablet",false)
	check("compass_to_tablet",is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="tablet" and tablet["slides"]==0,tablet)
	# Solved flag is seeded only to exercise long compass routes independently.
	Game.shrine(HALL)["door"]=true
	check("seeded_solved_enter",await real_hall_entry())
	await frames(35)
	var altar:=await follow("altar",false)
	check("compass_to_altar",is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="altar" and altar["slides"]==0,altar)
	if is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="altar":
		await tap("talk")
		await frames(35)
		var exit:=await follow("",true)
		check("compass_return_exit",main.world.key=="dungeon" and exit["slides"]==0,exit)
	check("all_expected_checks",results.size()==5)
	printerr("GALLERY_COMPASS_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
