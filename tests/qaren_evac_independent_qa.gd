extends "res://tests/caravan_cargo_independent_qa.gd"
## Real mobile joystick and contextual Talk with a staged chapter checkpoint.
## Controlled geometry runs remove only ordinary enemies; separate live case does not.
const MAP:="damavand"
var escort:Node
var worker:Node2D
var steps:=0
var keep_guard:=false
var specimen:Node

func qaren()->Dictionary:return Game.Ch3.qaren()
func evacuated()->bool:return bool(qaren().get("evacuated",false))
func population()->Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(n):return is_instance_valid(n) and n.world==main.world and not n.dead)

func setup(cls:String,kills:=0)->void:
	seed(123)
	Game.new_game(cls);Game.Tut.skip();Game.set_lang("fa" if cls in ["warrior","paladin"] else "en");Game.set_setting("left_hand",cls in ["mage","paladin"])
	Game.state["level"]=15;Game.state["weapon"]=6;Game.state["armor"]=5;Game.state["potions"]=8
	Game.state["gold"]=1000;Game.hp=Game.max_hp()
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.brann_set("done");Game.Ch2.set_step("done");Game.Ch3.set_step("jewels")
	Game.boss_defeated("kondrow");Game.Ch3.st()["altars_lit"]=true;Game.Ch3.temple_open()
	for i in kills:Game.Ch3.on_kill("serpentguard")
	main.player.revive()

func isolate()->void:
	for n in population():
		if keep_guard and n.type=="serpentguard" and n.home.distance_to(Vector2(659,560))<20.0:
			specimen=n
		elif not n.boss:n.queue_free()
	await frames(3)

func physical_entry(live:=false)->bool:
	main.goto_map("peaks",Vector2(1100,660));await isolate();await frames(45)
	var entered:=await cross_exit(Vector2.RIGHT,MAP)
	if entered and not live:await isolate()
	return entered

func path(points:Array,label:String)->bool:
	for p:Vector2 in points:
		if not await walk_to(p,MAP):check(label+"_walk",false,[p,main.player.global_position,Game.hp]);return false
	return true

func qaren_talk()->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!="qaren":return false
	if not await action_tap("talk") or not main.hud.dialogue.visible:return false
	await finish_dialogue()
	return true

func bind_escort()->bool:
	escort=main.world.get("qaren_evac")
	worker=escort.get("worker") if is_instance_valid(escort) else null
	return is_instance_valid(worker)

func start_route(index:int)->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!="qaren_worker":return false
	if not await action_tap("talk") or not main.hud.dialogue.visible:return false
	if not main.hud.dialogue.choosing():return false
	if not await press_choice(index):return false
	await frames(3)
	return true

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	Game.set_setting("sound",false);Game.set_setting("music",false);Game.set_setting("fx",0)
	get_tree().root.size=Vector2i(1280,576)
	var mode:=OS.get_environment("QAREN_QA_MODE")
	if mode in ["","geometry"]:
		for cls in ["warrior","mage","rogue","paladin"]:await case(cls)
	if mode in ["","pressure"]:
		for cls in ["warrior","mage","paladin"]:await pressure_case(cls)
	if mode in ["","legacy"]:await legacy_cases()
	if mode in ["","live"]:await live_rogue()
	if mode=="":await scope_cases()

	printerr("QAREN_EVAC_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}));get_tree().quit(0 if fails.is_empty() else 1)

func case(cls:String)->void:
	setup(cls,7 if cls=="paladin" else 0)
	var label:=cls
	var branch:=0 if cls in ["rogue","warrior"] else 1
	var saved_kills:=int(qaren()["kills"])
	var before:=money()
	check(label+"_entry",await physical_entry())
	if not await path([Vector2(365,660),Vector2(365,845)],label+"_qaren"):return
	check(label+"_briefing", await qaren_talk() and qaren()["st"]=="active" and not evacuated() and money()==before)
	if not await path([Vector2(365,675),Vector2(585,675),Vector2(650,710)],label+"_worker"):return
	check(label+"_actor",bind_escort() and worker is CharacterBody2D and worker.scene_file_path=="res://scenes/stages/actors/damavand/qaren_worker.tscn" and worker.get_parent()==main.world.ysort and worker.get_node("CharacterSprite").sprite_frames!=null and worker.get_node("CollisionShape2D").owner==worker)
	if not is_instance_valid(worker):return
	var initial:Vector2=worker.global_position
	check(label+"_premature_delivery_rejected",not Game.Ch3.qaren_evacuate(escort,main.player) and not evacuated() and money()==before)
	if cls=="warrior":
		check(label+"_cancel",await start_route(2) and escort.get("phase")=="waiting" and worker.global_position.distance_to(initial)<1.0)
	check(label+"_choice",await start_route(branch) and escort.get("phase")=="escort" and escort.get("route")==("short" if branch==0 else "south"))
	if cls=="warrior":
		# Leave the guide radius by actual physical southward walk. Stay still and see no motion.
		if not await path([Vector2(650,715),Vector2(585,715),Vector2(575,920)],label+"_far"):return
		var stopped:Vector2=worker.global_position
		await frames(40)
		check(label+"_far_stops",stopped.distance_to(worker.global_position)<1.0 and escort.get("reason")=="far",[stopped,worker.global_position])
		check(label+"_distant_choice_rejected",not escort.can_talk(main.player) and not escort.choose(main.player,1) and escort.route=="short")
		if not await path([Vector2(585,715),Vector2(650,710)],label+"_resume"):return
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="mage":
		check(label+"_block_delivery_save",DirAccess.make_dir_absolute(tmp)==OK)
	# Follow actual moving actor rather than direct forced position or progress.
	# Native per-frame motion sampling, no direct position or progress sets.
	var last:Vector2=worker.global_position
	## Lower bound on early observed movement before continuous sampling.
	var moved:=initial.distance_to(last)
	var biggest:=0.0
	var hazard_frames:=0
	joystick_touch(true)
	for i in 2000:
		if evacuated() or not is_instance_valid(worker) or escort.get("phase")=="delivery_wait":break
		var feet:Vector2=worker.global_position
		var delta:=feet.distance_to(last);moved+=delta;biggest=maxf(biggest,delta);last=feet
		for h in main.world.hazards:
			if h["type"]=="lava" and h["rect"].has_point(feet):hazard_frames+=1
		var hero:Vector2=main.player.global_position
		if hero.distance_to(feet)>45.0:
			joystick_drag(feet-hero);await frames(1)
		else:
			joystick_drag(Vector2.ZERO);await frames(1)
	joystick_touch(false);await frames(3)
	if cls=="mage":
		check(label+"_delivery_rollback",not evacuated() and escort.get("phase")=="delivery_wait" and qaren()["st"]=="active" and money()==before)
		check(label+"_unblock_delivery",DirAccess.remove_absolute(tmp)==OK)
		if not await path([worker.global_position+Vector2(-30,20)],label+"_retry"):return
		check(label+"_explicit_delivery_retry",await action_tap("talk") and evacuated())
	check(label+"_delivery",evacuated() and qaren()["st"]=="ready" and int(qaren()["kills"])==saved_kills and money()==before,[initial,last,moved,biggest,hazard_frames,qaren()])
	check(label+"_actual_motion",moved>350.0 and biggest<8.0 and hazard_frames==0,[moved,biggest,hazard_frames])
	if not evacuated():return
	var endpoint:Vector2=escort.ROUTES[escort.route].back()
	check(label+"_physical_endpoint",worker.global_position.distance_to(endpoint)<12.0 and escort.phase=="delivered",[worker.global_position,endpoint])
	if cls=="paladin":
		check("delivered_disk_checkpoint",Game.load_game() and qaren()["st"]=="ready" and evacuated() and int(qaren()["kills"])==7)
		main.goto_map(MAP,Vector2(float(Game.state["x"]),float(Game.state["y"])));await isolate();await frames(45)
		check("delivered_actual_single_actor",bind_escort() and escort.phase=="delivered" and worker.global_position.distance_to(endpoint)<2.0 and not worker.is_in_group("npcs"))
	if not await path([Vector2(365,850)],label+"_settlement"):return
	if cls=="mage":
		check(label+"_block_settlement",DirAccess.make_dir_absolute(tmp)==OK)
		check(label+"_settlement_rollback",await qaren_talk() and qaren()["st"]=="ready" and money()==before and Game.Ch3.jewels_have()==2)
		check(label+"_unblock_settlement",DirAccess.remove_absolute(tmp)==OK)
	check(label+"_claim",await qaren_talk() and qaren()["st"]=="done" and Game.Ch3.jewels_have()==3 and money()==before+int(round(200.0*Game.gold_mul())))
	var claimed:=money()
	check(label+"_repeat",await qaren_talk() and money()==claimed)
	check(label+"_reload",Game.load_game() and money()==claimed and evacuated() and qaren()["st"]=="done")

func action_tap(id:String,hold_frames:=2)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new();down.index=8;down.position=pos;down.pressed=true
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(8,"")==id
	await frames(hold_frames)
	var up:=InputEventScreenTouch.new();up.index=8;up.position=pos;up.pressed=false
	get_viewport().push_input(up,true);await frames(2)
	return ok


func pressure_case(cls:String)->void:
	setup(cls)
	keep_guard=true;specimen=null
	var entered:=await physical_entry()
	check(cls+"_pressure_entry",entered)
	if not entered:keep_guard=false;return
	keep_guard=false
	if not await path([Vector2(365,660),Vector2(365,845)],cls+"_pressure_camp"):return
	if not await qaren_talk():check(cls+"_pressure_talk",false);return
	if not await path([Vector2(365,675),Vector2(585,675),Vector2(650,710)],cls+"_pressure_worker"):return
	if not bind_escort() or not is_instance_valid(specimen):check(cls+"_pressure_native_guard_actor",false);return
	if not await start_route(0):check(cls+"_pressure_start",false);return
	var e:Node=specimen
	var p:Node=main.player
	# Stay with the moving worker as a real escort player would. Waiting at
	# its starting point can hit GUIDE_RADIUS first (the native guard chases
	# the hero, not the worker), which tests the wrong stop reason.
	joystick_touch(true)
	for i in 360:
		if escort.reason=="guard" and escort.blocking_guard()==e:break
		var to:Vector2=worker.global_position-p.global_position
		joystick_drag(to if to.length()>46.0 else Vector2.ZERO)
		await frames(1)
	joystick_touch(false)
	await frames(3)
	var before:Vector2=worker.global_position
	await frames(12)
	check(cls+"_native_pressure_stops",escort.reason=="guard" and escort.blocking_guard()==e and e.alert and not e.has_status("stun") and not e.has_status("freeze") and e.center().distance_to(worker.body_rect().get_center())<escort.GUARD_RADIUS and p.global_position.distance_to(worker.global_position)<escort.GUIDE_RADIUS and worker.global_position.distance_to(before)<1.0,[escort.reason,e.alert,e.global_position,worker.global_position,before,p.global_position])
	var initial_hp:float=e.hp
	var initial_kills:=int(qaren()["kills"])
	var saw:=false
	if cls=="warrior":
		await action_tap("shove",1);await frames(6)
		saw=e.has_status("stun")
	elif cls=="paladin":
		# Native block on actual committed hostile windup; no direct stun mutation.
		var parries0:int=p.parries
		for i in 200:
			if e.contact_windup>0 and e.contact_windup<0.15:break
			await frames(1)
		await action_tap("block",15)
		saw=p.parries>parries0
	else:
		await action_tap("skill1",2);await frames(30)
		saw=e.hp<initial_hp
	var after:Vector2=worker.global_position
	check(cls+"_native_tactic",saw,[initial_hp,e.hp,e.has_status("stun"),p.parries])
	# If status isn't enough, ordinary native combat may clear the threat.
	for i in 300:
		if not is_instance_valid(e) or e.dead:break
		if p.atk_cd<=0.0 and p._pending_attack.is_empty():await action_tap("attack",2)
		await frames(1)
	# The worker may validly wait for the guide after a lasso/step/kill.
	# Rejoin through actual joystick movement, while retaining the real live
	# threat condition. Never remove the threat or set the worker position.
	joystick_touch(true)
	for i in 180:
		if worker.global_position.distance_to(before)>2.0:break
		var to:Vector2=worker.global_position-p.global_position
		joystick_drag(to if to.length()>46.0 else Vector2.ZERO)
		await frames(1)
	joystick_touch(false)
	await frames(3)
	check(cls+"_physical_resume",worker.global_position.distance_to(before)>2,[before,after,worker.global_position,int(qaren()["kills"])-initial_kills,escort.reason,p.global_position])

func legacy_cases()->void:
	setup("warrior",10)
	var entered:=await physical_entry()
	check("old_early_entry",entered)
	if not entered or not await path([Vector2(365,660),Vector2(365,845)],"early"):return
	check("old_early_no_worker",not bind_escort())
	var before:=money()
	check("old_early_payout",await qaren_talk() and qaren()["st"]=="done" and not evacuated() and int(qaren()["kills"])==10 and Game.Ch3.jewels_have()==3 and money()==before+int(round(200.0*Game.gold_mul())))
	check("old_done_absent",not bind_escort())
	setup("rogue",7)
	entered=await physical_entry()
	check("old_partial_entry",entered)
	if not entered or not await path([Vector2(365,660),Vector2(365,845)],"partial"):return
	var talked:=await qaren_talk()
	check("old_partial_briefing",talked)
	if not talked or not await path([Vector2(365,675),Vector2(585,675),Vector2(650,710)],"partial_worker"):return
	if not bind_escort() or not await start_route(0):check("old_partial_worker",false);return
	await frames(40)
	check("old_partial_real_motion",worker.global_position.distance_to(Vector2(650,665))>10.0 and int(qaren()["kills"])==7 and not evacuated())
	# Pausing and changing routes uses the same actor and real reverse walking.
	joystick_touch(true)
	for i in 200:
		var d:Vector2=worker.global_position-main.player.global_position
		if d.length()<42.0:break
		joystick_drag(d);await frames(1)
	joystick_touch(false);await frames(3)
	var start_pause:Vector2=worker.global_position
	check("partial_pause_choice",await start_route(2) and escort.phase=="paused")
	await frames(30)
	check("partial_paused_no_motion",worker.global_position.distance_to(start_pause)<8.0,[start_pause,worker.global_position])
	var pre_switch:Vector2=worker.global_position
	check("partial_switch_choice",await start_route(1) and escort.returning and escort.phase=="escort")
	await frames(25)
	check("partial_switch_actual_backtrack",worker.global_position.x>pre_switch.x+8.0 and worker.global_position.distance_to(pre_switch)<40.0,[pre_switch,worker.global_position,escort.route])
	# Return west through actual gate. Escort follows only within range and never teleports.
	if not await path([Vector2(585,675),Vector2(365,660),Vector2(47,660)],"partial_exit"):return
	check("partial_actual_exit",await cross_exit(Vector2.LEFT,"peaks") and not evacuated() and int(qaren()["kills"])==7)
	check("partial_disk_reload",Game.load_game() and not evacuated() and int(qaren()["kills"])==7)
	entered=await physical_entry()
	check("partial_reentry",entered)
	if not entered or not await path([Vector2(365,675),Vector2(585,675),Vector2(650,710)],"partial_reenter"):return
	check("partial_reset_actor",bind_escort() and worker.global_position.distance_to(Vector2(650,665))<1.0 and escort.get("phase")=="waiting" and int(qaren()["kills"])==7)

func live_rogue()->void:
	setup("rogue")
	var entered:=await physical_entry(true)
	check("rogue_live_entry",entered)
	if not entered or not await path([Vector2(365,660),Vector2(365,845)],"rogue_live_camp"):return
	check("rogue_live_briefing",await qaren_talk())
	await tap_sneak()
	var pop:=population().size()
	check("rogue_live_population",pop>=20 and main.player.sneaking,pop)
	if not await path([Vector2(365,675),Vector2(585,675),Vector2(650,710)],"rogue_live_worker"):return
	if not bind_escort() or not await start_route(0):check("rogue_live_worker_choice",false);return
	var p:Node=main.player
	var hp0:=Game.hp
	var obstruction:=false
	var retreat:=false
	var real_damage:=false
	var potion_use:=0
	var movement:=0.0
	var last:Vector2=worker.global_position
	joystick_touch(true)
	for i in 2200:
		if p.dead or evacuated() or qaren()["st"]=="ready":break
		if not is_instance_valid(worker):break
		var feet:Vector2=worker.global_position;movement+=feet.distance_to(last);last=feet
		var e:Node=escort.call("blocking_guard")
		if is_instance_valid(e):
			obstruction=true
			var d:Vector2=e.center()-p.pc()
			var gap:=d.length()
			# Draw close-range pursuers away from the captive, then use native Khadang / melee.
			var blocked:bool=e.global_position.distance_to(feet)<110
			var away:Vector2=(p.global_position-feet).normalized()
			var move:=away if p.global_position.distance_to(feet)<100.0 else (d.normalized() if gap>55 else Vector2.ZERO)
			if p.global_position.y>715:move=Vector2.LEFT if p.global_position.x>590 else Vector2.ZERO
			joystick_drag(move)
			if p.shove_cd<=0.0 and gap<220.0:
				var oldhp:float=e.hp
				joystick_touch(false);await action_tap("shove",1);await frames(6);joystick_touch(true)
				if not is_instance_valid(e) or e.dead or e.hp<oldhp:real_damage=true
			elif gap<68.0 and p.atk_cd<=0.0 and p._pending_attack.is_empty():
				var oldhp:float=e.hp;await action_tap("attack",2);await frames(12)
				if not is_instance_valid(e) or e.dead or e.hp<oldhp:real_damage=true
			retreat=retreat or p.global_position.distance_to(feet)>90.0
		else:
			var d:Vector2=feet-p.global_position
			joystick_drag(d if d.length()>45 else Vector2.ZERO)
		if Game.hp<Game.max_hp()*0.55 and potions()>0 and i%15==0:
			await action_tap("potion");potion_use+=1
		await frames(1)
	joystick_touch(false);await frames(3)
	check("rogue_live_pressure_then_delivery",not p.dead and evacuated() and int(qaren()["kills"])<10 and movement>350 and obstruction and real_damage,[obstruction,retreat,real_damage,potion_use,hp0,Game.hp,pop,population().size(),qaren(),movement,last,p.global_position,escort.get("reason")])
	if not evacuated():return
	if not await path([Vector2(365,850)],"rogue_live_qaren"):return
	var before:=money()
	check("rogue_live_original_payout",await qaren_talk() and qaren()["st"]=="done" and money()==before+int(round(200.0*Game.gold_mul())))

func scope_cases()->void:
	# Last actual live completion has been paid. NG is an existing real reset API.
	check("scope_completed_before_ng",evacuated() and qaren()["st"]=="done")
	var coins:=money();var oldng:=Game.ng()
	Game.start_ng()
	check("actual_ng_resets_evac_only_with_story",not evacuated() and qaren()["st"]=="none" and int(qaren()["kills"])==0 and Game.ng()==oldng+1 and money()==coins)
	main.goto_map(MAP,Vector2(365,845));await isolate();await frames(12)
	check("pre_story_no_controller",not is_instance_valid(main.world.get("qaren_evac")))
	setup("warrior")
	# Stage a real old active-save schema, then verify rehearsal exclusion.
	qaren()["met"]=true;qaren()["st"]="active"
	Game.rehearsal=true;main.goto_map(MAP,Vector2(365,845));await isolate();await frames(12)
	check("rehearsal_no_worker",not is_instance_valid(main.world.get("qaren_evac")))
	Game.rehearsal=false
	main.goto_map("sanctum",Vector2(613,590));await frames(30)
	main.start_rush()
	for i in 300:
		if main.world.key=="dungeon" and main.world.rush:break
		await frames(1)
	check("rush_memory_excludes_worker",main.world.key=="dungeon" and main.world.rush and not is_instance_valid(main.world.get("qaren_evac")))
	if is_instance_valid(main.rush_run):main.rush_run.abort()
