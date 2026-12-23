extends "res://tests/caravan_relay_test.gd"
## Native local Four Callings route. Only fixture setup writes the old Toll record.
func rw() -> Node:
	return main.world.roadward

func real_button(id: String) -> bool:
	var pad: Control=main.hud.pad
	if not pad.buttons().has(id):
		return false
	var pos: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8
		ev.position=pos
		ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	return true

func counsel(index: int) -> bool:
	if not await open_talk("roadward_console"):
		return false
	if not await press_choice(index):
		return false
	await frames(8)
	return not main.hud.dialogue.visible and not get_tree().paused

func travel(ps: Array, tag: String) -> bool:
	for p in ps:
		if not await touch_move(p):
			check("route_blocked_"+tag,false,[p,main.player.global_position])
			return false
	return true

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	main.goto_map("camp",Vector2(100,74))
	await frames(12)
	check("pre_toll_no_rite",not is_instance_valid(main.world.roadward) and not Game.quest_point_available("camp","roadward_console"))
	for cls in ["warrior","mage","rogue","paladin"]:
		await native_case(cls)
	await fallback_case()
	print("ROADWARD_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func native_case(cls: String) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	Game.state["toll"]={"st":"done","how":"dragon","ledger":true,"truce":false,"fight_started":false}
	Game.state["gold"]=70
	Game.state["map"]="camp"
	Game.state["x"]=100.0
	Game.state["y"]=74.0
	Game.save_game()
	main._on_start("",true)
	await frames(12)
	var old_toll: Dictionary=Game.toll().duplicate(true)
	var hp0:=Game.hp
	var gold0:=int(Game.state["gold"])
	var objective:=Game.quest_target()
	check("actual_rite_"+cls,is_instance_valid(rw()) and rw().scene_file_path=="res://scenes/stages/controllers/roadward.tscn" and rw().phase=="idle" and main.world.camp_foes().is_empty())
	check("distant_choice_denied_"+cls,not Game.roadward_choose(0))
	if not await travel([Vector2(600,80),Vector2(600,220)],cls+"console"):return
	check("native_choice_"+cls,await counsel(0) and rw().phase=="trial" and rw().route==cls and Game.quest_target()==objective)
	match cls:
		"warrior":
			if not await travel([Vector2(650,320),Vector2(600,440)],cls):return
			check("native_lasso_touch",await real_button("shove"))
			await frames(65)
			check("actual_ring",rw().phase=="solved",[rw().phase,rw().effigy.global_position if is_instance_valid(rw().effigy) else Vector2.ZERO])
		"mage":
			if not await travel([Vector2(730,420)],cls):return
			await frames(135)
			check("unwarded_safe_no_claim",rw().phase=="trial" and Game.hp==hp0)
			check("ward_touch",await real_button("shove"))
			await frames(145)
			check("real_bolt_ward_absorption",rw().phase=="solved" and main.player.ward_t<=0.0 and Game.hp==hp0,[rw().phase,main.player.ward_t,Game.hp])
		"rogue":
			if not await travel([Vector2(360,300)],cls):return
			check("real_sneak",await real_button("sneak") and main.player.sneaking)
			if not await travel([Vector2(210,300),Vector2(210,450)],cls):return
			check("true_cover_and_hidden",main.world.in_grass(main.player.global_position) and main.player.sneaking and not rw().effigy.alert)
			check("khadang_touch",await real_button("shove"))
			await frames(55)
			check("real_hidden_arrow_hit",rw().phase=="solved",[rw().phase,main.player.global_position])
		"paladin":
			if not await travel([Vector2(500,410),Vector2(374,500),Vector2(374,590)],cls):return
			check("fire_walk_touch",await real_button("shove") and main.player.fire_t>0.0)
			check("not_complete_before_cross",rw().phase=="trial")
			if not await travel([Vector2(535,590)],cls):return
			check("actual_full_cold_cross",rw().phase=="solved" and not main.player.statuses.has("freeze"),[rw().phase,main.player.global_position])
	check("no_damage_or_economy_before_claim_"+cls,Game.hp==hp0 and int(Game.state["gold"])==gold0 and Game.toll()==old_toll and main.world.camp_foes().is_empty())
	if rw().phase!="solved":return
	if cls=="paladin":
		if not await travel([Vector2(374,590),Vector2(374,500),Vector2(500,410)],cls+"back"):return
	elif cls=="rogue":
		if not await travel([Vector2(210,300),Vector2(360,300)],cls+"back"):return
	if not await travel([Vector2(600,220)],cls+"claim"):return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_claim_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_claim_touch",await real_button("talk") and rw().phase=="solved" and not Game.roadward_claimed() and int(Game.state["gold"])==gold0)
		check("unblock_claim_save",DirAccess.remove_absolute(tmp)==OK)
	check("native_claim_"+cls,await real_button("talk") and rw().phase=="done" and Game.roadward_claimed() and int(Game.state["gold"])==gold0+15)
	check("duplicate_denied_"+cls,Game.quest_point_interact("camp","roadward_console").is_empty() and not Game.roadward_choose(0) and int(Game.state["gold"])==gold0+15)
	check("durable_claim_"+cls,Game.load_game() and Game.roadward_claimed() and int(Game.state["gold"])==gold0+15)
	await frames(6)
	check("claimed_scene_"+cls,rw().phase=="done" and rw().get_node("ConsoleFloor").visible and Game.toll()==old_toll)

func fallback_case() -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game("paladin")
	Game.Tut.skip()
	Game.state["toll"]={"st":"done","how":"dragon","ledger":true,"truce":false,"fight_started":false}
	Game.state["gold"]=70
	Game.state["map"]="camp"
	Game.state["x"]=600.0
	Game.state["y"]=220.0
	Game.save_game()
	main._on_start("",true)
	await frames(14)
	check("actual_cancel_trial",await counsel(0) and rw().phase=="trial" and await counsel(2) and rw().phase=="idle" and not rw().on_ice(Rect2(430,560,26,34)))
	check("fallback_choice",await counsel(1) and rw().phase=="fallback" and rw().get_node("StoneWestFloor").visible and rw().get_node("StoneEastFloor").visible)
	check("distant_stone_denied",Game.quest_point_interact("camp","roadward_east").is_empty())
	if not await travel([Vector2(760,350),Vector2(950,550)],"fallback_east"):return
	check("first_native_stone",await real_button("talk") and rw().phase=="fallback" and rw()._stones==["roadward_east"])
	check("duplicate_stone_denied",not Game.quest_point_available("camp","roadward_east") and Game.quest_point_interact("camp","roadward_east").is_empty() and int(Game.state["gold"])==70)
	if not await travel([Vector2(600,570),Vector2(270,580)],"fallback_west"):return
	check("second_native_stone",await real_button("talk") and rw().phase=="solved" and int(Game.state["gold"])==70)
	if not await travel([Vector2(300,510),Vector2(600,400),Vector2(600,220)],"fallback_claim"):return
	check("fallback_equal_reward",await real_button("talk") and rw().phase=="done" and Game.roadward_claimed() and int(Game.state["gold"])==85)
	Game.start_ng()
	check("ng_retains_once_claim",Game.roadward_claimed() and not Game.roadward_open())
	Game.new_game("warrior")
	check("new_hero_no_old_claim",not Game.roadward_claimed() and not Game.state.has("roadward_claimed"))
