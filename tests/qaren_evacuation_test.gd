extends "res://tests/roadward_test.gd"
## Controlled geometry and checkpoint fixture. Uses normal input and real
## civilian movement; removes unrelated original roaming foes ONLY to
## isolate path/save regressions. Independent full-population QA is separate.
func evac() -> Node:
	return main.world.qaren_evac

func worker_talk(index: int) -> bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!="qaren_worker":
		return false
	if not await real_button("talk") or not main.hud.dialogue.choosing():
		return false
	if not await press_choice(index):return false
	await frames(8)
	return not main.hud.dialogue.visible

func qaren_talk() -> bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!="qaren":
		return false
	return await real_button("talk") and main.hud.dialogue.visible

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
		await native_evac_case(cls)
	print("QAREN_EVAC_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func native_evac_case(cls: String) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	seed(11495)
	Game.state["level"]=15
	Game.state["weapon"]=6
	Game.state["armor"]=5
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("jewels")
	Game.Ch3.st()["jewels"]={"kondrow":true,"temple":true,"qaren":false}
	Game.Ch3.qaren()["kills"]=7
	Game.state["gold"]=70
	Game.state["map"]="peaks"
	Game.state["x"]=1080.0
	Game.state["y"]=626.0
	Game.save_game()
	main._on_start("",true)
	await frames(45)
	check("real_damavand_gate_"+cls,await touch_move(Vector2(1300,626),"damavand"))
	await frames(12)
	if main.world.key!="damavand":return
	check("no_worker_before_brief_"+cls,is_instance_valid(evac()) and evac().phase=="inactive" and not is_instance_valid(evac().worker) and int(Game.Ch3.qaren()["kills"])==7)
	# Geometry fixture only: isolate movement/save semantics from enemies.
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and foe.world==main.world:foe.queue_free()
	await frames(6)
	if not await travel([Vector2(180,665),Vector2(365,675),Vector2(365,830)],cls+"qaren"):return
	check("actual_qaren_brief_"+cls,await qaren_talk() and main.hud.dialogue.lines.has(Game.Ch3.line("q2")) and main.hud.dialogue.lines.has(Game.Ch3.line("q_rescue_offer")))
	await finish_dialogue()
	check("worker_appears_after_real_talk_"+cls,is_instance_valid(evac().worker) and evac().phase=="waiting" and evac().worker.scene_file_path=="res://scenes/stages/actors/damavand/qaren_worker.tscn" and evac().worker.global_position.distance_to(Vector2(650,665))<1.0 and Game.Ch3.qaren()["st"]=="active" and not Game.Ch3.qaren().get("evacuated",false))
	check("distant_completion_denied_"+cls,not Game.Ch3.qaren_evacuate(evac(),main.player) and not evac().choose(main.player,0))
	check("worker_canonical_target_"+cls,Game.quest_target().get("qaren_worker",false) and Game.compass_point("damavand").get("qaren_worker",false))
	if not await travel([Vector2(365,675),Vector2(590,675),Vector2(650,710)],cls+"worker"):return
	var index:=0 if cls in ["warrior","rogue"] else 1
	check("native_route_choice_"+cls,await worker_talk(index) and evac().phase=="escort" and evac().route==("short" if index==0 else "south"))
	var actor:CharacterBody2D=evac().worker
	if cls=="warrior":
		check("native_pause",await worker_talk(2) and evac().phase=="paused")
		var pos:Vector2=actor.global_position
		await frames(40)
		check("pause_no_teleport",actor.global_position==pos and Game.Ch3.qaren()["st"]=="active")
		check("native_resume",await worker_talk(index) and evac().phase=="escort")
		await frames(24)
		check("actual_actor_displacement",actor.global_position.distance_to(pos)>10.0 and actor.global_position.distance_to(pos)<40.0)
		# Explicit switching after some actual movement physically backtracks.
		if not await touch_move(actor.global_position):return
		check("actual_route_change",await worker_talk(1) and evac().returning and evac().route=="short" and evac().worker==actor)
		index=1
			# Guide via real actor position / next authored waypoint. No teleport.
	var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	var block:=cls=="mage"
	if block:check("block_delivery_save",DirAccess.make_dir_absolute(tmp)==OK)
	# A human escort follows a nearby moving worker, not a distant next
	# waypoint that would correctly trigger the leash. Sample every frame.
	var movement:=await guide_native(actor)
	if cls=="warrior":check("physically_backtracked",movement["backtracked"] and evac().route=="south" and actor==evac().worker)
	check("body_safely_arrives_"+cls,movement["safe"] and float(movement["max_step"])<=2.0 and actor.global_position.distance_to(evac().ROUTES[evac().route].back())<=12.0,[actor.global_position,evac().phase,evac().reason,movement])
	if block:
		if not await touch_move(actor.global_position):return
		check("failed_delivery_no_fake_completion",evac().phase=="delivery_wait" and not Game.Ch3.qaren().get("evacuated",false) and Game.Ch3.qaren()["st"]=="active" and not Game.Ch3.st()["jewels"]["qaren"] and int(Game.state["gold"])==70)
		check("unblock_delivery_save",DirAccess.remove_absolute(tmp)==OK)
		check("real_delivery_retry",is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="qaren_worker" and await real_button("talk") and evac().phase=="delivered")
	check("true_evacuation_no_fake_kills_"+cls,evac().phase=="delivered" and Game.Ch3.qaren().get("evacuated",false) and Game.Ch3.qaren()["st"]=="ready" and int(Game.Ch3.qaren()["kills"])==7 and int(Game.state["gold"])==70 and not Game.Ch3.st()["jewels"]["qaren"])
	if evac().phase!="delivered":return
	if not await travel([Vector2(390,830)],cls+"settle"):return
	check("actual_rescue_resolution_copy_"+cls,await qaren_talk() and main.hud.dialogue.lines==[Game.Ch3.line("q_rescue_done")])
	var reward:=int(round(200.0*Game.gold_mul()))
	if cls=="rogue":check("block_qaren_reward_save",DirAccess.make_dir_absolute(tmp)==OK)
	await finish_dialogue()
	if cls=="rogue":
		check("qaren_atomic_reward_rollback",Game.Ch3.qaren()["st"]=="ready" and not Game.Ch3.st()["jewels"]["qaren"] and Game.Ch3.step()=="jewels" and int(Game.state["gold"])==70)
		check("unblock_qaren_reward_save",DirAccess.remove_absolute(tmp)==OK)
		check("real_qaren_retry",await qaren_talk())
		await finish_dialogue()
	check("original_jewel_and_reward_once_"+cls,Game.Ch3.qaren()["st"]=="done" and Game.Ch3.step()=="forge" and Game.Ch3.jewels_have()==3 and int(Game.state["gold"])==70+reward)
	check("repeat_qaren_talk_"+cls,await qaren_talk())
	await finish_dialogue()
	check("no_duplicate_payout_"+cls,int(Game.state["gold"])==70+reward)
	main._quit_to_title()
	await frames(8)
	main._on_start("",true)
	await frames(12)
	check("real_continue_preserves_safe_worker_"+cls,Game.Ch3.qaren().get("evacuated",false) and evac().phase=="delivered" and is_instance_valid(evac().worker) and not evac().worker.is_in_group("npcs") and int(Game.state["gold"])==70+reward)

func guide_native(actor: CharacterBody2D) -> Dictionary:
	var pad:Control=main.hud.pad
	var xform:=pad.get_global_transform_with_canvas()
	var origin:=Vector2(pad.size.x-110.0 if bool(Game.settings.get("left_hand",false)) else 110.0,pad.size.y-100.0)
	var ev:=InputEventScreenTouch.new()
	ev.index=19
	ev.position=xform*origin
	ev.pressed=true
	get_viewport().push_input(ev,true)
	await frames(1)
	var last_touch:=ev.position
	var last_pos:=actor.global_position
	var max_step:=0.0
	var safe:=true
	var backtracked:=false
	for i in 1600:
		if evac().phase!="escort":break
		var goal:Vector2=actor.global_position.move_toward(evac().next_waypoint(),45.0)
		var d:Vector2=goal-main.player.global_position
		var drag:=InputEventScreenDrag.new()
		drag.index=19
		drag.position=xform*(origin+d.normalized()*minf(48.0,d.length()*2.2))
		drag.relative=drag.position-last_touch
		last_touch=drag.position
		get_viewport().push_input(drag,true)
		var was_returning:bool=evac().returning
		await frames(1)
		if was_returning and not evac().returning and actor.global_position.distance_to(Vector2(650,665))<=2.0:
			backtracked=true
		max_step=maxf(max_step,last_pos.distance_to(actor.global_position))
		last_pos=actor.global_position
		for h in main.world.hazards:
			if actor.body_rect().intersects(h["rect"]):safe=false
	ev=InputEventScreenTouch.new()
	ev.index=19
	ev.position=last_touch
	get_viewport().push_input(ev,true)
	await frames(3)
	return {"safe":safe,"max_step":max_step,"backtracked":backtracked}
