extends "res://tests/caravan_fund_independent_qa.gd"
## Disposable profile. Native Boss Rush entry, all seven actual memory variants
## and persistent run scene, real boss death callbacks (not played combat),
## timed/settlement/save isolation and normal map reconstruction.
const PREFIX := "res://scenes/rush_memories/"
const RUN_PATH := "res://scenes/stages/controllers/boss_rush_run.tscn"
const REG=preload("res://scripts/world_scene_registry.gd")
var R=Game.Rush
var continue_presses:=0

func memory_path(type:String)->String:
	return PREFIX+type+".tscn"

func expected_boss_feet(map_key:String,type:String)->Vector2:
	for dat:Dictionary in Game.map_data(map_key)["data"]["enemySpawns"]:
		if str(dat["type"])==type:
			var d:Dictionary=Game.enemy_def(type)
			return Vector2(float(dat["x"])+float(d.get("w",24))*0.5,float(dat["y"])+float(d.get("h",24)))
	return Vector2.INF

func authored_audit()->void:
	var paths:Dictionary={}
	for row:Array in R.ORDER:
		var type:String=str(row[0]);var key:String=str(row[1]);var path:String=memory_path(type)
		var pack:PackedScene=load(path)
		var n:Node2D=pack.instantiate() if is_instance_valid(pack) else null
		var ok:bool=is_instance_valid(n) and n.scene_file_path==path and REG.memory_scene_path(type)==path and n.get("scene_map_key")==key and n.get("scene_rush_type")==type and n.get_node("MemoryArrival").owner==n and n.get_node("MemoryArrival").position==row[2] and n.get_node("MemoryBossFeet").owner==n and n.get_node("MemoryBossFeet").position==expected_boss_feet(key,type) and n.get_node("Memory").owner==n and n.get_node("Memory") is CanvasModulate and is_instance_valid(n.get_node("Ground"))
		check("authored_memory_"+type,ok,path)
		if ok:paths[path]=true
		if is_instance_valid(n):n.free()
	check("seven_distinct_derived_scene_resources",paths.size()==7)
	var p:PackedScene=load(RUN_PATH)
	var run:Node=p.instantiate() if is_instance_valid(p) else null
	check("authored_run_wake_marker",is_instance_valid(run) and run.scene_file_path==RUN_PATH and run.get_node("WakeFeet").owner==run and run.get_node("WakeFeet").position==R.WAKE)
	if is_instance_valid(run):run.free()

func living_boss()->Node:
	for b in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(b) and not b.dead and main.world==b.world:return b
	return null

func scoped_count(group:String)->int:
	var count:=0
	for n in get_tree().get_nodes_in_group(group):
		if is_instance_valid(n) and main.world.is_ancestor_of(n) and not n.is_queued_for_deletion():count+=1
	return count

func until(cond:Callable,limit:=2400)->bool:
	for i in limit:
		if cond.call():return true
		await get_tree().process_frame
	return false

func tap_talk()->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!="keeper":return false
	var pad:Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	return main.hud.dialogue.choosing()

func start_hero()->void:
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in Game.BOSS_CFG:Game.v18()["seen"][k]=true
	Game.state["level"]=17;Game.state["weapon"]=6;Game.state["armor"]=5
	Game.state["gold"]=1000;Game.state["potions"]=9;Game.state["mana_potions"]=3;Game.state["greater"]=2
	Game.state["ng"]=1 # test authored scenes under New Game+ scaling too
	for n in [1,2,3]:Game.set_q(n,"done")
	Game.brann_set("done")
	Game.state["defeated"]={"boss":true,"boss2":true,"matriarch":true,"arbiter":true,"ignarok":true,"glaciertitan":true,"ancientwyrm":true,"captain":true,"anvilward":true}
	Game.Ch2.st()["step"]="done"
	Game.state["glen_stage"]="done";Game.state["glen_route"]="north"
	Game.state["caravan_fund"]={"heard":["merchant","porter"],"choice":"contract","claimed":true}
	Game.hp=Game.max_hp()

func still_story_snapshot()->Dictionary:
	return {"defeated":Game.state["defeated"].duplicate(true),"q1":Game.q(1),"q2":Game.q(2),"q3":Game.q(3),"c2":Game.Ch2.step(),"glen":Game.glen_stage(),"caravan":Game.caravan_fund(),"brann":Game.brann_sync()}

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	get_tree().root.size=Vector2i(1280,576)
	Game.set_lang("en")
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.Ach.reset()
	authored_audit()
	start_hero()
	main.start_world()
	await frames(10)
	main.player.invuln=99999.0
	main.goto_map("sanctum",R.WAKE)
	await frames(20)
	check("ordinary_sanctum_before_rush",main.world.scene_file_path=="res://scenes/maps/sanctum.tscn" and not main.world.rush and main.world.get_node_or_null("Memory")==null)
	var story:Dictionary=still_story_snapshot()
	var pid:int=main.player.get_instance_id()
	var gold:int=int(Game.state["gold"])
	var earned_kill_gold:=0
	check("real_keeper_approach",await walk_to(Vector2(613,570),"sanctum",300))
	check("native_keeper_talk",await tap_talk() and main._keeper_opts[0]["id"]=="rush")
	if not main.hud.dialogue.choosing():get_tree().quit(1);return
	check("native_start_rush_choice",await press_choice(0))
	var first_ready:=await until(func():return is_instance_valid(main.rush_run) and not main.rush_run.busy and main.world.key=="dungeon" and living_boss()!=null)
	check("first_native_begin_completed",first_ready)
	if not first_ready:get_tree().quit(1);return
	var run_node:Node=main.rush_run
	var run_id:int=run_node.get_instance_id()
	check("exact_persistent_run_scene",run_node.scene_file_path==RUN_PATH and run_node.get_node("WakeFeet").owner==run_node and run_node.get_node("WakeFeet").position==R.WAKE and main.find_children("BossRushRun","",true,false).size()==1)
	check("pouch_kept_for_native_run",Game.state["rush_keep"]["potions"]==9 and Game.state["rush_keep"]["mana_potions"]==3 and Game.state["rush_keep"]["greater"]==2 and int(Game.state["potions"])==R.POUCH and int(Game.state["mana_potions"])==R.MANA_POUCH and int(Game.state["greater"])==0)
	var previous:Node=null
	var paths:Dictionary={}
	for i in R.ORDER.size():
		var row:Array=R.ORDER[i]
		var type:String=str(row[0]);var key:String=str(row[1])
		var ready:=await until(func():return main.world.key==key and is_instance_valid(main.rush_run) and not main.rush_run.busy and is_instance_valid(living_boss()) and living_boss().type==type)
		check("native_transition_"+type,ready)
		if not ready:break
		main.player.invuln=99999.0
		var w:Node=main.world
		var b:Node=living_boss()
		var marker:Vector2=expected_boss_feet(key,type)
		check("runtime_memory_root_"+type,w.scene_file_path==memory_path(type) and w.get("scene_rush_type")==type and w.get("scene_map_key")==key and w.rush and w.get_node("Memory").owner==w and w.get_node("MemoryArrival").owner==w and w.get_node("MemoryBossFeet").owner==w and w.get_node("MemoryArrival").position==row[2] and w.get_node("MemoryBossFeet").position==marker and w._arrived_at==row[2] and b.home==marker and b.world==w,[w.scene_file_path,w._arrived_at,b.home])
		paths[w.scene_file_path]=true
		await frames(3)
		check("only_single_boss_no_story_elements_"+type,scoped_count("enemies")==1 and scoped_count("bosses")==1 and scoped_count("npcs")==0 and scoped_count("quest_points")==0 and scoped_count("pickups")==0 and scoped_count("exits")==0 and w.stats["exits"]==0 and not w.exits_armed and Game.quest_target().is_empty())
		check("same_hero_and_persistent_run_"+type,main.player.get_instance_id()==pid and main.player.get_parent()==w.ysort and main.rush_run.get_instance_id()==run_id and alive_players_here()==1)
		if i>0:check("previous_memory_released_"+type,not is_instance_valid(previous))
		var hp_scale:float=float(row[3])*(1.0+Game.NG_HP*Game.ng())
		var dmg_scale:float=float(row[4])*(1.0+Game.NG_DMG*Game.ng())
		check("ng_scaled_memory_stats_"+type,int(Game.rush["i"])==i and str(Game.rush["map"])==key and str(Game.rush["type"])==type and is_equal_approx(float(Game.rush["hp"]),hp_scale) and is_equal_approx(float(Game.rush["dmg"]),dmg_scale) and absf(float(b.max_hp)-hp_scale*Game.diff_mul("hp"))<1.0 and is_equal_approx(float(Game.area_scale(key)["dmg"]),dmg_scale),[b.max_hp,hp_scale,Game.rush["dmg"]])
		var disk:Variant=Game.read_game_save(Game.SAVE_PATH)
		check("disk_uses_old_map_key_and_kept_wake_"+type,disk is Dictionary and str(disk["state"]["map"])==key and not disk.has("rush") and not disk["state"].has("scene_rush_type") and disk["state"]["rush_keep"]["map"]=="sanctum" and Vector2(float(disk["state"]["rush_keep"]["x"]),float(disk["state"]["rush_keep"]["y"]))==R.WAKE)
		var t:float=float(Game.rush["elapsed"])
		await frames(30)
		check("active_clock_advances_"+type,float(Game.rush["elapsed"])>t+0.4)
		check("story_unchanged_in_memory_"+type,still_story_snapshot()==story,still_story_snapshot())
		check("legacy_kill_gold_purse_"+type,int(Game.state["gold"])==gold+earned_kill_gold,[Game.state["gold"],gold+earned_kill_gold])
		if i>0:check("between_memories_health_mana_restored_"+type,Game.hp>=Game.max_hp()*0.79 and Game.mp>=Game.max_mp()-0.05,[Game.hp,Game.max_hp(),Game.mp])
		Game.hp=Game.max_hp()*0.4
		var expected_kill:int=int(round(float(b.gold)*Game.gold_mul()))
		earned_kill_gold+=expected_kill
		b.hp=0.0
		b.die() # actual Enemy death path, NOT a claimed played combat victory.
		check("actual_boss_death_advances_rush_"+type,await until(func():return is_instance_valid(main.rush_run) and main.rush_run.busy))
		var stop:float=float(Game.rush["elapsed"])
		await frames(30)
		check("busy_clock_pauses_"+type,is_equal_approx(float(Game.rush["elapsed"]),stop))
		check("no_story_mutation_after_memory_boss_death_"+type,still_story_snapshot()==story)
		check("actual_legacy_kill_gold_award_"+type,int(Game.state["gold"])==gold+earned_kill_gold,[expected_kill,Game.state["gold"]])
		previous=w
	check("all_seven_actual_memory_paths",paths.size()==7)
	check("native_clear_return_completes",await until(func():return Game.rush.is_empty() and main.world.key=="sanctum" and main.rush_run==null,3600))
	await frames(15)
	check("normal_story_scene_restored",main.world.scene_file_path=="res://scenes/maps/sanctum.tscn" and not main.world.rush and main.world.get_node_or_null("Memory")==null and str(main.world.get("scene_rush_type"))=="" and main.world._arrived_at==R.WAKE and scoped_count("exits")>0 and scoped_count("npcs")>0 and main.world.vault.scene_file_path=="res://scenes/stages/controllers/memory_vault.tscn")
	check("run_and_last_memory_released",not is_instance_valid(run_node) and not is_instance_valid(previous) and main.player.get_instance_id()==pid and alive_players_here()==1)
	check("rush_clear_once_restores_pouch_and_legacy_state",int(Game.state["gold"])==gold+earned_kill_gold+R.FIRST_GOLD and int(Game.state["potions"])==9 and int(Game.state["mana_potions"])==3 and int(Game.state["greater"])==2 and not Game.state.has("rush_keep") and still_story_snapshot()==story and R.best()>0.0)
	check("normal_save_roundtrip",Game.load_game() and Game.state["map"]=="sanctum" and int(Game.state["gold"])==gold+earned_kill_gold+R.FIRST_GOLD and still_story_snapshot()==story)
	await interrupt_return(story,gold+earned_kill_gold+R.FIRST_GOLD)
	printerr("RUSH_SCENE_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func alive_players_here()->int:
	var count:=0
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():count+=1
	return count

func interrupt_return(story:Dictionary,gold:int)->void:
	main.player.invuln=99999.0
	main.start_rush()
	var ready:=await until(func():return is_instance_valid(main.rush_run) and not main.rush_run.busy and main.world.key=="dungeon" and living_boss()!=null)
	check("second_run_native_start",ready)
	if not ready:return
	var old_run:Node=main.rush_run
	var old_world:Node=main.world
	main.hud.quit_to_title.emit()
	for frame in 50:await get_tree().process_frame
	check("quit_midrun_restores_old_profile_and_frees_scenes",not is_instance_valid(old_run) and not is_instance_valid(old_world) and Game.rush.is_empty() and int(Game.state["gold"])==gold and int(Game.state["potions"])==9 and str(Game.state["map"])=="sanctum" and not Game.state.has("rush_keep") and is_instance_valid(main.title_scene))
	var b:Button=main.menu.find_child("Continue",true,false) as Button
	if not is_instance_valid(b):check("native_continue_after_rush",false);return
	check("continue_button_is_visible_and_enabled",b.is_visible_in_tree() and not b.disabled)
	b.pressed.connect(func():continue_presses+=1)
	
	# Native GUI button click, same canvas-space path as title_scene_lifecycle_test.
	# Full synthetic touch sequence is separately compared to pre-migration;
	# this click exercises actual UI, not direct callback invocation.
	var p:Vector2=b.get_global_transform_with_canvas()*(b.size/2.0)
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT;ev.position=p;ev.global_position=p;ev.pressed=down
		get_viewport().push_input(ev,true)
		for frame in 5:await get_tree().process_frame
	check("native_gui_continue_pressed_once",continue_presses==1,continue_presses)
	await until(func():return is_instance_valid(main.world) and main.menu==null,300)
	await frames(10)
	check("native_gui_continue_after_rush_returns_normal_scene",is_instance_valid(main.world) and main.world.scene_file_path=="res://scenes/maps/sanctum.tscn" and not main.world.rush and main.rush_run==null and int(Game.state["gold"])==gold and still_story_snapshot()==story and alive_players_here()==1,{"scene":main.world.scene_file_path if is_instance_valid(main.world) else "<none>","rush":Game.rush,"run_live":is_instance_valid(main.rush_run),"gold":Game.state["gold"],"expected_gold":gold,"story":still_story_snapshot(),"expected_story":story,"players":alive_players_here(),"menu_live":is_instance_valid(main.menu),"title_live":is_instance_valid(main.title_scene)})
