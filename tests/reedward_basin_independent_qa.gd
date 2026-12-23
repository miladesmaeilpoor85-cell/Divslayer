extends "res://tests/caravan_cargo_independent_qa.gd"
## Real headless native joystick/Touch interaction on all four classes.
## No phase clock override or position writes during real crossing routes.
## Parent roamers are disabled only to isolate the optional encounter; a
## separate staged east-side save is a negative recovery test.
const BASIN:="shadowfen_reedward"
const PARENT:="shadowfen"
const WARD:="reedward_seal"
const RANGES:=[Rect2(380,120,100,760),Rect2(720,120,100,760)]

func basin()->Node:
	return main.world.get("reedward") if main.world.key==BASIN else null

func lane_phase(i:int)->String:
	var r:=basin()
	return str(r.phases[i]) if is_instance_valid(r) else ""

func stage_snapshot()->Dictionary:
	return {"q1":Game.q(1),"q2":Game.q(2),"q3":Game.q(3),"brann":Game.brann(),"defeated":Game.state.get("defeated",{}).duplicate(true),"shrines":Game.shrines_done()}

func parent_setup(cls:String)->Dictionary:
	seed(62734)
	Game.new_game(cls);Game.Tut.skip();main.player.revive()
	Game.set_q(1,"done");Game.set_q(2,"done");Game.set_q(3,"active")
	Game.brann_set("anvil")
	Game.state["defeated"]={"boss":true,"boss2":true}
	Game.state.erase("reedward_sealed")
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)
	return stage_snapshot()

func parent_enter(label:String)->bool:
	# Staged nearest prior Shadowfen checkpoint; actual east gate crossing.
	main.goto_map(PARENT,Vector2(1100,135))
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world and n.type!="matriarch":n.set_physics_process(false)
	await frames(45)
	var gate_found:=false
	for a in get_tree().get_nodes_in_group("exits"):
		if main.world.is_ancestor_of(a) and a.get_meta("to","")==BASIN:
			gate_found=a.get_meta("rect")==Rect2(1160,70,30,130)
	check(label+"_actual_parent_gate",gate_found)
	if not gate_found:return false
	var ok:=await cross_exit(Vector2.RIGHT,BASIN)
	check(label+"_real_entry",ok and main.player.global_position.distance_to(Vector2(100,500))<3 and main.world.scene_file_path=="res://scenes/maps/shadowfen_reedward.tscn",[main.world.key,main.player.global_position])
	return ok

func inspect_phase(i:int,expected:String,label:String)->void:
	var r:=basin()
	var caption:String=Game.t("CROSS","عبور کن")
	match expected:
		"warning":caption=Game.t("WAIT","صبر کن")
		"active":caption=Game.t("POISON","زهر")
		"sealed":caption=Game.t("SEALED","مهر شد")
	var labels_ok:bool=r.phases[i]==expected and r.lane_phase(i)==expected
	var lane:Rect2=RANGES[i]
	for n in range(i*3,i*3+3):
		var l:Label=r._labels[n]
		labels_ok=labels_ok and l.is_visible_in_tree() and l.text==caption and l.position.x==lane.position.x and l.size.x>=lane.size.x
	check(label+"_phase_labels_exact",labels_ok,[r.phases[i],caption])
	var hz:bool=main.world.hazard_at(lane.get_center())=="poison"
	check(label+"_hazard_matches_phase_and_geometry",hz==(expected=="active") and main.world.hazard_at(Vector2(lane.position.x-1,500))=="" and main.world.hazard_at(Vector2(lane.end.x+1,500))=="",[hz,expected,lane])

func wait_phase(i:int,want:String,new_safe:=false)->bool:
	var saw_other:=not new_safe
	for f in 500:
		if main.world.key!=BASIN or main.player.dead:return false
		if lane_phase(i)!=want:saw_other=true
		if saw_other and lane_phase(i)==want:return true
		await frames(1)
	return false

func safe_cross(i:int,eastbound:bool,label:String)->bool:
	var bank_left:float=350.0 if i==0 else 690.0
	var bank_right:float=510.0 if i==0 else 850.0
	var start:=Vector2(bank_left if eastbound else bank_right,500)
	var end:=Vector2(bank_right if eastbound else bank_left,500)
	if not await walk_to(start,BASIN,1000):
		check(label+"_safe_wait_bank_reached",false,main.player.global_position);return false
	var hp0:=Game.hp
	var poison0:bool=main.player.statuses.has("poison")
	var ready:=await wait_phase(i,"safe",true)
	check(label+"_new_safe_window",ready and not poison0 and is_equal_approx(Game.hp,hp0) and not main.player.statuses.has("poison"),[main.player.global_position,Game.hp,hp0,lane_phase(i)])
	if not ready:return false
	inspect_phase(i,"safe",label+"_safe")
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:
		joystick_touch(false);check(label+"_joystick_acquired",false);return false
	var all_safe:=true
	var recovery_stable:=true
	var saw_midpoint:=false
	var steps:=0
	var slides:=0
	for k in 300:
		if main.world.key!=BASIN or main.player.dead or get_tree().paused:break
		if main.player.body_rect().intersects(RANGES[i]):
			all_safe=all_safe and lane_phase(i)=="safe"
		if label=="east_restore_reverse1" and main.player.global_position.x>367.0 and main.player.global_position.x<480.0:
			saw_midpoint=true
			recovery_stable=recovery_stable and Game.quest_target().get("pos",Vector2.INF).x<380
		if main.player.get_slide_collision_count()>0:slides+=1
		var d:Vector2=end-main.player.global_position
		if d.length()<6.0:break
		joystick_drag(d)
		await frames(1)
		steps+=1
	joystick_touch(false);await frames(4)
	var ok:bool=main.player.global_position.distance_to(end)<8 and all_safe and slides==0 and is_equal_approx(Game.hp,hp0) and not main.player.statuses.has("poison") and pad.joy_id==-1 and main.player.joy==Vector2.ZERO
	check(label+"_real_safe_crossing",ok,[steps,slides,all_safe,main.player.global_position,Game.hp,hp0,basin().crossed.duplicate()])
	if label=="east_restore_reverse1":
		check("east_restore_compass_no_midchannel_flip",saw_midpoint and recovery_stable and Game.quest_target().get("pos",Vector2.ZERO).x>480)
	return ok

func native_ward(label:String)->bool:
	if not await walk_to(Vector2(1080,500),BASIN,1100):
		check(label+"_ward_reached",false,main.player.global_position);return false
	var target:Node=main.player.near_npc
	check(label+"_authored_ward",is_instance_valid(target) and target.get_meta("point_id","")==WARD and target.scene_file_path.ends_with("/reedward_seal.tscn"),main.player.global_position)
	var opened:=await open_talk(WARD)
	if opened:await finish_dialogue()
	return opened

func route_return(label:String)->bool:
	if not await walk_to(Vector2(100,500),BASIN,1600):
		check(label+"_return_to_west_bank",false,main.player.global_position);return false
	var ok:=await cross_exit(Vector2.LEFT,PARENT)
	check(label+"_actual_parent_return",ok and main.player.global_position.distance_to(Vector2(1100,135))<3,[main.world.key,main.player.global_position])
	return ok

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1);Game.set_setting("compass",1)
	await explicit_poison_probe()
	for cls in ["warrior","mage","rogue","paladin"]:
		await scenario_basin(cls)
	printerr("REEDWARD_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func try_end_wall(y:float,label:String)->void:
	if not await walk_to(Vector2(350,y),BASIN,1000):
		check(label+"_approach",false,main.player.global_position);return
	var before:=Game.hp
	joystick_touch(true)
	var pad:Control=main.hud.pad
	var contacts:=0
	if pad.joy_id==JOY_FINGER:
		for k in 100:
			joystick_drag(Vector2.RIGHT)
			await frames(1)
			if main.player.get_slide_collision_count()>0:contacts+=1
	joystick_touch(false);await frames(3)
	check(label+"_physical_wall_blocks_endpoint",main.player.global_position.x<=367.5 and contacts>0 and is_equal_approx(Game.hp,before) and not main.player.statuses.has("poison") and basin().crossed==[false,false],[main.player.global_position,contacts,Game.hp,basin().crossed.duplicate()])

func explicit_poison_probe()->void:
	var original:=parent_setup("warrior")
	if not await parent_enter("damage"):return
	var r:=basin()
	check("real_basin_controller",is_instance_valid(r) and r.scene_file_path=="res://scenes/stages/controllers/reedward_basin.tscn" and r.get_parent()==main.world and r.LANES==RANGES and main.world.hazards.is_empty() and main.world.stats["enemies"]==0)
	if not is_instance_valid(r):return
	var ground:Sprite2D=main.world.get_node("Ground")
	check("authored_native_ground_loaded",ground.owner==main.world and ground.texture!=null and ground.texture.resource_path=="res://assets/art/Maps/shadowfen_reedward_ground.webp" and ground.texture.get_size()==Vector2(1200,1000),ground.texture.resource_path if ground.texture else "")
	await try_end_wall(70,"upper")
	await try_end_wall(950,"lower")
	if not await walk_to(Vector2(350,500),BASIN,900):return
	check("new_safe_window_damage_probe",await wait_phase(0,"safe",true))
	var hp0:=Game.hp
	if not await walk_to(Vector2(420,500),BASIN,400):return
	var in_lane:bool=RANGES[0].has_point(main.player.global_position)
	check("safe_inside_no_poison",in_lane and lane_phase(0)=="safe" and not main.player.statuses.has("poison") and is_equal_approx(Game.hp,hp0))
	inspect_phase(0,"safe","damage_probe_safe")
	check("native_warning_begins",await wait_phase(0,"warning"))
	inspect_phase(0,"warning","damage_probe_warn")
	await frames(30)
	check("warning_middle_no_damage",lane_phase(0)=="warning" and not main.player.statuses.has("poison") and is_equal_approx(Game.hp,hp0))
	check("native_active_begins",await wait_phase(0,"active"))
	inspect_phase(0,"active","damage_probe_active")
	await frames(3)
	check("active_actual_body_poison_damage",lane_phase(0)=="active" and main.player.statuses.has("poison") and Game.hp<hp0 and not main.player.dead,[hp0,Game.hp,main.player.statuses.duplicate(true)])
	if not await walk_to(Vector2(350,500),BASIN,400):return
	# Existing poison may continue after leaving a lane; wait until it expires,
	# then remain just outside the active rectangle for a full native cycle.
	for k in 360:
		if not main.player.statuses.has("poison"):break
		await frames(1)
	var outside_hp:=Game.hp
	await frames(440)
	check("outside_bank_full_cycle_no_new_poison",not main.player.statuses.has("poison") and is_equal_approx(Game.hp,outside_hp) and not main.player.body_rect().intersects(RANGES[0]),[outside_hp,Game.hp,main.player.global_position])
	if not await safe_cross(0,true,"damage_probe_cross_to_second"):return
	if not await walk_to(Vector2(690,500),BASIN,700):return
	check("second_damage_real_safe_start",await wait_phase(1,"safe",true))
	var second_hp:=Game.hp
	if not await walk_to(Vector2(770,500),BASIN,400):return
	check("second_lane_safe_inside_no_poison",lane_phase(1)=="safe" and not main.player.statuses.has("poison") and is_equal_approx(Game.hp,second_hp))
	inspect_phase(1,"safe","second_probe_safe")
	check("second_lane_native_warning",await wait_phase(1,"warning"))
	inspect_phase(1,"warning","second_probe_warning")
	await frames(30)
	check("second_lane_warning_no_damage",lane_phase(1)=="warning" and not main.player.statuses.has("poison") and is_equal_approx(Game.hp,second_hp))
	check("second_lane_native_active",await wait_phase(1,"active"))
	inspect_phase(1,"active","second_probe_active")
	await frames(3)
	check("second_lane_active_actual_body_poison_damage",lane_phase(1)=="active" and main.player.statuses.has("poison") and Game.hp<second_hp and not main.player.dead,[second_hp,Game.hp,main.player.statuses.duplicate(true)])
	if not await walk_to(Vector2(690,500),BASIN,400):return
	for k in 360:
		if not main.player.statuses.has("poison"):break
		await frames(1)
	var second_outside:=Game.hp
	await frames(440)
	check("second_outside_full_cycle_no_new_poison",not main.player.statuses.has("poison") and is_equal_approx(Game.hp,second_outside) and not main.player.body_rect().intersects(RANGES[1]),[second_outside,Game.hp])
	check("poison_probe_campaign_unmodified",stage_snapshot()==original and Game.fight.is_empty())

func scenario_basin(cls:String)->void:
	var original:=parent_setup(cls)
	var coins:=money()
	var pots:=potions()
	var hp0:=Game.hp
	if not await parent_enter(cls):return
	var r:=basin()
	if not is_instance_valid(r):check(cls+"_missing_controller",false);return
	check(cls+"_old_record_no_seal",not Game.state.get("reedward_sealed",false) and r.crossed==[false,false] and Game.quest_target().get("pos",Vector2.ZERO).x>480)
	check(cls+"_distant_claim_denied",Game.quest_point_interact(BASIN,WARD).is_empty() and money()==coins and potions()==pots)
	if cls=="rogue":
		# Staged pre-existing unsealed save east of both lanes. This negative
		# case is intentionally not claimed as a physical entry route.
		main.goto_map(BASIN,Vector2(1080,500))
		await frames(48)
		check("staged_east_old_save_written",Game.try_save_game())
		check("staged_east_old_save_loaded",Game.load_game() and str(Game.state.get("map",""))==BASIN and not Game.state.get("reedward_sealed",false))
		main.goto_map(str(Game.state.get("map","")),Vector2(float(Game.state.get("x",1080)),float(Game.state.get("y",500))))
		await frames(48)
		r=basin()
		check("east_restore_no_crossing_witness",r.crossed==[false,false] and not Game.state.get("reedward_sealed",false))
		check("east_restore_native_ward_denied",await native_ward("east_negative") and not Game.state.get("reedward_sealed",false) and money()==coins and potions()==pots)
		# A return arrow must keep pointing to the west bank while the hero
		# is inside the missing first channel, rather than oscillate east.
		check("east_restore_compass_west_recovery",Game.quest_target().get("pos",Vector2.INF).x<380)
		if not await safe_cross(1,false,"east_restore_reverse2"):return
		if not await safe_cross(0,false,"east_restore_reverse1"):return
		check("east_restore_reverse_does_not_count",r.crossed==[false,false])
	if not await safe_cross(0,true,cls+"_first"):return
	check(cls+"_first_crossing_witness",r.crossed[0] and not r.crossed[1] and Game.quest_target().get("pos",Vector2.ZERO).x>820)
	if not await safe_cross(1,true,cls+"_second"):return
	check(cls+"_both_crossings_witness",r.crossed==[true,true] and Game.quest_target().get("pos")==Vector2(1080,500) and Game.objective().contains(Game.t("Seal the ward","مهرِ کرانه")))
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		check("block_ward_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_ward_native_rollback",await native_ward("failed_ward") and not Game.state.get("reedward_sealed",false) and money()==coins and potions()==pots and r.crossed==[true,true])
		check("unblock_ward_save",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_actual_ward_claim",await native_ward(cls) and Game.state.get("reedward_sealed",false)==true and money()==coins+10 and potions()==pots+1)
	await frames(8)
	check(cls+"_ward_no_replay",not Game.quest_point_available(BASIN,WARD) and Game.quest_point_interact(BASIN,WARD).is_empty() and money()==coins+10 and potions()==pots+1)
	check(cls+"_completion_local_exit",Game.quest_target().get("kind")=="exit" and Game.quest_target().get("pos",Vector2.INF).x<25 and main.hud.quest_l.text==Game.objective())
	for i in 2:inspect_phase(i,"sealed",cls+"_sealed_"+str(i))
	check(cls+"_all_safe_route_hp_story_unchanged",is_equal_approx(Game.hp,hp0) and not main.player.statuses.has("poison") and stage_snapshot()==original and Game.fight.is_empty(),[Game.hp,hp0,stage_snapshot()])
	# Live completed route west through both previously hazardous rectangles.
	if not await route_return(cls):return
	check(cls+"_campaign_target_restored",Game.quest_target().get("map")==PARENT and Game.quest_target().get("kind")=="boss" and stage_snapshot()==original,[Game.quest_target(),stage_snapshot()])
	check(cls+"_disk_completion_load",Game.load_game() and Game.state.get("reedward_sealed",false)==true and money()==coins+10 and potions()==pots+1)
	if not await parent_enter(cls+"_reentry"):return
	r=basin()
	check(cls+"_sealed_on_reentry_both_lanes",r.phases==["sealed","sealed"] and not Game.quest_point_available(BASIN,WARD))
	if not await walk_to(Vector2(430,500),BASIN,1100):return
	var still_hp:=Game.hp
	await frames(440)
	check(cls+"_sealed_lane_full_cycle_no_damage",r.phases==["sealed","sealed"] and not main.player.statuses.has("poison") and is_equal_approx(Game.hp,still_hp))
	if cls=="warrior":
		if not await walk_to(Vector2(770,500),BASIN,700):return
		var sealed_second_hp:=Game.hp
		await frames(440)
		check("second_sealed_lane_full_cycle_no_damage",r.phases==["sealed","sealed"] and not main.player.statuses.has("poison") and is_equal_approx(Game.hp,sealed_second_hp))
	if not await walk_to(Vector2(1080,500),BASIN,1500):return
	check(cls+"_repeat_visit_no_reward",Game.quest_point_interact(BASIN,WARD).is_empty() and money()==coins+10 and potions()==pots+1 and stage_snapshot()==original)
	check(cls+"_repeat_native_ward_absent",not is_instance_valid(main.player.near_npc) or main.player.near_npc.get_meta("point_id","")!=WARD)
