extends "res://tests/roadward_test.gd"
## Real village expansion, physical local Talk at separate parcel/brass
## stands, persisted balance, inspection, and finite paid stock.
func ctl()->Node:
	return main.world.measures

func measure_talk(id:String)->bool:
	var n:Node=main.player.near_npc
	return is_instance_valid(n) and n.get_meta("point_id","")==id and await real_button("talk")

func modal_choice(id:String,index:int)->bool:
	if not await measure_talk(id) or not main.hud.dialogue.choosing():return false
	if not await press_choice(index):return false
	await frames(8)
	return not main.hud.dialogue.visible

func move_stand(feet:Vector2,tag:String)->bool:
	# B sits north of the actual scale cabinet. Keep the 26x34 body in
	# the clear x550 lane on travel between the cabinet's two sides.
	var current:Vector2=main.player.global_position
	if current.y<900 and feet.y>=940:
		return await travel([Vector2(current.x,795),Vector2(550,795),Vector2(550,940),feet],tag)
	if current.y>=920 and feet.y<900:
		return await travel([Vector2(550,940),Vector2(550,795),Vector2(feet.x,795),feet],tag)
	return await travel([feet],tag)

func parcel(id:String,tag:String)->bool:
	var feet:Vector2=ctl().PARCELS[id]
	if not await move_stand(feet,tag):return false
	check("select_"+tag,await measure_talk("measure_parcel_"+id.to_lower()) and ctl().selected==id and ctl().weight_selected.is_empty() and not main.hud.dialogue.visible)
	return ctl().selected==id

func weight(n:int,tag:String)->bool:
	if not await move_stand(ctl().WEIGHTS[n],tag):return false
	return await measure_talk("measure_weight_"+str(n)) and not main.hud.dialogue.visible

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		await native_measures_case(cls)
	print("ZABOL_MEASURES_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func native_measures_case(cls:String)->void:
	main._quit_to_title()
	await frames(8)
	check("decorative_title_no_controller_"+cls,not is_instance_valid(main.menu_bg.measures))
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	Game.state["gold"]=90
	Game.state["map"]="village"
	Game.state["x"]=433.0
	Game.state["y"]=524.0
	Game.save_game()
	main._on_start("",true)
	await frames(12)
	check("same_village_expanded_"+cls,main.world.key=="village" and main.world.size==Vector2(900,1350) and main.world.get_node("Ground").texture.resource_path.ends_with("village_ground.svg") and main.world.get_node("SouthDistrictGround").texture.resource_path.ends_with("zabol_south_ground.webp") and is_instance_valid(ctl()) and ctl().scene_file_path=="res://scenes/stages/controllers/zabol_measures.tscn")
	check("initial_stock_closed_no_state_"+cls,Game.measures_stock("herb")==0 and Game.measures_stock("essence")==0 and not Game.state.has("zabol_measures") and not ctl().active())
	check("distant_direct_purchases_denied_"+cls,Game.measures_buy("herb")=="denied" and Game.measures_inspect(1)=="denied")
	var old_goal:=Game.quest_target()
	if not await travel([Vector2(540,575),Vector2(540,710),Vector2(540,775),Vector2(450,825)],cls+"entry"):return
	check("physical_south_district_entry_"+cls,main.world.key=="village" and main.player.global_position.y>800 and not main.world.wall_hit(main.player.body_rect()))
	# Wrong balance first. Native toggles must not record a fake parcel.
	if not await parcel("B",cls+"B"):return
	check("intentional_local_target_"+cls,ctl().active() and ctl().target().get("measures_activity",false) and Game.quest_target()==old_goal)
	check("B_wrong_single_weight_"+cls,await weight(3,cls+"B_wrong") and ctl().weight_sum()==3 and ctl().balance_state()=="lighter" and ctl().beam_angle()<0.0 and not Game.measures_record()["measured"].has("B"))
	check("B_remove_weight_"+cls,await weight(3,cls+"B_remove") and ctl().weight_sum()==0)
	check("B_actual_measurement_"+cls,await weight(5,cls+"B_balance") and ctl().balance_state()=="balanced" and is_zero_approx(ctl().beam_angle()) and Game.measures_record()["measured"].get("B")==5)
	check("actual_overweight_visual_"+cls,await weight(1,cls+"B_heavy") and ctl().balance_state()=="heavier" and ctl().beam_angle()>0.0 and Game.measures_record()["measured"].get("B")==5)
	if not await parcel("A",cls+"A"):return
	check("A_first_weight_"+cls,await weight(1,cls+"A1") and ctl().weight_sum()==1 and not Game.measures_record()["measured"].has("A"))
	var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		check("block_measure_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_balance_no_fake_measurement",await weight(3,cls+"A_fail") and ctl().balance_state()=="balanced" and not Game.measures_record()["measured"].has("A"))
		check("unblock_measure_save",DirAccess.remove_absolute(tmp)==OK)
		check("remove_failed_balance_weight",await weight(3,cls+"A_remove"))
	check("A_actual_measurement_"+cls,await weight(3,cls+"A3") and ctl().weight_sum()==4 and Game.measures_record()["measured"].get("A")==4)
	if not await parcel("C",cls+"C"):return
	check("C_3_first_"+cls,await weight(3,cls+"C3") and ctl().weight_sum()==3)
	check("C_actual_measurement_"+cls,await weight(5,cls+"C5") and ctl().weight_sum()==8 and Game.measures_record()["measured"].get("C")==8 and ctl().target()["pos"]==Vector2(450,1150))
	check("exact_three_measurements_"+cls,Game.measures_record()["measured"]=={"A":4,"B":5,"C":8} and not Game.measures_record()["audited"] and Game.measures_stock("herb")==0)
	# Continue preserves measurements but resets local weight selection.
	if cls=="mage":
		main._quit_to_title()
		await frames(8)
		main._on_start("",true)
		await frames(12)
		check("real_continue_measurements",Game.measures_record()["measured"]=={"A":4,"B":5,"C":8} and ctl().selected=="" and ctl().weight_selected.is_empty())
	if not await move_stand(Vector2(450,1150),cls+"inspect"):return
	check("actual_wrong_inspector_choice_"+cls,await modal_choice("measure_inspector",0) and not Game.measures_record()["audited"] and Game.measures_stock("herb")==0 and int(Game.state["gold"])==90)
	if cls=="rogue":check("block_audit_save",DirAccess.make_dir_absolute(tmp)==OK)
	check("correct_inspector_choice_"+cls,await modal_choice("measure_inspector",1))
	if cls=="rogue":
		check("audit_failure_atomic",not Game.measures_record()["audited"] and Game.measures_record()["measured"].size()==3 and Game.measures_stock("herb")==0)
		check("unblock_audit_save",DirAccess.remove_absolute(tmp)==OK)
		check("correct_inspector_retry",await modal_choice("measure_inspector",1))
	check("audit_unlock_exact_stock_"+cls,Game.measures_record()["audited"] and not ctl().active() and Game.measures_stock("herb")==2 and Game.measures_stock("essence")==1 and int(Game.state["gold"])==90 and not Game.quest_point_available("village","measure_weight_1"))
	var before_herb:=Game.herbs()
	var before_essence:=Game.essence()
	if not await move_stand(Vector2(285,1180),cls+"herb"):return
	if cls=="paladin":check("block_purchase_save",DirAccess.make_dir_absolute(tmp)==OK)
	check("native_herb_purchase_"+cls,await modal_choice("measure_herb",0))
	if cls=="paladin":
		check("purchase_rollback",Game.herbs()==before_herb and Game.measures_stock("herb")==2 and int(Game.state["gold"])==90)
		check("unblock_purchase_save",DirAccess.remove_absolute(tmp)==OK)
		check("real_purchase_retry",await modal_choice("measure_herb",0))
	check("paid_herb_exact_"+cls,Game.herbs()==before_herb+1 and Game.measures_stock("herb")==1 and int(Game.state["gold"])==84)
	check("second_herb_paid_"+cls,await modal_choice("measure_herb",0) and Game.herbs()==before_herb+2 and Game.measures_stock("herb")==0 and int(Game.state["gold"])==78)
	check("sold_out_denied_"+cls,Game.measures_buy("herb")=="sold_out" and int(Game.state["gold"])==78)
	if not await move_stand(Vector2(615,1180),cls+"essence"):return
	check("paid_essence_exact_"+cls,await modal_choice("measure_essence",0) and Game.essence()==before_essence+1 and Game.measures_stock("essence")==0 and int(Game.state["gold"])==58)
	check("saved_no_refill_"+cls,Game.load_game() and Game.measures_stock("herb")==0 and Game.measures_stock("essence")==0 and Game.measures_record()["audited"])
	if cls=="paladin":
		# Fixture only: actual completed-chapter flags model the existing
		# story checkpoints, not fake purchase counters.
		for q in [1,2,3]:Game.set_q(q,"done")
		check("chapter1_new_finite_stock",Game.measures_stock("herb")==2 and Game.measures_stock("essence")==1)
		Game.start_ng()
		check("ng_retains_earned_stock_and_spending",Game.measures_record()["milestones"].has("c1") and Game.measures_stock("herb")==2 and Game.measures_stock("essence")==1 and Game.measures_record()["bought"]=={"herb":2,"essence":1})
