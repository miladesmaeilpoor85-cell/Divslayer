extends "res://tests/roadward_test.gd"
## Focused guidance/UI test. Valid chapter save state is seeded, ordinary
## enemies removed to isolate navigation; real worker Talk/choice & movement.
## Existing independent escort QA retains original enemy population.
const GUIDE = preload("res://scripts/fx/qaren_guidance.gd")

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(854,400)
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	await _case("en",false)
	await _case("fa",true)
	_measure()
	print("QAREN_GUIDANCE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _arrow() -> Node:
	return main.world.fx.overlay.get_node("Compass")

func _case(locale: String, tracked: bool) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang(locale)
	Game.set_setting("left_hand",locale=="fa")
	for q in [1,2,3]:
		Game.set_q(q,"done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("jewels")
	Game.Ch3.st()["jewels"]={"kondrow":false,"temple":false,"qaren":false}
	Game.Ch3.qaren()["met"]=true
	Game.Ch3.qaren()["st"]="active"
	Game.Ch3.qaren()["kills"]=3
	main.start_world()
	await frames(8)
	main.goto_map("damavand",Vector2(390,830))
	await frames(12)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.world==main.world:
			e.queue_free()
	await frames(25)
	var p: Node=main.player
	var ctl: Node=main.world.qaren_evac
	check("actual_waiting_worker_"+locale,is_instance_valid(ctl) and is_instance_valid(ctl.worker) and ctl.phase=="waiting")
	if not is_instance_valid(ctl) or not is_instance_valid(ctl.worker):return
	check("kondrow_priority_untouched_"+locale,Game.compass_point("damavand").get("kind")=="boss" and _arrow().local_escort_point.is_empty() and main.hud.quest_l.text==Game.objective())
	Game.Ch3.st()["jewels"]["kondrow"]=true
	Game.stats_changed.emit()
	await frames(25)
	check("temple_priority_untouched_"+locale,Game.compass_point("damavand").get("pos")==Vector2(1145,830) and _arrow().local_escort_point.is_empty() and main.hud.quest_l.text==Game.objective())
	if tracked:
		Game.Ch3.st()["jewels"]["temple"]=true
		Game.stats_changed.emit()
		await frames(25)
		check("real_worker_target_"+locale,Game.compass_point("damavand").get("qaren_worker",false) and _arrow().local_escort_point.get("pos")==ctl.worker.global_position and "\n" in main.hud.quest_l.text)
		_check_layout(locale+"_waiting")
		var approach:=await _follow_to_worker()
		check("native_compass_worker_talk_"+locale,approach["arrived"] and approach["slides"]==0 and approach["lava"]==0,approach)
		if not approach["arrived"]:return
	else:
		# Deliberately choose rescue before Temple from the actual safe lane,
		# without a compass override while merely discovering the worker.
		if not await travel([Vector2(365,830),Vector2(365,675),Vector2(590,675),Vector2(650,710)],locale+"_manual"):return
		check("worker_discovered_without_priority_override_"+locale,_arrow().local_escort_point.is_empty() and Game.compass_point("damavand").get("pos")==Vector2(1145,830))
	var hp0:=Game.hp
	check("native_worker_talk_"+locale,is_instance_valid(p.near_npc) and p.near_npc.get_meta("id","")=="qaren_worker" and await real_button("talk") and main.hud.dialogue.choosing())
	if not main.hud.dialogue.choosing():return
	check("native_route_choice_"+locale,await press_choice(1 if tracked else 0))
	await frames(20)
	check("active_local_marker_real_worker_"+locale,ctl.phase=="escort" and _arrow().local_escort_point.has("qaren_worker") and _arrow().local_escort_point.get("pos")==ctl.worker.global_position)
	check("priority_still_canonical_"+locale,Game.quest_target().get("qaren_worker",false) if tracked else Game.quest_target().get("pos")==Vector2(1145,830))
	check("live_compact_tracker_"+locale,"\n" in main.hud.quest_l.text and main.hud.quest_l.text==GUIDE.hud_text(p))
	_check_layout(locale+"_escort")
	Game.set_setting("ui",2)
	main.hud.apply_layout()
	await frames(4)
	_check_layout(locale+"_escort_large")
	Game.set_setting("ui",1)
	main.hud.apply_layout()
	await frames(4)
	# Take a safe step away to test the actual far/return state and then
	# follow only the current on-screen compass heading back to the actor.
	if not await touch_move(Vector2(830,640)):check("actual_far_route_"+locale,false,p.global_position);return
	await frames(30)
	check("actual_far_status_"+locale,ctl.reason=="far" and _arrow().local_escort_point.get("guide_goal")==ctl.worker.global_position and main.hud.quest_l.text==GUIDE.hud_text(p),[ctl.reason,main.hud.quest_l.text])
	_check_layout(locale+"_far")
	var delivered:=await _follow_escort()
	check("guide_delivers_actual_worker_"+locale,delivered["delivered"] and delivered["slides"]==0 and delivered["lava"]==0 and Game.hp==hp0,delivered)
	await frames(30)
	check("handoff_restores_original_tracker_"+locale,_arrow().local_escort_point.is_empty() and main.hud.quest_l.text==Game.objective())
	check("handoff_real_canonical_target_"+locale,Game.compass_point("damavand").get("pos")==Vector2(390,830) if tracked else Game.compass_point("damavand").get("pos")==Vector2(1145,830))
	check("no_guard_kill_fabrication_"+locale,int(Game.Ch3.qaren()["kills"])==3)

func _check_layout(label: String) -> void:
	var panel: Control=main.hud.quest
	var bounds: Rect2=panel.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,panel.size)
	var vp:=get_viewport().get_visible_rect()
	var overlap:=false
	for r:Rect2 in main.hud.pad.clue_label_blockers():
		if bounds.intersects(r):
			overlap=true
	check("mobile_tracker_layout_"+label,vp.encloses(bounds) and not overlap and panel.size.y<=75.0 and main.hud.quest_l.text_direction==(Control.TEXT_DIRECTION_RTL if Game.lang=="fa" else Control.TEXT_DIRECTION_LTR),[bounds,vp,panel.size])

func _metric() -> Dictionary:
	var p:Node=main.player
	var lava:=false
	for h in main.world.hazards:
		if h["rect"].intersects(p.body_rect()):
			lava=true
	return {"slides":p.get_slide_collision_count(),"lava":lava}

func _follow_to_worker() -> Dictionary:
	var p:Node=main.player
	var slides:=0
	var lava:=0
	var arrived:=false
	var trace: Array=[]
	for i in 800:
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id","")=="qaren_worker":
			arrived=true
			break
		var m:=_metric()
		slides+=int(m["slides"]>0)
		lava+=int(m["lava"])
		if i%45==0:trace.append(p.global_position.round())
		p.joy=Vector2.from_angle(_arrow().rotation) if _arrow().visible else Vector2.ZERO
		await frames(1)
	p.joy=Vector2.ZERO
	await frames(5)
	return {"arrived":arrived,"slides":slides,"lava":lava,"trace":trace,"feet":p.global_position}

func _follow_escort() -> Dictionary:
	var p:Node=main.player
	var ctl:Node=main.world.qaren_evac
	var slides:=0
	var lava:=0
	var trace:Array=[]
	for i in 1800:
		if ctl.phase=="delivered":
			break
		var m:=_metric()
		slides+=int(m["slides"]>0)
		lava+=int(m["lava"])
		if i%100==0:trace.append([p.global_position.round(),ctl.worker.global_position.round(),ctl.reason])
		var local:Dictionary=_arrow().local_escort_point
		p.joy=Vector2.from_angle(_arrow().rotation) if _arrow().visible and bool(local.get("guide_show",false)) else Vector2.ZERO
		await frames(1)
	p.joy=Vector2.ZERO
	return {"delivered":ctl.phase=="delivered","slides":slides,"lava":lava,"trace":trace}

func _measure() -> void:
	var feet:=Vector2(390,830)
	var goal:=Vector2(650,705)
	# Exercise moving destinations; cache is bounded regardless of target count.
	for i in 20:
		GUIDE.heading(feet,Vector2(590+30*(i%9),640+30*(i/9)))
	GUIDE.heading(feet,goal)
	var searches: int=GUIDE._route_build_count
	var scans: int=GUIDE._goal_scan_count
	var legs: int=GUIDE._leg_scan_count
	var started:=Time.get_ticks_usec()
	var max_us:=0
	for i in 200:
		var t:=Time.get_ticks_usec()
		GUIDE.heading(feet,goal)
		max_us=maxi(max_us,Time.get_ticks_usec()-t)
	var average:=float(Time.get_ticks_usec()-started)/200.0
	check("route_cache_bound",GUIDE._routes.size()<=8 and GUIDE._route_order.size()<=8 and GUIDE._nodes.size()<=1950,[GUIDE._routes.size(),GUIDE._nodes.size(),GUIDE._route_build_count])
	check("warm_query_no_new_full_search",GUIDE._route_build_count==searches and GUIDE._goal_scan_count==scans and GUIDE._leg_scan_count==legs)
	print("QAREN_GUIDE_CPU_JSON "+JSON.stringify({"build_us":GUIDE._graph_build_us,"warm_average_us":average,"warm_max_us":max_us,"cache":GUIDE._routes.size(),"route_builds":GUIDE._route_build_count}))
