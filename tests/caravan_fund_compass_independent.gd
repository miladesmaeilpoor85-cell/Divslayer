extends "res://tests/caravan_fund_independent_qa.gd"

func follow(id:String,to_exit:=false)->Dictionary:
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	var slides:=0
	var steps:=0
	for i in 1500:
		if main.switching or main.world.key != MARKET:break
		if not to_exit and is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")==id:break
		if main.player.get_slide_collision_count()>0:slides+=1
		main.player.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
		steps+=1
	main.player.joy=Vector2.ZERO
	await frames(48 if to_exit else 4)
	return {"steps":steps,"slides":slides,"feet":main.player.global_position,"map":main.world.key}

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	for option in [0,1]:
		await compass_route(option)
	printerr("CARAVAN_COMPASS_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func compass_route(option:int)->void:
	Game.new_game("warrior")
	Game.Tut.skip()
	main.player.revive()
	Game.elder_lines()
	var first:String="merchant" if option==0 else "porter"
	var second:String="porter" if option==0 else "merchant"
	var branch:String="provisions" if option==0 else "contract"
	check("entry_"+branch,await enter())
	if main.world.key!=MARKET:return
	var pos:=Vector2(340,395) if option==0 else Vector2(1160,395)
	if not await walk([Vector2(740,395),pos],"first_walk_"+branch):return
	check("first_read_"+branch,await read("caravan_"+first) and heard().size()==1)
	await frames(30)
	var r:=await follow("caravan_"+second)
	check("compass_second_"+branch,is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="caravan_"+second,r)
	if not await read("caravan_"+second):return
	await frames(30)
	r=await follow("caravan_steward")
	check("compass_steward_"+branch,is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="caravan_steward",r)
	if not await open_talk("caravan_steward"):return
	if not await press_choice(option):return
	await frames(30)
	r=await follow("caravan_"+branch)
	check("compass_site_"+branch,is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="caravan_"+branch,r)
	if not await read("caravan_"+branch):return
	await frames(30)
	r=await follow("",true)
	check("compass_exit_"+branch,main.world.key=="village",r)
