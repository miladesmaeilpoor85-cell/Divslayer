extends "res://tests/caravan_cargo_independent_qa.gd"
## Real native simulated touch, actual existing King and timed ridge vent.
## Chapter2 checkpoint staging only; ordinary mobs isolated for geometry,
## and separate full-population combat case for broad quarry.
const MAP:="peaks"
const NORTH_VENT:=Rect2(1540,180,80,140)
const SPRING:=Vector2(2080,475)
const VALVE:=Vector2(820,190)
var king:Node
var ctl:Node
var physical_steps:=0

func population()->Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(n):return is_instance_valid(n) and n.world==main.world and not n.dead)

func setup_profile(cls:String)->void:
	seed(123)
	Game.new_game(cls);Game.Tut.skip();Game.set_q(1,"done");Game.set_q(2,"active");Game.state["defeated"]={"boss":true}
	Game.state["level"]=8;Game.state["weapon"]=3;Game.state["armor"]=2;Game.state["potions"]=6;Game.state["gold"]=300
	# A staged previously-seen boss-card checkpoint; ordinary engagement is live.
	Game.v18()["seen"]["boss2"]=true
	main.player.revive();main.player.refresh_look()
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en");Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)

func bind_king()->bool:
	king=null
	var count:=0
	for e in population():
		if e.type=="boss2":king=e;count+=1
	return count==1 and is_instance_valid(king)

func isolate_ordinary()->void:
	for e in population():
		if not e.boss:e.queue_free()
	await frames(3)

func enter_peaks(live:=false)->bool:
	main.goto_map("forest",Vector2(1030,445));await isolate_ordinary();await frames(45)
	var entered:=await cross_exit(Vector2.RIGHT,MAP)
	if entered and not live:await isolate_ordinary()
	return entered

func action_tap(id:String,hold_frames:=2)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new();down.index=8;down.position=pos;down.pressed=true
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(8,"")==id
	await frames(hold_frames)
	var up:=InputEventScreenTouch.new();up.index=8;up.position=pos;up.pressed=false
	get_viewport().push_input(up,true);await frames(3)
	return ok

func path(points:Array,label:String)->bool:
	for p:Vector2 in points:
		if not await walk_to(p,MAP):check(label+"_walk",false,[p,main.player.global_position,Game.hp,main.world.key]);return false
		physical_steps+=1
	return true

func marker_at(id:String,feet:Vector2,label:String)->bool:
	if not await path([feet],label):return false
	var n:Node=main.player.near_npc
	var ok:bool=is_instance_valid(n) and n.get_meta("point_id","")==id and n.scene_file_path.ends_with(id+".tscn")
	check(label+"_native_marker",ok,[main.player.global_position,n.scene_file_path if is_instance_valid(n) else "missing"])
	return ok

func read_vent()->Dictionary:
	for v in main.world.hazard_layer.vents:
		if v["rect"]==NORTH_VENT:return v
	return {}

func phase_fraction()->float:
	var v:=read_vent()
	return fmod(main.world.hazard_layer.lava_t+float(v.get("offset",0.0)),float(v.get("period",4.8)))/float(v.get("period",4.8))

func wait_early_cold()->bool:
	for i in 420:
		var v:=read_vent()
		if not v.is_empty() and not v["hot"] and not v["warn"] and phase_fraction()<0.17:return true
		await frames(1)
	return false

func cold_cross(east:bool,label:String)->bool:
	var start:=Vector2(1518,275) if east else Vector2(1640,275)
	var goal:=Vector2(1640,275) if east else Vector2(1518,275)
	if not await path([start],label+"_bank"):return false
	var v:=read_vent()
	check(label+"_safe_bank",not v.is_empty() and not main.player.body_rect().intersects(NORTH_VENT))
	var hp:=Game.hp
	if not await wait_early_cold():check(label+"_cold_window",false);return false
	var ph:=phase_fraction()
	var walked:=await walk_to(goal,MAP,260)
	check(label+"_native_cold_cross",walked and not main.player.body_rect().intersects(NORTH_VENT) and Game.hp==hp,[ph,phase_fraction(),main.player.global_position,Game.hp,hp])
	return walked

func route_to_spring(north:bool,label:String)->bool:
	if not await path([Vector2(725,870),Vector2(1080,870),Vector2(1080,795)],label+"_old_route"):return false
	if north:
		if not await path([Vector2(1080,300),Vector2(1100,300),Vector2(1220,300),Vector2(1350,270)],label+"_north"):return false
		if not await cold_cross(true,label):return false
		return await path([Vector2(1800,275),Vector2(1840,300),Vector2(2000,475),SPRING],label+"_spring")
	return await path([Vector2(1230,795),Vector2(1330,780),Vector2(1450,795),Vector2(1660,795),Vector2(1840,760),Vector2(1840,680),Vector2(2050,680),SPRING],label+"_south")

func return_to_valve(north:bool,label:String)->bool:
	if north:
		if not await path([Vector2(2000,475),Vector2(1840,300),Vector2(1800,275)],label+"_return_north"):return false
		if not await cold_cross(false,label+"_return"):return false
		if not await path([Vector2(1350,270),Vector2(1220,300),Vector2(1100,300)],label+"_west"):return false
	else:
		if not await path([Vector2(2050,680),Vector2(1840,680),Vector2(1840,760),Vector2(1660,795),Vector2(1450,795),Vector2(1330,780),Vector2(1230,795),Vector2(1080,795),Vector2(1080,300),Vector2(1100,300)],label+"_return_south"):return false
	return await path([Vector2(1000,300),Vector2(972,260),Vector2(850,260),VALVE],label+"_valve")

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	Game.set_setting("sound",false);Game.set_setting("music",false);Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:await case(cls)
	await hot_vent_probe()
	await alternate_geometry()
	await full_south_live()
	await old_interior_gate()
	await edge_checkpoints()
	await scope_cases()
	printerr("PEAKS_QUENCH_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}));get_tree().quit(0 if fails.is_empty() else 1)

func case(cls:String)->void:
	setup_profile(cls)
	var north:=cls in ["warrior","rogue"]
	check(cls+"_actual_forest_gate",await enter_peaks() and main.player.global_position.distance_to(Vector2(573,890))<3)
	if main.world.key!=MAP:return
	check(cls+"_expanded_peaks_scene",main.world.scene_file_path=="res://scenes/maps/peaks.tscn" and main.world.size==Vector2(2250,920))
	check(cls+"_one_king_waiting_at_home",bind_king() and not king.engaged and king.global_position.distance_to(Vector2(588,186))<1)
	if not is_instance_valid(king):return
	var hp:=Game.hp;var gold:=money();var xp:=int(Game.state.get("xp",0))
	if cls=="rogue":await tap_sneak()
	if not await route_to_spring(north,cls):return
	check(cls+"_spring_path_safe",Game.hp==hp and not king.engaged and Game.fight.is_empty() and king.global_position.distance_to(Vector2(588,186))<1,[Game.hp,hp,king.global_position])
	ctl=main.world.get("peaks_quench")
	check(cls+"_authored_controller",is_instance_valid(ctl) and ctl.scene_file_path=="res://scenes/stages/controllers/peaks_quench.tscn" and not ctl.closed and not ctl.used and not Game.peaks_quench_charged() and not Game.quest_point_available(MAP,"peaks_quench_valve"))
	if not is_instance_valid(ctl):return
	check(cls+"_spring_marker",await marker_at("peaks_quench_spring",SPRING,cls+"_spring"))
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		check("spring_block_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("spring_atomic_rollback",await action_tap("talk") and not Game.peaks_quench_charged() and money()==gold and int(Game.state.get("xp",0))==xp)
		check("spring_unblock_save",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_actual_spring_charge",await action_tap("talk") and Game.peaks_quench_charged() and Game.q(2)=="active" and money()==gold and int(Game.state.get("xp",0))==xp)
	check(cls+"_repeat_spring_no_reward",await action_tap("talk") and Game.peaks_quench_charged() and money()==gold and int(Game.state.get("xp",0))==xp)
	check(cls+"_remote_valve_rejected",Game.quest_point_interact(MAP,"peaks_quench_valve").is_empty() and not ctl.used)
	if cls=="mage":
		check("actual_spring_disk_reload",Game.load_game() and Game.peaks_quench_charged() and Game.q(2)=="active")
		main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])));await isolate_ordinary();await frames(45)
		ctl=main.world.get("peaks_quench")
		check("spring_reload_no_premature_king",bind_king() and not king.engaged and not ctl.closed and not ctl.used and Game.peaks_quench_charged() and main.player.global_position.distance_to(SPRING)<8)
	if not await return_to_valve(north,cls):return
	check(cls+"_live_king_engagement",king.engaged and ctl.closed and ctl.king==king and Game.fight.get("type","")=="boss2")
	if not king.engaged:return
	check(cls+"_both_native_gate_bodies",main.world.wall_hit(Rect2(1152,200,26,180)) and main.world.wall_hit(Rect2(1152,740,26,80)) and ctl.gates[0].collision_layer==1 and ctl.gates[1].collision_layer==1)
	if not await marker_at("peaks_quench_valve",VALVE,cls+"_valve"):return
	# Stay near the valve and observe actual King movement/heat; no direct AI state setters.
	var pre_hp:float=king.hp
	for i in 780:
		if main.player.dead or king.dead:break
		if king.global_position.distance_to(VALVE)<=140.0 and king.heat>25.0 and king.vent<=0.0:break
		if Game.hp<Game.max_hp()*0.45 and potions()>0 and i%18==0:await action_tap("potion")
		await frames(1)
	check(cls+"_actual_lured_armored_king",not main.player.dead and king.global_position.distance_to(VALVE)<=140.0 and king.armor and king.vent<=0.0 and king.heat>25.0,[king.global_position,king.heat,king.vent,king.armor,Game.hp])
	if main.player.dead:return
	var before_heat:float=king.heat
	var before_hp:float=king.hp
	check(cls+"_native_valve_cools_without_damage",await action_tap("talk") and ctl.used and king.vent>0.0 and not king.armor and king.heat==0.0 and king.hp==before_hp and money()==gold and Game.q(2)=="active",[before_heat,king.heat,king.vent,king.hp,before_hp,Game.hp])
	if not ctl.used:return
	var before_vent:float=king.vent
	check(cls+"_duplicate_valve_denied",await action_tap("talk") and ctl.used and king.vent<=before_vent and king.hp==before_hp)
	await attack_open_king(cls)
	if cls=="warrior" and not main.player.dead:
		await gate_probe(cls)


func attack_open_king(label:String)->void:
	var p:Node=main.player
	var hp0:float=king.hp
	var hit:=false
	var open_hit:=false
	joystick_touch(true)
	for i in 420:
		if p.dead or king.dead or not is_instance_valid(king):break
		var d:Vector2=king.center()-p.pc()
		if d.length()>60.0:joystick_drag(d)
		else:joystick_drag(Vector2.ZERO)
		if p.atk_cd<=0.0 and p._pending_attack.is_empty() and d.length()<80.0:
			var old:float=king.hp
			var exposed:bool=not king.armor and king.vent>0.0
			await action_tap("attack",2);await frames(12)
			if king.hp<old:hit=true;open_hit=open_hit or exposed
		if label=="mage" and Game.mp>4.0 and i%60==0 and d.length()<250.0:
			var old:float=king.hp;var exposed:bool=not king.armor and king.vent>0.0
			await action_tap("skill1",2);await frames(20)
			if king.hp<old:hit=true;open_hit=open_hit or exposed
		if Game.hp<Game.max_hp()*0.45 and potions()>0 and i%18==0:await action_tap("potion")
		if open_hit:break
		await frames(1)
	joystick_touch(false);await frames(3)
	check(label+"_actual_attack_during_opening",hit and open_hit and king.hp<hp0,[hp0,king.hp,king.vent,Game.hp])

func gate_probe(label:String)->void:
	if not await path([Vector2(850,260),Vector2(972,260),Vector2(1080,300),Vector2(1120,300)],label+"_gate_probe"):return
	joystick_touch(true);joystick_drag(Vector2.RIGHT)
	var slides:=0
	for i in 45:
		if main.player.dead:break
		await frames(1);slides+=main.player.get_slide_collision_count()
	joystick_touch(false);await frames(3)
	check(label+"_actual_closed_gate_blocks_body",ctl.closed and slides>0 and main.player.global_position.x<=1137.5 and main.world.key==MAP,[main.player.global_position,slides,king.global_position,Game.hp])
	# Stay within the old area until native armour reforms (no timer mutation).
	for i in 900:
		if main.player.dead or king.dead or (king.vent<=0.0 and king.armor):break
		if Game.hp<Game.max_hp()*0.45 and potions()>0 and i%18==0:await action_tap("potion")
		await frames(1)
	check(label+"_native_vent_expires_armour_reforms",not main.player.dead and king.vent<=0.0 and king.armor and king.heat>25.0,[king.heat,king.vent,king.armor,Game.hp])
	if main.player.dead:return
	# Explicit staged lethal damage only to exercise genuine native defeat callback;
	# the earlier attacks/valve were real combat. This is not a full boss-win claim.
	var gold0:=money()
	king.hurt(king.hp*4.0+10.0,false,Vector2.ZERO,true)
	await frames(6)
	check("staged_native_king_defeat_opens_both_gates",Game.is_defeated("boss2") and Game.q(2)=="complete" and Game.fight.is_empty() and not ctl.closed and ctl.gates[0].collision_layer==0 and ctl.gates[1].collision_layer==0 and not main.world.wall_hit(Rect2(1152,200,26,180)) and not main.world.wall_hit(Rect2(1152,740,26,80)) and money()>gold0,[Game.q(2),money()-gold0])
	check("post_victory_native_seam_cross",await walk_to(Vector2(1220,300),MAP) and main.player.global_position.x>1200 and not Game.quest_point_available(MAP,"peaks_quench_valve"))

func hot_vent_probe()->void:
	setup_profile("paladin")
	if not await enter_peaks():check("hot_probe_entry",false);return
	if not await path([Vector2(725,870),Vector2(1080,870),Vector2(1080,795),Vector2(1080,300),Vector2(1100,300),Vector2(1220,300),Vector2(1350,270),Vector2(1518,275)],"hot_probe_route"):return
	var hp0:=Game.hp
	# Stay on dry bank for an entire native cycle; actual warn/hot seen safely.
	var warn:=false;var hot:=false
	for i in 300:
		var v:=read_vent();warn=warn or bool(v.get("warn",false));hot=hot or bool(v.get("hot",false));await frames(1)
	check("actual_dry_bank_all_phases_safe",warn and hot and Game.hp==hp0 and not main.player.body_rect().intersects(NORTH_VENT))
	# Enter in a late cold window and witness warning before eruption.
	for i in 420:
		var ph:=phase_fraction()
		if ph>0.38 and ph<0.44:break
		await frames(1)
	if not await path([Vector2(1580,275)],"hot_probe_enter"):return
	check("actual_inside_vent_before_heat",main.player.body_rect().intersects(NORTH_VENT) and Game.hp==hp0)
	for i in 90:
		if bool(read_vent().get("warn",false)):break
		await frames(1)
	check("actual_warning_non_damaging",bool(read_vent().get("warn",false)) and Game.hp==hp0)
	check("actual_paladin_fire_cast",await action_tap("shove",1) and main.player.fire_t>0.0)
	var fire_hp:=Game.hp
	var saw_hot:=false
	for i in 100:
		saw_hot=saw_hot or bool(read_vent().get("hot",false))
		if Game.hp<fire_hp:break
		await frames(1)
	check("raw_hot_vent_hurts_fire_walk",saw_hot and Game.hp<fire_hp and main.player.fire_t>0.0 and not main.player.dead,[fire_hp,Game.hp,main.player.fire_t,phase_fraction()])
	if not await path([Vector2(1640,275)],"hot_probe_exit"):return
	await frames(180)
	var after:=Game.hp
	await frames(300)
	check("no_further_vent_damage_on_dry_bank",Game.hp==after and not main.player.body_rect().intersects(NORTH_VENT))

func nearest_ordinary(radius:float)->Node:
	var best:Node
	var dist:=radius
	for e in population():
		if e.boss:continue
		var d:float=e.global_position.distance_to(main.player.global_position)
		if d<dist and e.alert:best=e;dist=d
	return best

func live_leg(goal:Vector2,label:String)->bool:
	var p:Node=main.player
	joystick_touch(true)
	var ok:=false
	for i in 1600:
		if p.dead or main.world.key!=MAP or king.engaged:break
		var e:=nearest_ordinary(240.0)
		var dest:Vector2=goal-p.global_position
		if not is_instance_valid(e) and dest.length()<7:ok=true;break
		var d:Vector2=dest
		if is_instance_valid(e):
			d=e.center()-p.pc()
			if d.length()<55.0:
				joystick_drag(Vector2.ZERO)
				if p.atk_cd<=0.0 and p._pending_attack.is_empty():await action_tap("attack",2)
				if p.shove_cd<=0.0 and p.stamina>35:await action_tap("shove",1)
			else:joystick_drag(d)
		else:joystick_drag(d)
		if Game.hp<Game.max_hp()*0.5 and potions()>0 and i%20==0:await action_tap("potion")
		await frames(1)
	joystick_touch(false);await frames(3)
	if not ok:check(label+"_live_leg",false,[goal,p.global_position,Game.hp,king.engaged])
	return ok

func full_south_live()->void:
	setup_profile("paladin")
	if not await enter_peaks(true):check("full_south_entry",false);return
	if not bind_king():check("full_south_king",false);return
	var old_population:=population().size();var new_population:=0
	var new_deaths:Array=[0]
	for e in population():
		if e.home.x>1150:
			new_population+=1
			e.normal_defeat_completed.connect(func():new_deaths[0]+=1,CONNECT_ONE_SHOT)
	check("full_south_population",old_population>=10 and new_population==3,[old_population,new_population])
	var hp0:=Game.hp;var xp0:=int(Game.state.get("xp",0));var coins:=money()
	for goal:Vector2 in [Vector2(725,870),Vector2(1080,870),Vector2(1080,795),Vector2(1230,795),Vector2(1330,780),Vector2(1450,795),Vector2(1660,795),Vector2(1840,760),Vector2(1840,680),Vector2(2050,680),SPRING]:
		if not await live_leg(goal,"south_full"):return
	check("full_south_actual_new_combat",not main.player.dead and new_deaths[0]>=2 and money()>coins and not king.engaged and Game.q(2)=="active",[old_population,population().size(),new_deaths[0],hp0,Game.hp,coins,money(),xp0,int(Game.state.get("xp",0))])
	if not await marker_at("peaks_quench_spring",SPRING,"south_full"):return
	var earned:=money();var xp:=int(Game.state.get("xp",0))
	check("full_south_real_spring_no_free_loot",await action_tap("talk") and Game.peaks_quench_charged() and money()==earned and int(Game.state.get("xp",0))==xp and not king.engaged)
	Game.start_ng()
	check("actual_ng_resets_optional_channel",not Game.peaks_quench_charged() and Game.q(2)=="not_started" and money()==earned)

func old_interior_gate()->void:
	setup_profile("warrior")
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.state["defeated"]={"boss":true,"boss2":true,"matriarch":true}
	Game.Ch2.set_step("done");Game.Ch3.set_step("jewels")
	if not await enter_peaks():check("old_interior_entry",false);return
	check("old_defeated_king_not_respawned",not bind_king() and not Game.quest_point_available(MAP,"peaks_quench_spring"))
	if not await path([Vector2(725,870),Vector2(1080,870),Vector2(1080,665),Vector2(1100,625)],"old_damavand_route"):return
	var left:=await cross_exit(Vector2.RIGHT,"damavand")
	check("old_interior_damavand_gate",left and main.player.global_position.distance_to(Vector2(47,660))<3,[main.world.key,main.player.global_position])
	if not left:return
	await isolate_ordinary()
	var returned:=await cross_exit(Vector2.LEFT,MAP)
	check("old_damavand_return_anchor",returned and main.player.global_position.distance_to(Vector2(1113,660))<3,[main.world.key,main.player.global_position])

func scope_cases()->void:
	setup_profile("warrior")
	Game.rehearsal=true;main.goto_map(MAP,Vector2(573,890));await frames(20)
	check("rehearsal_original_bounds_and_no_extra_actor",main.world.size==Vector2(1150,920) and not is_instance_valid(main.world.get("peaks_quench")) and main.world.hazard_layer.vents.is_empty() and main.world.hazards.size()==4 and not main.world.get_node("GroundEast").visible and not main.world.get_node("GroundEastApproach").visible)
	Game.rehearsal=false
	# Existing genuine Rush start; staged first-boss lethal callback advances to King memory.
	Game.Ch2.set_step("done");main.goto_map("sanctum",Vector2(613,590));await frames(30);main.start_rush()
	for i in 300:
		if main.world.key=="dungeon" and main.world.rush:break
		await frames(1)
	var first:Node
	for e in get_tree().get_nodes_in_group("bosses"):
		if e.world==main.world:first=e;break
	if not is_instance_valid(first):check("rush_first_memory",false);return
	first.die()
	for i in 900:
		if main.world.key==MAP and main.world.rush:break
		await frames(1)
	check("rush_king_original_scene_geometry",main.world.key==MAP and main.world.rush and main.world.scene_file_path=="res://scenes/rush_memories/boss2.tscn" and main.world.size==Vector2(1150,920) and not is_instance_valid(main.world.get("peaks_quench")) and main.world.hazards.size()==4 and main.world.hazard_layer.vents.is_empty() and not main.world.get_node("GroundEast").visible and not main.world.get_node("GroundEastApproach").visible and bind_king(),[main.world.key,main.world.size])
	if is_instance_valid(main.rush_run):main.rush_run.abort()

func edge_checkpoints()->void:
	setup_profile("warrior")
	Game.set_q(2,"done");Game.state["defeated"]={"boss":true,"boss2":true}
	# Valid old clamp edge (x=1150-13) outside old interior portals; one
	# malformed legacy coordinate intersects the newly authored seam.
	for requested:Vector2 in [Vector2(1137,100),Vector2(1137,500),Vector2(1137,900),Vector2(1150,500)]:
		Game.state["map"]=MAP;Game.state["x"]=requested.x;Game.state["y"]=requested.y
		Game.save_game()
		var loaded:=Game.load_game()
		main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])));await isolate_ordinary();await frames(45)
		var feet:Vector2=main.player.global_position
		var valid:=requested.x<=1137.0
		check("old_edge_checkpoint_"+str(requested),loaded and main.world.key==MAP and not main.world.wall_hit(main.player.body_rect()) and (feet.distance_to(requested)<0.2 if valid else feet.x<1137.0),[requested,feet,main.world.key])

func alternate_geometry()->void:
	# Complement primary route class assignments; no actor removal other than
	# ordinary foes to isolate raw geometry/hazard crossing.
	for cls in ["warrior","mage","rogue","paladin"]:
		setup_profile(cls)
		var north:bool=cls in ["mage","paladin"]
		if not await enter_peaks():check(cls+"_alternate_entry",false);continue
		if not bind_king():check(cls+"_alternate_king",false);continue
		var hp:=Game.hp
		if cls=="rogue":await tap_sneak()
		if not await route_to_spring(north,cls+"_alternate"):continue
		check(cls+"_alternate_route_safe",Game.hp==hp and not king.engaged and king.global_position.distance_to(Vector2(588,186))<1 and main.world.key==MAP,[Game.hp,hp,main.player.global_position])
