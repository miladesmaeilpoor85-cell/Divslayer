extends "res://tests/caravan_cargo_independent_qa.gd"
## Real viewport touch joystick, contextual stations and ordinary combat.
## A disposable Chapter 1 story checkpoint is staged; geometry cases isolate
## baseline roaming foes. A separate live route retains every original enemy.
const MAP:="shadowfen"
const WEST:=Vector2(340,1530)
const EAST:=Vector2(850,1570)
const ALTAR:=Vector2(600,1925)
const WEST_LEG:=[Vector2(1100,867),Vector2(445,867),Vector2(430,970),Vector2(430,1065),Vector2(90,1065),Vector2(90,1460),WEST]
const EAST_LEG:=[Vector2(1100,970),Vector2(1070,1170),Vector2(785,1170),Vector2(785,1460),EAST]
const LINK:=[Vector2(455,1500),Vector2(750,1500)]
const SHORTCUT:=[Vector2(600,1760),Vector2(455,1760),Vector2(455,1480),Vector2(455,1065),Vector2(435,1065),Vector2(430,970)]
var ctl:Node

func population()->Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(n):return is_instance_valid(n) and n.world==main.world and not n.dead)

func scope_setup(cls:String,active:=true)->void:
	seed(123)
	Game.new_game(cls);Game.Tut.skip();Game.set_q(1,"done");Game.set_q(2,"done")
	Game.set_q(3,"active" if active else "not_started")
	Game.state["defeated"]={"boss":true,"boss2":true}
	Game.state["level"]=12;Game.state["weapon"]=4;Game.state["armor"]=3;Game.state["potions"]=7;Game.state["gold"]=300
	Game.v18()["seen"]["matriarch"]=true
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["mage","paladin"])
	main.player.revive();main.player.refresh_look()
	get_tree().root.size=Vector2i(1280,576)

func isolate_old()->void:
	for n:Node in population():
		if n.type!="matriarch" and not bool(n.get("shadowfen_brood_foe")):n.queue_free()
	await frames(3)

func enter_bog(live:=false)->bool:
	main.goto_map("peaks",Vector2(70,660));await isolate_old();await frames(45)
	var ok:=await cross_exit(Vector2.LEFT,MAP)
	if not ok:return false
	if not live:await isolate_old()
	ctl=main.world.get("shadowfen_brood")
	return true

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

func purse()->Array:
	return [money(),int(Game.state.get("xp",0)),Game.herbs(),Game.essence(),potions()]

func campaign()->Array:
	return [Game.q(1),Game.q(2),Game.q(3),Game.state.get("defeated",{}).duplicate(true),Game.shrines_done(),Game.brann()]

func precise(pos:Vector2,key:=MAP,limit:=1600)->bool:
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
		get_viewport().push_input(e,true);await frames(1)
	joystick_touch(false);await frames(3)
	return ok and pad.joy_id==-1 and main.player.joy==Vector2.ZERO

func path(points:Array,label:String,live:=false)->bool:
	for pos:Vector2 in points:
		var ok:=await live_leg(pos,label) if live else await precise(pos)
		if not ok:
			check(label+"_walk_fail",false,[pos,main.player.global_position,Game.hp,main.world.key]);return false
	return true

func nearest(radius:float,allow_idle:=false)->Node:
	var best:Node
	var distance:=radius
	for n:Node in population():
		if n.boss:continue
		if not allow_idle and not n.alert:continue
		var d:float=n.global_position.distance_to(main.player.global_position)
		if d<distance:best=n;distance=d
	return best

func live_leg(goal:Vector2,label:String)->bool:
	var p:Node=main.player
	joystick_touch(true)
	var ok:=false
	for i in 2000:
		if p.dead or main.world.key!=MAP or main.switching or get_tree().paused:break
		var e:=nearest(210.0)
		var dest:Vector2=goal-p.global_position
		if not is_instance_valid(e) and dest.length()<7:ok=true;break
		var d:Vector2=dest
		if is_instance_valid(e):
			d=e.center()-p.pc()
			if d.length()<55:
				joystick_drag(Vector2.ZERO)
				if p.atk_cd<=0.0 and p._pending_attack.is_empty():await action_tap("attack")
				if p.shove_cd<=0.0 and p.stamina>35:await action_tap("shove",1)
			else:joystick_drag(d)
		else:joystick_drag(d)
		if Game.hp<Game.max_hp()*0.5 and potions()>0 and i%20==0:await action_tap("potion")
		await frames(1)
	joystick_touch(false);await frames(3)
	return ok

func marker(id:String,feet:Vector2,label:String)->bool:
	if not await path([feet],label):return false
	var n:Node=main.player.near_npc
	var ok:bool=is_instance_valid(n) and n.get_meta("point_id","")==id and n.scene_file_path.ends_with(id+".tscn")
	check(label+"_marker",ok,[main.player.global_position,n.scene_file_path if is_instance_valid(n) else "missing"])
	return ok

func talk(id:String)->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("point_id","")!=id:return false
	var pressed:=await action_tap("talk")
	if main.hud.dialogue.visible:await finish_dialogue()
	return pressed

func nest_foes(side:String)->Array:
	var x:=340.0 if side=="west" else 850.0
	return population().filter(func(n):return bool(n.get("shadowfen_brood_foe")) and abs(n.home.x-x)<190)

func battle_nursery(side:String,hatch_tactic:bool,label:String)->bool:
	var p:Node=main.player
	var start:Vector2=p.global_position
	var before:=purse()
	var was_egg:=false
	var saw_hatch:=false
	var start_hits:int=p.hits_landed
	var damage:=false
	var min_hp:=INF
	var attacks:=0
	var old_eggs:Array=[]
	var actual_child_deaths:Array=[0]
	var types:Array[String]=[]
	# The native proximity activation occurs during approach. Let its full timer
	# expire for hatch tactic, with no direct changes to timer or egg HP.
	for i in 35:
		for n:Node in nest_foes(side):
			if n.type=="bogegg" and not old_eggs.has(n):old_eggs.append(n)
		if old_eggs.size()>=2:break
		await frames(1)
	was_egg=old_eggs.size()>=2
	if hatch_tactic:
		for i in 520:
			if p.dead:break
			for n:Node in nest_foes(side):
				if n.type!="bogegg":saw_hatch=true
			if ctl.child_nodes[side].all(func(n):return is_instance_valid(n)):break
			await frames(1)
		for n:Node in ctl.child_nodes[side]:
			if is_instance_valid(n) and not n.dead:
				types.append(str(n.type));n.normal_defeat_completed.connect(func():actual_child_deaths[0]+=1,CONNECT_ONE_SHOT)
	joystick_touch(true)
	for i in 1800:
		if p.dead or main.world.key!=MAP:break
		var candidates:=nest_foes(side)
		if candidates.is_empty():break
		var e:Node=candidates[0]
		for n:Node in candidates:
			if n.global_position.distance_to(p.global_position)<e.global_position.distance_to(p.global_position):e=n
		var d:Vector2=e.center()-p.pc()
		if e.type!="bogegg":saw_hatch=true
		var reach:=55.0
		if d.length()>reach:joystick_drag(d)
		else:
			joystick_drag(Vector2.ZERO)
			if p.atk_cd<=0.0 and p._pending_attack.is_empty():
				var prev:float=e.hp
				await action_tap("attack");attacks+=1;await frames(14)
				if not is_instance_valid(e) or e.dead or e.hp<prev:damage=true
			if saw_hatch and p.shove_cd<=0.0 and p.stamina>35 and Game.cls=="paladin":await action_tap("shove",1)
		if Game.hp<Game.max_hp()*0.42 and potions()>0 and i%20==0:await action_tap("potion")
		min_hp=minf(min_hp,Game.hp)
		await frames(1)
	joystick_touch(false);await frames(3)
	var cleared:=nest_foes(side).is_empty()
	check(label+"_actual_eggs_and_attacks",was_egg and damage and attacks>0 and cleared and ctl.site_cleared(side) and not p.dead,[old_eggs.size(),attacks,saw_hatch,cleared,min_hp,p.global_position,start])
	if hatch_tactic:check(label+"_actual_hatch_observed",saw_hatch and types==["mosquito","toad"] and actual_child_deaths[0]==2 and ctl.resolved[side]==[true,true],[types,actual_child_deaths[0]])
	elif not saw_hatch:check(label+"_native_egg_break_not_hatch",ctl.child_nodes[side]==[null,null])
	check(label+"_no_native_nursery_farm",purse().slice(0,4)==before.slice(0,4) and p.hits_landed==start_hits,[before,purse(),start_hits,p.hits_landed])
	return cleared and not p.dead

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	for k:String in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0)
	if OS.get_environment("SHADOWFEN_QA_MODE")=="pool":
		await poison_probe();get_tree().quit(0 if fails.is_empty() else 1);return
	for cls:String in ["warrior","mage","rogue","paladin"]:await scenario_brood(cls)
	await full_live()
	await old_portals_and_saves()
	await engaged_gate()
	await poison_probe()
	await scope_cases()
	printerr("SHADOWFEN_BROOD_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func scenario_brood(cls:String)->void:
	scope_setup(cls)
	var first:="west" if cls in ["warrior","rogue"] else "east"
	check(cls+"_physical_old_peaks_entry",await enter_bog() and main.player.global_position.distance_to(Vector2(1093,554))<3)
	if main.world.key!=MAP:return
	check(cls+"_native_expanded_world",main.world.size==Vector2(1200,2050) and is_instance_valid(ctl) and main.world.scene_file_path=="res://scenes/maps/shadowfen.tscn")
	if not is_instance_valid(ctl):return
	var ground:Sprite2D=main.world.get_node("GroundSouth")
	var approach:Sprite2D=main.world.get_node("GroundSouthApproach")
	check(cls+"_authored_south_ground",ground.owner==main.world and ground.visible and ground.texture!=null and ground.texture.get_size()==Vector2(1200,1050) and ground.position==Vector2(0,1000) and approach.visible and approach.texture!=null)
	var original:=campaign()
	var coins:=purse()
	if cls=="warrior":
		if not await path([Vector2(1100,867),Vector2(445,867),Vector2(430,970),Vector2(455,1065)],"unrestored"):return
		joystick_touch(true);joystick_drag(Vector2.DOWN)
		var contacts:=0
		for i in 45:
			await frames(1);contacts+=main.player.get_slide_collision_count()
		joystick_touch(false);await frames(3)
		check("unrestored_bridge_native_collision",contacts>0 and main.player.global_position.y<=1091.0 and main.world.wall_hit(Rect2(430,1100,50,100)),[main.player.global_position,contacts])
		if not await path([Vector2(455,1065),Vector2(430,970),Vector2(445,867),Vector2(1100,867),Vector2(1093,554)],"bridge_retreat"):return
	check(cls+"_new_old_save_default",Game.shadowfen_brood_record()=={"west":false,"east":false,"restored":false})
	check(cls+"_remote_altar_denied",Game.quest_point_interact(MAP,"shadowfen_brood_altar").is_empty())
	var route:=WEST_LEG if first=="west" else EAST_LEG
	if not await path(route,cls+"_first"):return
	if cls=="warrior":
		check("premature_native_inspection_denied",await talk("shadowfen_brood_"+first) and not Game.shadowfen_brood_record()[first])
	if not await battle_nursery(first,false,cls+"_first"):return
	var spot:=WEST if first=="west" else EAST
	var id:="shadowfen_brood_"+first
	if not await marker(id,spot,cls+"_first"):return
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		check("first_save_block",DirAccess.make_dir_absolute(tmp)==OK)
		check("first_save_rollback",await talk(id) and not Game.shadowfen_brood_record()[first])
		check("first_save_unblock",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_first_native_inspection",await talk(id) and Game.shadowfen_brood_record()[first] and not Game.shadowfen_brood_record()["restored"])
	if cls=="mage":
		check("first_inspection_real_disk_reload",Game.load_game() and Game.shadowfen_brood_record()[first] and not Game.shadowfen_brood_record()["west"])
		main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])));await isolate_old();await frames(45)
		ctl=main.world.get("shadowfen_brood")
		check("first_inspection_no_repeat_nest",not ctl.egg_nodes.has(first) and nest_foes(first).is_empty() and not ctl.bridge_open)
	var second:="east" if first=="west" else "west"
	var other:=EAST if second=="east" else WEST
	var second_path:=LINK.duplicate()
	if second=="west":second_path.reverse()
	second_path.append(other)
	if not await path(second_path,cls+"_link"):return
	if not await battle_nursery(second,true,cls+"_second"):return
	if not await marker("shadowfen_brood_"+second,other,cls+"_second"):return
	check(cls+"_second_native_inspection",await talk("shadowfen_brood_"+second) and Game.shadowfen_brood_record()[second])
	# Approach the altar without passing through the existing poison pools.
	var altar_path:Array=[Vector2(750,1500),Vector2(750,1760),Vector2(600,1760),Vector2(600,1925)]
	if second=="west":altar_path.push_front(Vector2(455,1500))
	if not await path(altar_path,cls+"_altar"):return
	if not await marker("shadowfen_brood_altar",ALTAR,cls+"_altar"):return
	var old:=purse()
	if cls=="mage":
		check("altar_save_block",DirAccess.make_dir_absolute(tmp)==OK)
		check("altar_save_rollback",await talk("shadowfen_brood_altar") and not Game.shadowfen_brood_record()["restored"] and purse()==old)
		check("altar_save_unblock",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_one_native_restoration_reward",await talk("shadowfen_brood_altar") and Game.shadowfen_brood_record()["restored"] and Game.herbs()==int(old[2])+2 and Game.essence()==int(old[3])+1 and money()==int(old[0]))
	check(cls+"_story_untouched",campaign()==original,[campaign(),original,coins,purse()])
	var awarded:=purse()
	check(cls+"_actual_disk_reload",Game.load_game() and Game.shadowfen_brood_record()["restored"] and purse()==awarded)
	main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])));await isolate_old();await frames(45)
	ctl=main.world.get("shadowfen_brood")
	check(cls+"_reentry_no_eggs",nest_foes("west").is_empty() and nest_foes("east").is_empty() and Game.shadowfen_brood_record()["restored"])
	check(cls+"_no_repeat_reward",not Game.quest_point_available(MAP,"shadowfen_brood_altar") and Game.quest_point_interact(MAP,"shadowfen_brood_altar").is_empty() and purse()==awarded)
	check(cls+"_real_return_shortcut",await path(SHORTCUT,cls+"_shortcut") and main.player.global_position.distance_to(Vector2(430,970))<8)
	check(cls+"_restoration_no_quest_side_effect",campaign()==original and purse()==awarded)
	if cls=="paladin":
		Game.start_ng()
		check("true_ng_preserves_one_hero_restoration",Game.shadowfen_brood_record()["restored"] and Game.q(3)=="not_started" and Game.herbs()==int(awarded[2]) and Game.essence()==int(awarded[3]))

func full_live()->void:
	scope_setup("paladin")
	if not await enter_bog(true):check("full_live_entry",false);return
	var initial:=population().size()
	var ordinary_deaths:Array=[0,0]
	var added:=0
	for n:Node in population():
		if not bool(n.get("shadowfen_brood_foe")) and n.home.y>1000:
			added+=1;n.normal_defeat_completed.connect(func():ordinary_deaths[1]+=1,CONNECT_ONE_SHOT)
		elif not n.boss and not bool(n.get("shadowfen_brood_foe")):
			n.normal_defeat_completed.connect(func():ordinary_deaths[0]+=1,CONNECT_ONE_SHOT)
	check("full_live_old_population",initial>=20 and added==3,[initial,added])
	if not await path(EAST_LEG,"full_live_route",true):return
	if not await battle_nursery("east",true,"full_live"):return
	if not await marker("shadowfen_brood_east",EAST,"full_live"):return
	check("full_live_inspected_survived",await talk("shadowfen_brood_east") and Game.shadowfen_brood_record()["east"] and not main.player.dead and Game.q(3)=="active" and ordinary_deaths[0]>0 and ordinary_deaths[1]>0,[initial,population().size(),Game.hp,ordinary_deaths])

func scope_cases()->void:
	scope_setup("warrior",false)
	if not await enter_bog():check("prestory_gate",false);return
	check("early_optional_bog_no_nursery",is_instance_valid(ctl) and ctl.egg_nodes.is_empty() and not Game.quest_point_available(MAP,"shadowfen_brood_west") and not Game.quest_point_available(MAP,"shadowfen_brood_altar"))
	Game.rehearsal=true;Game.set_q(3,"active");main.goto_map(MAP,Vector2(1093,554));await frames(25)
	check("practice_original_bog",main.world.size==Vector2(1200,1000) and not is_instance_valid(main.world.get("shadowfen_brood")) and main.world.hazards.size()==9 and not main.world.get_node("GroundSouth").visible and not main.world.get_node("GroundSouthApproach").visible)
	Game.rehearsal=false
	# Existing actual Boss Rush entry; two explicitly staged native death
	# callbacks advance to the third memory, not a full boss-fight result.
	Game.Ch2.set_step("done");main.goto_map("sanctum",Vector2(613,590));await frames(30);main.start_rush()
	for memory:String in ["dungeon","peaks"]:
		for i in 900:
			if main.world.key==memory and main.world.rush:break
			await frames(1)
		var bo:Node
		for e:Node in get_tree().get_nodes_in_group("bosses"):
			if e.world==main.world:bo=e;break
		if not is_instance_valid(bo) or main.world.key!=memory:check("rush_native_"+memory,false);return
		bo.die()
	for i in 900:
		if main.world.key==MAP and main.world.rush:break
		await frames(1)
	check("actual_rush_matriarch_original_arena",main.world.key==MAP and main.world.rush and main.world.size==Vector2(1200,1000) and main.world.hazards.size()==9 and not is_instance_valid(main.world.get("shadowfen_brood")) and main.world.scene_file_path=="res://scenes/rush_memories/matriarch.tscn" and not main.world.get_node("GroundSouth").visible and not main.world.get_node("GroundSouthApproach").visible)
	if is_instance_valid(main.rush_run):main.rush_run.abort()

func old_portals_and_saves()->void:
	scope_setup("warrior")
	# Legacy record loaded from actual disk: original north map points must
	# not be treated as malformed because the canvas became taller.
	for feet:Vector2 in [Vector2(117,572),Vector2(600,500),Vector2(430,970),Vector2(1100,135)]:
		Game.state["map"]=MAP;Game.state["x"]=feet.x;Game.state["y"]=feet.y
		var written:bool=Game.try_save_game()
		var loaded:bool=Game.load_game()
		main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])))
		await isolate_old();await frames(45)
		check("legacy_disk_feet_"+str(feet),written and loaded and main.world.key==MAP and main.player.global_position.distance_to(feet)<3,[feet,main.player.global_position])
	# Explicit malformed/new locked-bridge checkpoint: body recovers dry
	# without unlocking or changing original progression.
	Game.state["map"]=MAP;Game.state["x"]=455.0;Game.state["y"]=1260.0
	Game.try_save_game();Game.load_game()
	main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])));await isolate_old();await frames(45)
	check("locked_bridge_checkpoint_safe_recovery",main.player.global_position.distance_to(Vector2(435,1065))<3 and not Game.shadowfen_brood_record()["restored"],main.player.global_position)
	main.goto_map(MAP,Vector2(130,572));await isolate_old();await frames(45)
	var near_tides:=await walk_to(Vector2(130,546),MAP)
	var tide_marker:bool=is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("to","")=="shrine_tides"
	if near_tides and tide_marker:await action_tap("talk")
	await frames(48)
	check("actual_legacy_tides_gate",near_tides and tide_marker and main.world.key=="shrine_tides" and main.player.global_position.distance_to(Vector2(340,477))<3,[main.world.key,main.player.global_position])
	if main.world.key=="shrine_tides":
		check("actual_tides_return_anchor",await cross_exit(Vector2.DOWN,MAP) and main.player.global_position.distance_to(Vector2(130,606))<3,[main.world.key,main.player.global_position])
	main.goto_map(MAP,Vector2(1100,135));await isolate_old();await frames(45)
	check("actual_legacy_reedward_gate",await cross_exit(Vector2.RIGHT,"shadowfen_reedward") and main.player.global_position.distance_to(Vector2(100,500))<3,[main.world.key,main.player.global_position])
	if main.world.key=="shadowfen_reedward":
		check("actual_reedward_return_anchor",await cross_exit(Vector2.LEFT,MAP) and main.player.global_position.distance_to(Vector2(1100,135))<3,[main.world.key,main.player.global_position])
	main.goto_map(MAP,Vector2(1093,655));await isolate_old();await frames(45)
	check("actual_legacy_peaks_gate",await cross_exit(Vector2.RIGHT,"peaks") and main.player.global_position.distance_to(Vector2(93,634))<3,[main.world.key,main.player.global_position])

func engaged_gate()->void:
	scope_setup("paladin")
	# Explicit staged story checkpoint, then genuine proximity engagement.
	Game.state["level"]=20;Game.state["armor"]=6;Game.state["potions"]=12
	main.player.revive();main.player.refresh_look()
	main.goto_map(MAP,Vector2(710,285));await isolate_old();await frames(45)
	ctl=main.world.get("shadowfen_brood")
	var boss:Node
	for n:Node in get_tree().get_nodes_in_group("bosses"):
		if n.world==main.world and n.type=="matriarch":boss=n;break
	check("real_matriarch_engagement_closes_both_south_paths",is_instance_valid(boss) and boss.engaged and ctl.closed and ctl.sorceress==boss and main.world.wall_hit(Rect2(380,1001,70,20)) and main.world.wall_hit(Rect2(1005,1001,130,20)),[Game.fight,ctl.closed])
	if not is_instance_valid(boss) or not ctl.closed:return
	# Keep the real enemy alive (not despawned or frozen) while attempting
	# to walk out of the expanded old arena through the new gate.
	if not await path([Vector2(740,320),Vector2(920,330),Vector2(970,360),Vector2(1080,360),Vector2(1080,970)],"boss_escape"):return
	joystick_touch(true);joystick_drag(Vector2.DOWN)
	var contacts:=0
	for i in 45:
		if main.player.dead:break
		await frames(1);contacts+=main.player.get_slide_collision_count()
	joystick_touch(false);await frames(3)
	check("real_engaged_south_gate_body_collision",not main.player.dead and boss.engaged and ctl.closed and contacts>0 and main.player.global_position.y<=1001.0,[main.player.global_position,contacts,Game.hp])
	# Staged lethal blow exercises actual original boss death callback, not
	# evidence of a complete boss fight under ordinary controls.
	boss.inv=0.0;boss.cloaked=false;boss.hurt(boss.hp*5.0+100,false,Vector2.UP,true);await frames(12)
	check("actual_legacy_matriarch_death_reopens_new_gates",Game.q(3)=="complete" and Game.is_defeated("matriarch") and not ctl.closed and not main.world.wall_hit(Rect2(1005,1001,130,20)),[Game.q(3),ctl.closed])
	check("actual_post_victory_new_south_crossing",await precise(Vector2(1080,1070)) and main.player.global_position.y>1030.0)

func poison_probe()->void:
	scope_setup("warrior")
	# Separate checkpoint at the east dry bank. Let native eggs hatch and
	# wait while the live scoped mosquito fires; no timer or damage mutation.
	main.goto_map(MAP,Vector2(850,1650));await isolate_old();await frames(45)
	var hp:=Game.hp;var ult:=Game.ult();var found:=false
	ctl=main.world.get("shadowfen_brood")
	for i in 500:
		if main.player.dead or is_instance_valid(ctl.child_nodes["east"][0]):break
		await frames(1)
	var mosquito:Node=ctl.child_nodes["east"][0]
	var circuit:=[Vector2(1030,1650),Vector2(1030,1440),Vector2(765,1440),Vector2(765,1650)]
	var leg:=0
	joystick_touch(true)
	for i in 900:
		if main.player.dead or not is_instance_valid(mosquito):break
		for pool:Dictionary in main.world.bossfx.pools:
			if pool.get("no_reward",false) and pool["type"]=="poison":found=true
		if found:break
		if main.player.global_position.distance_to(circuit[leg])<12:leg=(leg+1)%circuit.size()
		var delta:Vector2=circuit[leg]-main.player.global_position
		var distance:float=mosquito.center().distance_to(main.player.pc())
		# Stay in the ordinary regional attack band (105..235px), without
		# directly forcing the AI's cooldown, aim, pool or player position.
		joystick_drag(delta if distance<168.0 else Vector2.ZERO)
		await frames(1)
	joystick_touch(false);await frames(3)
	check("actual_scoped_brood_poison_pool",found and Game.ult()==ult,[hp,Game.hp,ult,Game.ult()])
	if found:
		# Walk into the actual spawned pool and sample native damage.
		var target:=Vector2.ZERO
		for pool:Dictionary in main.world.bossfx.pools:
			if pool.get("no_reward",false) and pool["type"]=="poison":target=pool["rect"].get_center()+Vector2(0,17);break
		var before:=Game.hp
		if target!=Vector2.ZERO:await precise(target)
		await frames(110)
		check("actual_scoped_pool_damage_no_ult_farm",Game.hp<before and Game.ult()==ult and not main.player.dead,[before,Game.hp,ult,Game.ult()])
	# Ordinary old and newly authored static hazards intentionally retain
	# existing meter rewards; sample a real new pool as positive control.
	main.goto_map(MAP,Vector2(1050,1550));await isolate_old();await frames(45)
	var old_hp:=Game.hp;var old_ult:=Game.ult()
	check("ordinary_new_poison_actual_entry",await precise(Vector2(1115,1565)))
	await frames(90)
	check("ordinary_new_poison_retains_existing_damage_rule",Game.hp<old_hp and Game.ult()>old_ult,[old_hp,Game.hp,old_ult,Game.ult()])
