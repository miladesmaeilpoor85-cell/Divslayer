extends "res://tests/caravan_relay_test.gd"
## Native mobile joystick and contextual Talk across the actual optional map.
const BASIN := "shadowfen_reedward"
const SEAL := "reedward_seal"

func basin() -> Node:
	return main.world.reedward

func next_safe(i: int) -> bool:
	# Wait on dry bank for an actual phase transition, never rewrite clock.
	for n in 480:
		var t: float = fposmod(basin().clock + basin().FIRST_OFFSETS[i],basin().CYCLE)
		if basin().phases[i] == "safe" and t < 0.18:
			return true
		await frames(1)
	return false

func safe_cross(i: int, x: float, tag: String) -> bool:
	if not await next_safe(i):
		check("safe_window_"+tag,false)
		return false
	var hp_before := Game.hp
	var ok := await touch_move(Vector2(x,500))
	check("native_safe_cross_"+tag,ok and Game.hp==hp_before and not main.player.statuses.has("poison"),[main.player.global_position,Game.hp,hp_before])
	return ok

func run(m: Node) -> void:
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
		await basin_case(cls)
	check("last_hero_completed",Game.reedward_sealed())
	await active_probe()
	Game.new_game("warrior")
	check("new_hero_no_inheritance",not Game.reedward_sealed() and not Game.state.has("reedward_sealed"))
	printerr("REEDWARD_TEST_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func basin_case(cls: String) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	Game.state["gold"]=70
	Game.state["potions"]=4
	Game.state["q3"]="active"
	Game.state["map"]=BASIN
	Game.state["x"]=100.0
	Game.state["y"]=500.0
	check("legacy_missing_state_"+cls, Game.try_save_game() and Game.load_game() and not Game.state.has("reedward_sealed"))
	main._on_start("",true)
	await frames(15)
	check("packed_controller_safe_on_arrival_"+cls,main.world.key==BASIN and basin().scene_file_path=="res://scenes/stages/controllers/reedward_basin.tscn" and basin().phases==["safe","safe"] and basin().crossed==[false,false])
	check("distant_direct_denied_"+cls, Game.quest_point_interact(BASIN,SEAL).is_empty() and not Game.reedward_sealed() and int(Game.state["gold"])==70)
	if not await touch_move(Vector2(350,500)):
		check("walk_to_first_bank_"+cls,false,main.player.global_position)
		return
	if not await safe_cross(0,510,cls+"_first"): return
	check("first_witness_"+cls,basin().crossed==[true,false])
	if not await touch_move(Vector2(690,500)):
		check("walk_to_second_bank_"+cls,false,main.player.global_position)
		return
	if not await safe_cross(1,850,cls+"_second"): return
	check("both_witnessed_"+cls,basin().crossed==[true,true])
	if not await touch_move(Vector2(1080,500)):
		check("walk_to_ward_"+cls,false,main.player.global_position)
		return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_seal_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_seal_interaction",await read(SEAL) and not Game.reedward_sealed() and int(Game.state["gold"])==70 and int(Game.state["potions"])==4 and basin().crossed==[true,true])
		check("restore_save_directory",DirAccess.remove_absolute(tmp)==OK)
	check("native_ward_talk_"+cls,await read(SEAL))
	check("once_only_reward_and_q3_unchanged_"+cls,Game.reedward_sealed() and Game.q(3)=="active" and int(Game.state["gold"])==80 and int(Game.state["potions"])==5 and basin().phases==["sealed","sealed"] and Game.quest_point_interact(BASIN,SEAL).is_empty())
	check("sealed_hazard_and_return_target_"+cls,main.world.hazard_hits(Rect2(400,470,26,34),1.0).is_empty() and main.world.hazard_at(Vector2(450,500))=="" and Game.quest_target().get("kind")=="exit")
	main._quit_to_title()
	await frames(8)
	main._on_start("",true)
	await frames(15)
	check("continue_stable_seal_"+cls,main.world.key==BASIN and Game.reedward_sealed() and basin().phases==["sealed","sealed"] and int(Game.state["gold"])==80 and int(Game.state["potions"])==5 and not Game.quest_point_available(BASIN,SEAL))
	if not await touch_move(Vector2(100,500)):
		check("walk_back_west_"+cls,false,main.player.global_position)
		return
	check("sealed_return_no_damage_"+cls,Game.hp==Game.max_hp() and not main.player.statuses.has("poison"))

func active_probe() -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("en")
	Game.state["map"]=BASIN
	Game.state["x"]=350.0
	Game.state["y"]=500.0
	Game.save_game()
	main._on_start("",true)
	await frames(15)
	# At warning onset, walk one body-length inside. Warning is safe; the
	# subsequent phase must actually apply the normal poison status.
	for n in 480:
		if basin().phases[0]=="warning": break
		await frames(1)
	var hp := Game.hp
	var reached := await touch_move(Vector2(410,500))
	check("warning_native_inside_no_damage",reached and basin().phases[0]=="warning" and Game.hp==hp and not main.player.statuses.has("poison"))
	for n in 150:
		if basin().phases[0]=="active" and main.player.statuses.has("poison"):break
		await frames(1)
	check("active_native_poison",basin().phases[0]=="active" and Game.hp<hp and main.player.statuses.has("poison") and main.world.hazard_at(main.player.global_position)=="poison")
	var labels: Array=basin()._labels
	check("active_warning_label",labels[0].text=="POISON" and labels[0].is_visible_in_tree())
	# A discontinuity must never count as a real traversal.
	main.player.global_position=Vector2(1080,500)
	await frames(3)
	check("forced_relocation_cannot_seal",basin().crossed==[false,false] and not basin().can_seal(main.player) and Game.quest_target().get("pos")==Vector2(354,500))
	check("direct_east_ward_denied",await read(SEAL) and not Game.reedward_sealed())
