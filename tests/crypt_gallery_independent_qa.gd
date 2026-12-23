extends "res://tests/forest_glen_route_test.gd"
const HALL := "shrine_crypt_lightgallery"
var sh: Node
var route_fail: bool=false

func tap(button: String)->bool:
	var pad: Control=main.hud.pad
	if not pad.buttons().has(button): return false
	var pos: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[button]["pos"]
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=7
		event.position=pos
		event.pressed=down
		get_viewport().push_input(event,true)
		await frames(2)
	return true

func path(points: Array, label:String)->bool:
	for pos in points:
		if not await walk_to(pos,HALL,900):
			check(label+str(pos),false,main.player.global_position)
			route_fail=true
			return false
	return true

func orientations()->Array:
	var out: Array=[]
	for id in ["m0","m1","m2","m3"]:
		out.append(int(sh.by_id[id]["o"]))
	return out

func hit_at(id: String, expect:int, label:String)->bool:
	var cell: Vector2i=sh.by_id[id]["cell"]
	var target:=Vector2(cell)*40.0+Vector2(20,73)
	# Start below centered on the mirror, then take a tiny UP step.
	if not await path([target+Vector2(0,7),target],label): return false
	main.player.joy=Vector2.UP
	await frames(2)
	main.player.joy=Vector2.ZERO
	await frames(2)
	var before:Array=orientations()
	var swing0: int=main.player.swings
	var touched:=await tap("attack")
	await frames(60)
	check(label,touched and main.player.swings==swing0+1 and int(sh.by_id[id]["o"])==expect and before!=orientations(),[before,orientations(),main.player.global_position])
	return bool(results[label]["ok"])

func real_hall_entry()->bool:
	main.goto_map("dungeon",Vector2(870,95))
	await frames(45)
	var entered:=await cross_exit(Vector2.UP,HALL)
	if entered: sh=main.world.shrine
	return entered

func west_exit(label:String)->bool:
	if not await path([Vector2(1260,835),Vector2(740,795),Vector2(660,795),Vector2(660,920),Vector2(220,920),Vector2(220,875),Vector2(100,875),Vector2(70,920)],label): return false
	var exited:=await cross_exit(Vector2.LEFT,"dungeon")
	check(label,exited and main.player.global_position.distance_to(Vector2(870,95))<2.0,[main.world.key,main.player.global_position])
	return exited

func run(m:Node)->void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		await exercise(cls)
	if not route_fail:
		await guard_probe()
	check("all_expected_checks",results.size()==85)
	printerr("GALLERY_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func exercise(cls:String)->void:
	seed(23318)
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["mage","paladin"])
	Game.elder_lines()
	Game.quest_point_interact("forest","forest_banner")
	Game.quest_point_interact("forest","forest_wagon")
	main.goto_map("dungeon",Vector2(870,95))
	await frames(45)
	var progress:=Game.quest_step("q1")
	var earned:int=Game.shrines_done()
	var sigils=Game.state.get("sigils",{}).duplicate(true)
	var gold:int=Game.state.get("gold",0)
	check("entry_"+cls,await real_hall_entry() and sh!=null and Game.quest_step("q1")==progress and main.player.global_position.distance_to(Vector2(80,920))<2,[main.world.key,main.player.global_position,progress])
	if main.world.key!=HALL:return
	check("initial_"+cls,orientations()==[1,1,0,0] and not sh.target_lit and not sh.door_open and Game.shrine(HALL).get("claimed",false)==false)
	if not await path([Vector2(100,875),Vector2(220,875),Vector2(220,920),Vector2(660,920),Vector2(660,795),Vector2(740,795),Vector2(1260,835),Vector2(1300,840)],"approach_m0_"+cls):return
	if not await hit_at("m0",0,"attack_m0_"+cls):return
	check("one_turn_not_solve_"+cls,not sh.door_open and not sh.target_lit)
	if cls=="warrior":
		if not await west_exit("unfinished_leave_"+cls):return
		check("unfinished_save_"+cls,Game.load_game() and Game.quest_step("q1")==progress,Game.shrine(HALL).duplicate(true))
		check("unfinished_reenter_"+cls,await real_hall_entry() and orientations()==[0,1,0,0] and not sh.door_open and int(Game.state["gold"])==gold)
		if not await path([Vector2(100,875),Vector2(220,875),Vector2(220,920),Vector2(660,920),Vector2(660,795),Vector2(740,795),Vector2(1260,835),Vector2(1300,840)],"again_m0_"+cls):return
		check("partial_orientation_survives_"+cls,orientations()==[0,1,0,0])
	if not await path([Vector2(1260,835),Vector2(1260,433)],"north_approach_"+cls):return
	# Force a wrong already-correct mirror, then solve the other. The door must remain shut.
	if not await hit_at("m1",0,"wrong_turn_m1_"+cls):return
	if not await path([Vector2(980,440)],"approach_m2_"+cls):return
	if not await hit_at("m2",1,"attack_m2_"+cls):return
	check("wrong_m1_blocks_"+cls,not sh.door_open and not sh.target_lit and main.world.wall_hit(sh.by_id["door"]["rect"].grow(-5)))
	if cls=="warrior":
		if not await path([Vector2(1020,440),Vector2(1020,235),Vector2(980,240)],"approach_m3_"+cls):return
		if not await hit_at("m3",1,"wrong_m3_"+cls):return
		check("wrong_m3_blocks_"+cls,not sh.target_lit and not sh.door_open)
		if not await hit_at("m3",0,"restore_m3_"+cls):return
		if not await path([Vector2(1020,235),Vector2(1020,440)],"return_m3_"+cls):return
	if not await path([Vector2(1340,440),Vector2(1340,355)],"approach_closed_door_"+cls):return
	# Walking into the locked door must be stopped at its south rim.
	main.player.joy=Vector2.UP
	await frames(70)
	main.player.joy=Vector2.ZERO
	check("closed_physical_door_"+cls,main.player.global_position.y>=319 and main.player.global_position.y<370,main.player.global_position)
	if not await path([Vector2(1340,440),Vector2(1300,440)],"correct_m1_"+cls):return
	if cls=="warrior":
		var block_door:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_door_save",DirAccess.make_dir_absolute(block_door)==OK)
		if not await hit_at("m1",1,"lit_but_save_failed"):return
		check("door_save_rollback",sh.target_lit and not sh.door_open and not bool(Game.shrine(HALL).get("door",false)) and main.world.wall_hit(sh.by_id["door"]["rect"].grow(-5)))
		check("unblock_door_save",DirAccess.remove_absolute(block_door)==OK)
		if not await hit_at("m1",0,"door_retry_wrong_turn"):return
	if not await hit_at("m1",1,"restore_m1_"+cls):return
	check("door_solved_"+cls,orientations()==[0,1,1,0] and sh.target_lit and sh.door_open and Game.shrine(HALL).get("door",false) and not main.world.wall_hit(sh.by_id["door"]["rect"].grow(-5)),sh.beam)
	if not await path([Vector2(1340,440),Vector2(1340,355),Vector2(1340,255),Vector2(1340,190)],"vault_walk_"+cls):return
	var n:Node=main.player.near_npc
	check("altar_context_"+cls,is_instance_valid(n) and n.get_meta("id","")=="altar",main.player.global_position)
	if not is_instance_valid(n):return
	if cls=="warrior":
		var block:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_reward_save",DirAccess.make_dir_absolute(block)==OK)
		check("failed_claim_rolls_back",await tap("talk") and not Game.shrine(HALL).get("claimed",false) and int(Game.state.get("gold",0))==gold and sh.altar_ready())
		check("unblock_reward_save",DirAccess.remove_absolute(block)==OK)
	check("claim_once_"+cls,await tap("talk") and Game.shrine(HALL).get("claimed",false) and int(Game.state.get("gold",0))==gold+20 and not main.hud.dialogue.choosing())
	check("duplicate_denied_"+cls,await tap("talk") and int(Game.state.get("gold",0))==gold+20)
	check("canonical_untouched_"+cls,Game.quest_step("q1")==progress and Game.shrines_done()==earned and Game.state.get("sigils",{})==sigils and live_arzhang_count()==0)
	if not await path([Vector2(1340,255),Vector2(1340,355),Vector2(1340,440),Vector2(1260,440),Vector2(1260,835)],"vault_return_"+cls):return
	if not await west_exit("complete_exit_"+cls):return
	check("complete_save_reload_"+cls,Game.load_game() and Game.shrine(HALL).get("claimed",false) and int(Game.state["gold"])==gold+20 and Game.quest_step("q1")==progress)
	check("complete_reentry_"+cls,await real_hall_entry() and orientations()==[0,1,1,0] and sh.door_open and sh.target_lit and not sh.altar_ready())

func guard_probe()->void:
	Game.new_game("warrior")
	Game.Tut.skip()
	main.player.revive()
	Game.elder_lines()
	Game.quest_point_interact("forest","forest_banner")
	Game.quest_point_interact("forest","forest_wagon")
	main.goto_map("dungeon",Vector2(870,95))
	await frames(45)
	Game.quest_point_interact("dungeon","crypt_inscription")
	main.goto_map("dungeon",Vector2(870,95))
	await frames(45)
	var b:Node=main.world.ysort.get_node_or_null("Enemy_boss")
	check("q1_ready_boss",is_instance_valid(b) and not bool(b.engaged) and Game.quest_step("q1")=="boss_ready")
	if not is_instance_valid(b):return
	# Guard seam only: simulate already engaged boss flag, without killing or granting progression.
	b.engaged=true
	var old_q1:String=Game.quest_step("q1")
	var entered:=await cross_exit(Vector2.UP,HALL)
	check("engaged_guard",not entered and main.world.key=="dungeon" and Game.quest_step("q1")==old_q1)
