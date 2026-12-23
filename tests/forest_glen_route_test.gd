extends "res://tests/questpointtest.gd"
## Actual movement and ordinary phone Talk; live enemy AI remains enabled.
func walk_to(p: Vector2, key: String, limit := 500) -> bool:
	for i in limit:
		if main.world.key != key or main.switching:
			main.player.joy=Vector2.ZERO
			return false
		var d: Vector2 = p - main.player.global_position
		if d.length() < 7.0:
			main.player.joy=Vector2.ZERO
			await frames(3)
			return true
		main.player.joy=d.normalized()
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func cross_exit(d: Vector2, destination: String) -> bool:
	for i in 200:
		if main.world.key==destination:
			main.player.joy=Vector2.ZERO
			await frames(45)
			return true
		main.player.joy=d
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func talk_at(id: String) -> bool:
	var n: Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("point_id","")!=id:
		return false
	await frames(3)
	var pad: Control=main.hud.pad
	var point: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=point
		e.pressed=down
		get_viewport().push_input(e,true)
		await frames(2)
	var shown: bool=main.hud.dialogue.visible
	await finish_dialogue()
	return shown

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	check("registered_size",Game.world_graph()["forest_glen"]["w"]==2000 and Game.world_graph()["forest_glen"]["h"]==1450)
	for cls in ["warrior","mage","rogue","paladin"]:
		for north in [true,false]:
			await route(cls,north)
	for cls in ["warrior","mage","rogue","paladin"]:
		for direction in ["north","south"]:
			check("return_confirmed_"+cls+"_"+direction, results.get("real_return_core_"+cls+"_"+direction,false))
	printerr("GLEN_RESULT " + JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func route(cls: String,north: bool) -> void:
	var suffix: String = cls + ("_north" if north else "_south")
	seed(2084)
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang("fa" if north else "en")
	main.goto_map("forest",Vector2(1030,155))
	await frames(45)
	check("old_five_plus_optional_"+suffix,main.world.stats["exits"]==6 and Game.glen_stage()=="" and Game.quest_step("q1")=="")
	var entered:=await cross_exit(Vector2.RIGHT,"forest_glen")
	check("real_entry_"+suffix,entered and main.world.size==Vector2(2000,1450))
	if not entered:return
	check("live_mob_population_"+suffix,main.world.stats["enemies"]==5)
	check("ground_size_"+suffix,main.world.get_node("Ground").texture.get_size()==Vector2(2000,1450))
	check("unearned_refuge_locked_"+suffix,Game.quest_point_interact("forest_glen","glen_refuge").is_empty())
	var reached:=await walk_to(Vector2(350,735),"forest_glen")
	check("fork_reached_"+suffix,reached and await talk_at("glen_fork"))
	check("choose_two_"+suffix,Game.glen_stage()=="choose" and Game.quest_point_available("forest_glen","glen_north") and Game.quest_point_available("forest_glen","glen_south"))
	var way: Array=[Vector2(420,450),Vector2(650,300),Vector2(1040,270)] if north else [Vector2(420,1000),Vector2(650,1160),Vector2(1050,1210)]
	for p in way:
		if not await walk_to(p,"forest_glen"):
			check("route_stalled_"+suffix,false,main.player.global_position)
			return
	check("branch_interaction_"+suffix,await talk_at("glen_north" if north else "glen_south"))
	var branch: String="north" if north else "south"
	check("branch_persists_"+suffix,Game.glen_stage()==branch and Game.load_game() and Game.glen_stage()==branch and not Game.quest_point_available("forest_glen","glen_south" if north else "glen_north"))
	way=[Vector2(1450,300),Vector2(1650,560),Vector2(1740,735)] if north else [Vector2(1450,1150),Vector2(1650,890),Vector2(1740,735)]
	for p in way:
		if not await walk_to(p,"forest_glen"):
			check("refuge_stalled_"+suffix,false,main.player.global_position)
			return
	var old_gold:=int(Game.state["gold"])
	var old_potions:=int(Game.state["potions"])
	check("real_refuge_talk_"+suffix,await talk_at("glen_refuge"))
	check("choice_reward_once_"+suffix,Game.glen_stage()=="done" and Game.state.get("glen_route")==branch and int(Game.state["gold"])==old_gold+(0 if north else 10) and int(Game.state["potions"])==old_potions+(1 if north else 0) and Game.quest_point_interact("forest_glen","glen_refuge").is_empty())
	check("saved_reward_"+suffix,Game.load_game() and Game.glen_stage()=="done" and Game.state.get("glen_route")==branch and int(Game.state["gold"])==old_gold+(0 if north else 10) and int(Game.state["potions"])==old_potions+(1 if north else 0) and Game.quest_point_interact("forest_glen","glen_refuge").is_empty())
	for p in [Vector2(1500,725),Vector2(1250,725),Vector2(980,725),Vector2(700,725),Vector2(350,725),Vector2(56,725)]:
		if not await walk_to(p,"forest_glen"):
			check("return_stalled_"+suffix,false,main.player.global_position)
			return
	check("live_return_survived_"+suffix,Game.hp>0.0,Game.hp)
	check("real_return_core_"+suffix,await cross_exit(Vector2.LEFT,"forest") and Game.glen_stage()=="done" and Game.quest_step("q1")=="")
