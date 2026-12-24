extends "res://tests/caravan_cargo_independent_qa.gd"
## Native mobile joystick and attack/Talk path; real timed freezes/melts.
## Parent ordinary roamers isolated only so the archive gate can be tested.
## No archive timer/door/ice/hero mutation during physical route. Save/load
## deliberately seeds one real previously occupied icy checkpoint.
const ArchiveArt=preload("res://scripts/fx/shrine_art.gd")
const ARCHIVE:="shrine_sanctum_icearchive"
const PARENT:="sanctum"
var sh:Node
var route_checks:=0

func precise(pos:Vector2,key:=ARCHIVE,limit:=1200)->bool:
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:joystick_touch(false);return false
	var ok:=false
	for i in limit:
		if main.world.key!=key or main.switching or get_tree().paused or main.player.dead:break
		var d:Vector2=pos-main.player.global_position
		if d.length()<0.85:ok=true;break
		var e:=InputEventScreenDrag.new()
		e.index=JOY_FINGER;e.position=pad.get_global_transform_with_canvas()*(pad.joy_origin+d.normalized()*52.0*clampf(d.length()/7.0,0.15,1.0))
		get_viewport().push_input(e,true)
		await frames(1)
	joystick_touch(false);await frames(3)
	return ok and pad.joy_id==-1 and main.player.joy==Vector2.ZERO

func path(points:Array,label:String)->bool:
	for pos:Vector2 in points:
		if not await precise(pos):
			check(label+"_walk",false,[pos,main.player.global_position,main.player.facing]);return false
		route_checks+=1
	return true

func action_tap(id:String)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var point:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	for down in [true,false]:
		var e:=InputEventScreenTouch.new();e.index=7;e.position=point;e.pressed=down
		get_viewport().push_input(e,true);await frames(2)
	return true

func face_and_attack(at:Vector2,d:Vector2,label:String)->bool:
	# Actual input stepping toward the target, with no direct facing write.
	if not await path([at-d*6,at],label):return false
	var before:int=main.player.swings
	var want:String="down" if d==Vector2.DOWN else "up" if d==Vector2.UP else "left" if d==Vector2.LEFT else "right"
	var tapped:=await action_tap("attack")
	await frames(40)
	var ok:bool=tapped and main.player.swings==before+1 and main.player.facing==want
	check(label+"_native_attack",ok,[main.player.facing,want,main.player.global_position,main.player.swings-before])
	return ok

func ice(c:Vector2i)->float:
	return float(sh.water.get(c,{}).get("ice",0.0))

func dry_body()->bool:
	for c in sh.water:
		if sh.water[c]["kind"]=="deep" and main.player.body_rect().intersects(sh.cell_rect(c)):return false
	return not main.world.wall_hit(main.player.body_rect().grow(-1))

func normalize_numbers(v:Variant)->Variant:
	if v is Dictionary:
		var out:Dictionary={}
		for k in v:out[k]=normalize_numbers(v[k])
		return out
	if v is Array:return v.map(func(a):return normalize_numbers(a))
	if v is float and is_equal_approx(v,round(v)):return int(round(v))
	return v

func story_snapshot()->Array:
	return normalize_numbers([Game.q(1),Game.q(2),Game.q(3),Game.brann(),Game.Ch2.st(),Game.shrines_done(),Game.state.get("sigils",{}).duplicate(true),Game.state.get("defeated",{}).duplicate(true)])

func parent_enter(label:String)->bool:
	main.goto_map(PARENT,Vector2(725,965))
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world and not n.boss:n.queue_free()
	await frames(45)
	var actual:=false
	for e in get_tree().get_nodes_in_group("exits"):
		if main.world.is_ancestor_of(e) and e.get_meta("to","")==ARCHIVE:actual=e.get_meta("rect")==Rect2(620,980,120,20)
	check(label+"_actual_parent_gate",actual)
	if not actual:return false
	var ok:=await cross_exit(Vector2.DOWN,ARCHIVE)
	sh=main.world.shrine if ok else null
	check(label+"_real_entry",ok and is_instance_valid(sh) and main.player.global_position.distance_to(Vector2(900,95))<2 and main.world.scene_file_path=="res://scenes/maps/"+ARCHIVE+".tscn",[main.world.key,main.player.global_position])
	return ok

func tablet_at(at:Vector2,label:String)->String:
	if not await path([at],label):return ""
	var n:Node=main.player.near_npc
	var ok:bool=is_instance_valid(n) and n.get_meta("id","")=="tablet"
	check(label+"_real_tablet",ok,[main.player.global_position,n.get_meta("id","") if is_instance_valid(n) else "missing"])
	if not ok:return ""
	if not await action_tap("talk"):return ""
	var line:String=" ".join(main.hud.dialogue.lines)
	check(label+"_tablet_dialogue",main.hud.dialogue.visible and not line.is_empty(),line)
	await finish_dialogue()
	return line

func frost_charge(at:Vector2,d:Vector2,label:String)->bool:
	if not await face_and_attack(at,d,label):return false
	var ok:bool=sh.frost_t>6.0 and sh.fire_t<=0.0
	check(label+"_frost_charge",ok,[sh.frost_t,sh.fire_t])
	return ok

func check_tablet(index:int,at:Vector2,label:String)->bool:
	var actual:=await tablet_at(at,label)
	var tabs:Array=Game.shrine_def(ARCHIVE).get("tablets",[])
	var expected:String=str(tabs[index][1] if Game.lang=="fa" else tabs[index][0]) if tabs.size()>index else ""
	check(label+"_own_text",actual==expected and not actual.is_empty(),[actual,expected])
	return actual==expected and not actual.is_empty()

func first_charge(label:String)->bool:
	if main.player.global_position.y<150:
		if not await path([Vector2(940,main.player.global_position.y),Vector2(940,200)],label):return false
	if not await path([Vector2(940,220),Vector2(820,255)],label):return false
	return await frost_charge(Vector2(808,276),Vector2.LEFT,label+"_north_crystal")

func freeze_hit(at:Vector2,d:Vector2,c:Vector2i,label:String)->bool:
	var old:=ice(c)
	if not await face_and_attack(at,d,label):return false
	# Native strikes never reset an already-live ice timer, preserving the
	# ordinary shrine rule. Reused ice must still have a safe travel window.
	var time_ok:bool=ice(c)>10 if old<=0 else ice(c)>4 and ice(c)<=old
	var ok:bool=time_ok and not main.world.wall_hit(sh.cell_rect(c).grow(-5))
	check(label+"_physically_frozen",ok,[c,old,ice(c)])
	return ok

func double_bridge(label:String,finish:=true)->bool:
	if not await path([Vector2(900,264)],label):return false
	if not await freeze_hit(Vector2(900,277),Vector2.DOWN,Vector2i(22,7),label+"_first_tile"):return false
	if not await freeze_hit(Vector2(900,317),Vector2.DOWN,Vector2i(22,8),label+"_second_tile"):return false
	if not await path([Vector2(900,342)],label):return false
	check(label+"_body_over_two_icy_cells",main.player.body_rect().intersects(sh.cell_rect(Vector2i(22,7))) and main.player.body_rect().intersects(sh.cell_rect(Vector2i(22,8))) and ice(Vector2i(22,7))>0 and ice(Vector2i(22,8))>0)
	if finish:
		if not await path([Vector2(900,395)],label):return false
		check(label+"_reaches_dry_far_shore",dry_body() and main.player.global_position.y>394,main.player.global_position)
	return true

func wait_thaw(label:String,hp:float)->bool:
	var saw_warning:=false
	var seen_rescue:=false
	var last_fraction:=1.0
	var warning_monotonic:=true
	var first_dry:Vector2=Vector2.ZERO
	for i in 1000:
		var t:=ice(Vector2i(22,7))
		if t>0 and t<3.5:
			saw_warning=true
			var f:float=ArchiveArt.archive_ice_warning_fraction(t,3.5)
			warning_monotonic=warning_monotonic and f>=0.0 and f<=last_fraction and is_equal_approx(f,t/3.5)
			last_fraction=f
		if t<=0.0 and dry_body():seen_rescue=true;first_dry=main.player.global_position;break
		await frames(1)
	check(label+"_actual_timed_warning_and_rescue",saw_warning and seen_rescue and first_dry.y<=280.0 and Game.hp==hp and not main.player.dead,[first_dry,Game.hp,hp,ice(Vector2i(22,8))])
	check(label+"_warning_meter_monotonic",saw_warning and warning_monotonic and last_fraction<0.03,[last_fraction,warning_monotonic])
	return saw_warning and seen_rescue

func follow_south_compass()->bool:
	await frames(24)
	var arrow:Node2D=main.world.fx.overlay.get_node("Compass")
	var start:Vector2=main.player.global_position
	var slides:=0
	var count:=0
	joystick_touch(true)
	for i in 800:
		if main.world.key!=ARCHIVE or main.switching or main.player.dead:break
		if main.player.get_slide_collision_count()>0:slides+=1
		joystick_drag(Vector2.from_angle(arrow.rotation));await frames(1);count+=1
	joystick_touch(false);await frames(50)
	var ok:bool=main.world.key==PARENT and slides==0 and main.player.global_position.distance_to(Vector2(725,965))<3
	check("actual_south_compass_avoids_tablet",ok,[start,main.player.global_position,slides,count,main.world.key])
	return ok

func engaged_gate_guard()->void:
	Game.new_game("warrior");Game.Tut.skip();main.player.revive()
	Game.set_q(1,"done");Game.set_q(2,"done");Game.set_q(3,"active")
	Game.state["defeated"]={"boss":true,"boss2":true}
	main.goto_map(PARENT,Vector2(725,965))
	var boss:Node=null
	for n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(n) or n.world!=main.world:continue
		if n.type=="arbiter":boss=n
		else:n.queue_free()
	await frames(45)
	check("guard_actual_arbiter_exists",is_instance_valid(boss) and not boss.dead and boss.center().distance_to(main.player.global_position)>400)
	if not is_instance_valid(boss):return
	# The old local arena-distance guard is insufficient at this portal;
	# stage the engagement flag only to isolate the new exit condition.
	boss.engaged=true;boss.set_physics_process(false)
	var q:=story_snapshot()
	check("engaged_arbiter_cannot_escape_through_archive",not await cross_exit(Vector2.DOWN,ARCHIVE) and main.world.key==PARENT and story_snapshot()==q)
	boss.engaged=false

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1);Game.set_setting("compass",1)
	await engaged_gate_guard()
	for cls in ["warrior","mage","rogue","paladin"]:
		await archive_route(cls)
	check("all_four_clauses_executed",results.has("warrior_one_time_claim") and results.has("mage_one_time_claim") and results.has("rogue_one_time_claim") and results.has("paladin_one_time_claim"),route_checks)
	printerr("ICE_ARCHIVE_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func archive_route(cls:String)->void:
	seed(4817);Game.new_game(cls);Game.Tut.skip();main.player.revive()
	Game.set_q(1,"done");Game.set_q(2,"done");Game.set_q(3,"active")
	Game.state["defeated"]={"boss":true,"boss2":true};Game.state["brann"]="done"
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en");Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)
	var story:=story_snapshot();var coins:=money()
	if not await parent_enter(cls):return
	var hp:=Game.hp
	check(cls+"_initial_gate_locked",not sh.door_open and not sh.altar_ready() and sh.water.size()==18 and main.world.wall_hit(sh.cell_rect(Vector2i(22,7)).grow(-5)))
	# Near-physical north bank. No unfrozen crossing or unearned claim.
	if not await path([Vector2(940,95)],cls+"_tablet1"):return
	if not await check_tablet(0,Vector2(940,156),cls+"_tablet1"):return
	if not await path([Vector2(940,190),Vector2(900,225),Vector2(900,277)],cls+"_unfrozen_bank"):return
	joystick_touch(true);joystick_drag(Vector2.DOWN);await frames(35);joystick_touch(false);await frames(4)
	check(cls+"_unfrozen_physically_blocks",main.player.global_position.y<=280.2 and dry_body() and ice(Vector2i(22,7))==0.0,main.player.global_position)
	main._shrine_altar()
	check(cls+"_before_door_no_claim",money()==coins and not Game.shrine(ARCHIVE).get("claimed",false))
	if not await first_charge(cls):return
	if cls=="warrior":
		if not await double_bridge(cls+"_expiry_attempt",false):return
		if not await wait_thaw(cls,hp):return
		# Failed crossing cannot trap a traveler; use the actual north stair
		# and return from the corrected dry old-map destination.
		if not await path([Vector2(940,220),Vector2(940,95),Vector2(900,95)],"north_retreat"):return
		check("actual_north_retreat",await cross_exit(Vector2.UP,PARENT) and main.player.global_position.distance_to(Vector2(725,965))<3 and not main.world.on_ice(main.player.body_rect()) and not main.player.statuses.has("freeze"))
		if main.world.key!=PARENT:return
		for n in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(n) and n.world==main.world and not n.boss:n.queue_free()
		await frames(6)
		check("native_return_after_north_retreat",await cross_exit(Vector2.DOWN,ARCHIVE))
		if main.world.key!=ARCHIVE:return
		sh=main.world.shrine
		check("north_retreat_resets_unfrozen_not_progress",ice(Vector2i(22,7))==0.0 and ice(Vector2i(22,8))==0.0 and not sh.door_open and money()==coins and Game.hp==hp)
		if not await first_charge(cls+"_retry"):return
	if cls=="mage":
		if not await double_bridge(cls+"_unsafe_save",false):return
		var unsafe:Vector2=main.player.global_position
		Game.state["x"]=unsafe.x;Game.state["y"]=unsafe.y
		check(cls+"_save_real_ice_position",Game.try_save_game() and Game.load_game())
		main.goto_map(ARCHIVE,Vector2(float(Game.state["x"]),float(Game.state["y"])));await frames(45);sh=main.world.shrine
		check(cls+"_load_recovers_dry_no_forward",dry_body() and main.player.global_position.y<=280 and Game.hp==hp and ice(Vector2i(22,7))==0.0,main.player.global_position)
		if not await first_charge(cls+"_reload_retry"):return
	if not await double_bridge(cls+"_cross_first"):return
	if cls=="warrior":
		# Return source must remain genuinely usable after the first water thaws.
		await frames(900)
		check("far_bank_stays_dry_after_thaw",dry_body() and ice(Vector2i(22,7))==0.0 and ice(Vector2i(22,8))==0.0 and Game.hp==hp)
		if not await frost_charge(Vector2(992,396),Vector2.RIGHT,"far_return_crystal"):return
		if not await path([Vector2(900,404)],"reverse_bridge"):return
		if not await freeze_hit(Vector2(900,395),Vector2.UP,Vector2i(22,8),"reverse_south_tile"):return
		if not await freeze_hit(Vector2(900,355),Vector2.UP,Vector2i(22,7),"reverse_north_tile"):return
		if not await path([Vector2(900,274)],"reverse_shore"):return
		check("reverse_safe_north",dry_body() and Game.hp==hp)
		if not await first_charge("reverse_retry"):return
		if not await double_bridge("reverse_cross_again"):return
	# Western passage: actual ordinary attacks activate the frost stand,
	# one short bridge to the refuge, wait out the frost, then recharge.
	if not await path([Vector2(900,410),Vector2(650,520),Vector2(540,520)],cls+"_west"):return
	if not await check_tablet(1,Vector2(540,555),cls+"_tablet2"):return
	if not await path([Vector2(540,520),Vector2(450,520),Vector2(400,590),Vector2(298,560)],cls+"_west"):return
	if not await frost_charge(Vector2(288,596),Vector2.LEFT,cls+"_west_crystal"):return
	if not await path([Vector2(400,586)],cls+"_island_bank"):return
	if not await freeze_hit(Vector2(400,597),Vector2.DOWN,Vector2i(10,15),cls+"_island_bridge"):return
	if not await path([Vector2(400,690)],cls+"_island"):return
	check(cls+"_dry_island",dry_body(),main.player.global_position)
	await frames(600)
	check(cls+"_island_safe_wait",dry_body() and sh.frost_t<=0 and Game.hp==hp and not main.player.dead,[main.player.global_position,Game.hp])
	if not await frost_charge(Vector2(368,676),Vector2.LEFT,cls+"_island_recharge"):return
	if not await path([Vector2(400,710)],cls+"_south_bank"):return
	if not await freeze_hit(Vector2(400,717),Vector2.DOWN,Vector2i(10,18),cls+"_second_bridge"):return
	if not await path([Vector2(400,800)],cls+"_south_shore"):return
	check(cls+"_south_shore_dry",dry_body())
	# Fire and melt. A native non-fire strike does not clear the wall.
	if not await path([Vector2(400,940),Vector2(1340,940)],cls+"_heat_room"):return
	if not await check_tablet(2,Vector2(1340,936),cls+"_tablet3"):return
	if not await path([Vector2(1340,994)],cls+"_heat_room"):return
	if not await face_and_attack(Vector2(1340,994),Vector2.DOWN,cls+"_cold_wall"):return
	check(cls+"_cold_wall_blocks",sh.by_id["icewall_1"]["on"] and main.world.wall_hit(sh.by_id["icewall_1"]["rect"].grow(-5)))
	if not await path([Vector2(1340,940),Vector2(1248,940)],cls+"_source_approach"):return
	if not await face_and_attack(Vector2(1248,997),Vector2.LEFT,cls+"_source"):return
	check(cls+"_fire_charge",sh.fire_t>7 and sh.frost_t<=0,[sh.fire_t,sh.frost_t])
	var gate_x:float=1295.0 if cls=="mage" else 1340.0
	var wall_id:String="icewall_0" if cls=="mage" else "icewall_1"
	if not await path([Vector2(gate_x,984)],cls+"_melt_approach"):return
	if cls=="warrior":
		var melt_tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("melt_save_block",DirAccess.make_dir_absolute(melt_tmp)==OK)
		if not await face_and_attack(Vector2(1340,994),Vector2.DOWN,"melt_failed_save"):return
		check("melt_save_rollback",sh.by_id["icewall_1"]["on"] and main.world.wall_hit(sh.by_id["icewall_1"]["rect"].grow(-5)) and "icewall_1" not in Game.shrine(ARCHIVE).get("melted",[]))
		check("melt_save_unblock",DirAccess.remove_absolute(melt_tmp)==OK)
	if not await face_and_attack(Vector2(gate_x,994),Vector2.DOWN,cls+"_melt"):return
	check(cls+"_melted_real_collision",not sh.by_id[wall_id]["on"] and not main.world.wall_hit(sh.by_id[wall_id]["rect"].grow(-5)),[sh.by_id[wall_id]["melt"],Game.shrine(ARCHIVE).get("melted",[])])
	if cls=="mage":
		check("melt_checkpoint_load",Game.load_game() and "icewall_0" in Game.shrine(ARCHIVE).get("melted",[]))
		main.goto_map(ARCHIVE,Vector2(float(Game.state["x"]),float(Game.state["y"])));await frames(45);sh=main.world.shrine
		check("persisted_one_melt_only",not sh.by_id["icewall_0"]["on"] and sh.by_id["icewall_1"]["on"] and sh.by_id["icewall_2"]["on"] and not sh.door_open and dry_body(),[Game.shrine(ARCHIVE).get("melted",[]),sh.by_id["icewall_0"]["on"],sh.by_id["icewall_1"]["on"],sh.by_id["icewall_2"]["on"],main.player.global_position,dry_body()])
		if not await path([Vector2(1300,994),Vector2(1300,1080)],"single_lane_cross"):return
	if not await path([Vector2(1340,1080),Vector2(1340,1156)],cls+"_closed_door"):return
	joystick_touch(true);joystick_drag(Vector2.RIGHT);await frames(45);joystick_touch(false);await frames(4)
	check(cls+"_closed_door_collision",not sh.door_open and main.player.global_position.x<1400 and main.world.wall_hit(sh.by_id["door"]["rect"].grow(-5)),main.player.global_position)
	if not await path([Vector2(1340,1157),Vector2(1340,1185)],cls+"_plate_approach"):return
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		check("door_save_block",DirAccess.make_dir_absolute(tmp)==OK)
		if not await path([Vector2(1300,1185)],cls+"_plate_failure"):return
		check("door_save_rollback",not sh.door_open and not Game.shrine(ARCHIVE).get("door",false))
		check("door_save_unblock",DirAccess.remove_absolute(tmp)==OK)
		if not await path([Vector2(1340,1185)],cls+"_step_off"):return
	if not await path([Vector2(1300,1185)],cls+"_plate"):return
	check(cls+"_actual_plate_door",sh.door_open and Game.shrine(ARCHIVE).get("door",false) and not main.world.wall_hit(sh.by_id["door"]["rect"].grow(-5)))
	main._shrine_altar()
	check(cls+"_distant_altar_after_door_denied",money()==coins and not Game.shrine(ARCHIVE).get("claimed",false))
	if not await path([Vector2(1340,1185),Vector2(1340,1157),Vector2(1470,1157),Vector2(1504,1157)],cls+"_altar"):return
	var n:Node=main.player.near_npc
	check(cls+"_actual_altar_context",is_instance_valid(n) and n.get_meta("id","")=="altar",main.player.global_position)
	if not is_instance_valid(n):return
	if cls=="warrior":
		check("reward_save_block",DirAccess.make_dir_absolute(tmp)==OK)
		check("reward_save_rollback",await action_tap("talk") and not Game.shrine(ARCHIVE).get("claimed",false) and money()==coins and sh.altar_ready())
		check("reward_save_unblock",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_one_time_claim",await action_tap("talk") and Game.shrine(ARCHIVE).get("claimed",false) and money()==coins+20 and not main.hud.dialogue.choosing(),[coins,money()])
	check(cls+"_duplicate_denied",await action_tap("talk") and money()==coins+20)
	check(cls+"_story_preserved",story_snapshot()==story and Game.hp==hp and not main.player.dead,[story_snapshot(),story,Game.hp,hp])
	if not await path([Vector2(1460,1157),Vector2(1460,1190)],cls+"_return_stair"):return
	if not await check_tablet(3,Vector2(1460,1235),cls+"_tablet4"):return
	if cls=="paladin":
		if not await path([Vector2(1460,1157),Vector2(1504,1157)],"compass_start_after_tablet"):return
		if not await follow_south_compass():return
	else:
		if not await path([Vector2(1460,1255)],cls+"_return_stair"):return
		if not await cross_exit(Vector2.DOWN,PARENT):
			check(cls+"_actual_south_return",false);return
	check(cls+"_actual_south_return",main.player.global_position.distance_to(Vector2(725,965))<3 and not main.world.on_ice(main.player.body_rect()) and not main.player.statuses.has("freeze"),[main.world.key,main.player.global_position])
	check(cls+"_disk_persist",Game.load_game() and Game.shrine(ARCHIVE).get("claimed",false) and money()==coins+20 and story_snapshot()==story)
	if not await parent_enter(cls+"_after_return"):return
	check(cls+"_durable_completion",sh.door_open and not sh.altar_ready() and Game.shrine(ARCHIVE).get("claimed",false) and money()==coins+20)
