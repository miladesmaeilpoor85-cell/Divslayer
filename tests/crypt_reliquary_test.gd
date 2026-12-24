extends "res://tests/roadward_test.gd"
## Runs in disposable profile. Physical forest gate, actual touch travel,
## resolved charged Attack or quiet latch, interior cache, save rollback.
func relic() -> Node:
	return main.world.reliquary

func clear_doors() -> bool:
	return relic().opened and not main.world.wall_rects.has(relic().EAST) and not main.world.wall_rects.has(relic().SOUTH) and relic().get_node("EastPanel/CollisionShape2D").disabled and relic().get_node("SouthPanel/CollisionShape2D").disabled

func charge_touch() -> bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has("attack"):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["attack"]["pos"]
	var ev:=InputEventScreenTouch.new()
	ev.index=8
	ev.position=pos
	ev.pressed=true
	get_viewport().push_input(ev,true)
	await frames(36)
	ev=InputEventScreenTouch.new()
	ev.index=8
	ev.position=pos
	get_viewport().push_input(ev,true)
	await frames(36)
	return true

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	main.goto_map("dungeon",Vector2(60,76))
	await frames(8)
	check("q1_gate_absent",not is_instance_valid(main.world.reliquary))
	for cls in ["warrior","mage","rogue","paladin"]:
		await native_relic_case(cls)
	await legacy_positions()
	print("RELIQUARY_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func native_relic_case(cls: String) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	seed(11495)
	Game.set_q(1,"active")
	Game.set_quest_step("q1","crypt_entry")
	Game.state["gold"]=70
	Game.state["map"]="forest"
	Game.state["x"]=560.0
	Game.state["y"]=127.0
	Game.save_game()
	main._on_start("",true)
	await frames(45)
	check("real_forest_entry_"+cls,await touch_move(Vector2(560,-30),"dungeon"))
	await frames(12)
	if main.world.key!="dungeon":return
	check("real_locked_geometry_"+cls,is_instance_valid(relic()) and relic().scene_file_path=="res://scenes/stages/controllers/crypt_reliquary.tscn" and not relic().opened and main.world.wall_rects.has(relic().EAST) and main.world.wall_rects.has(relic().SOUTH) and is_instance_valid(relic().guardian) and relic().guardian.reliquary_guardian and relic().guardian.global_position.distance_to(Vector2(290,170))<5.0)
	var original_q:=Game.quest_step("q1")
	var initial_gold:=int(Game.state["gold"])
	var hp0:=Game.hp
	check("distant_latch_"+cls,Game.quest_point_interact("dungeon","reliquary_latch").is_empty())
	check("distant_cache_"+cls,Game.quest_point_interact("dungeon","reliquary_chest").is_empty())
	# Long western lane is clear of known ordinary crypt enemies and old
	# shrine gate. No removals or forced invulnerability for the quiet route.
	check("native_sneak_"+cls,await real_button("sneak") and main.player.sneaking)
	if not await travel([Vector2(25,764),Vector2(25,166),Vector2(60,166)],cls+"west"):return
	if cls=="warrior":
		# Heavy hits auto-aim at a nearby hostile actor, so first isolate and
		# clear the actual guardian using a real Lasso and native attacks.
		if not await travel([Vector2(140,166)],cls+"guard"):return
		var guard: Node=relic().guardian
		check("native_lasso_guardian",await real_button("shove"))
		await frames(32)
		for i in 12:
			if not is_instance_valid(guard) or guard.dead:break
			if guard.global_position.distance_to(main.player.global_position)>48.0:
				if not await touch_move(guard.global_position+Vector2(-35,0)):break
			await real_button("attack")
			await frames(30)
		check("actual_guard_defeated_no_loot",Game.reliquary_state()["guardian_defeated"] and int(Game.state["gold"])==initial_gold)
		if not Game.reliquary_state()["guardian_defeated"]:return
		if not await travel([Vector2(60,166),Vector2(60,155)],cls+"charge"):return
		main.player.joy=Vector2.UP
		await frames(1)
		main.player.joy=Vector2.ZERO
		await frames(2)
		check("light_attack_cannot_open",await real_button("attack"))
		await frames(28)
		check("light_still_solid",not relic().opened)
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_open_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("real_failed_heavy_touch",await charge_touch() and not relic().opened and main.world.wall_rects.has(relic().SOUTH))
		check("unblock_open_save",DirAccess.remove_absolute(tmp)==OK)
		main.player.joy=Vector2.UP
		await frames(1)
		main.player.joy=Vector2.ZERO
		await frames(2)
		check("actual_heavy_break",await charge_touch() and relic().opened,[main.player.global_position,main.player.facing,main.player.swings,main.player.charge,main.player.dead])
	else:
		if not await travel([Vector2(140,166),Vector2(150,76)],cls+"east"):return
		if cls=="rogue":check("guardian_unalerted_alive",is_instance_valid(relic().guardian) and not relic().guardian.dead and not relic().guardian.alert and main.player.sneaking,[relic().guardian.global_position,main.player.global_position])
		check("actual_quiet_latch_"+cls,main.player.near_npc!=null and main.player.near_npc.get_meta("point_id","")=="reliquary_latch" and await real_button("talk") and relic().opened)
	await frames(4)
	check("both_physical_open_"+cls,clear_doors())
	if not relic().opened:return
	check("outside_cache_no_false_talk_"+cls,Game.quest_point_interact("dungeon","reliquary_chest").is_empty() and (not is_instance_valid(main.player.near_npc) or main.player.near_npc.get_meta("point_id","")!="reliquary_chest"))
	var from_south:=cls=="warrior"
	if not await travel([Vector2(60,69) if from_south else Vector2(60,76)],cls+"inside"):return
	check("inside_body_and_real_context_"+cls,Rect2(0,0,80,80).encloses(main.player.body_rect()) and is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="reliquary_chest",main.player.global_position)
	if cls=="mage":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_reward_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_cache_claim",await real_button("talk") and not relic().claimed and int(Game.state["gold"])==initial_gold)
		check("unblock_reward_save",DirAccess.remove_absolute(tmp)==OK)
	check("native_cache_reward_"+cls,await real_button("talk") and relic().claimed and int(Game.state["gold"])==initial_gold+20)
	check("duplicate_denied_"+cls,Game.quest_point_interact("dungeon","reliquary_chest").is_empty() and int(Game.state["gold"])==initial_gold+20)
	check("canonical_unchanged_"+cls,Game.quest_step("q1")==original_q and not Game.is_defeated("boss"))
	if cls=="rogue":check("true_quiet_chamber_no_damage",Game.hp==hp0)
	if not await travel([Vector2(150,76)] if from_south else [Vector2(60,166)],cls+"other_exit"):return
	check("other_exit_physical_"+cls,not Rect2(0,0,80,80).encloses(main.player.body_rect()))
	main._quit_to_title()
	await frames(8)
	main._on_start("",true)
	await frames(12)
	check("reload_open_reward_"+cls,is_instance_valid(relic()) and clear_doors() and relic().claimed and not is_instance_valid(relic().guardian) and int(Game.state["gold"])==initial_gold+20 and Game.quest_step("q1")==original_q)

func legacy_positions() -> void:
	for row in [[Vector2(60,76),false,true],[Vector2(100,76),false,true],[Vector2(150,155),false,false],[Vector2(60,76),true,false]]:
		main._quit_to_title()
		await frames(8)
		Game.new_game("warrior")
		Game.Tut.skip()
		Game.set_q(1,"done")
		Game.state["map"]="dungeon"
		Game.state["x"]=row[0].x
		Game.state["y"]=row[0].y
		if row[1]:
			Game.state["crypt_reliquary"]={"open":true,"claimed":false,"guardian_defeated":true}
		Game.save_game()
		main._on_start("",true)
		await frames(14)
		var expected:Vector2=Vector2(150,155) if row[2] else row[0]
		check("legacy_feet_"+str(row[0])+"_"+str(row[1]),main.player.global_position.distance_to(expected)<2.0 and relic().opened==row[1],main.player.global_position)
