extends "res://tests/roadward_test.gd"
## Real touch movement on exact expanded map. Actor/phase checks are native;
## texture geometry is structural, not a rendered or Android screenshot.
const GUIDE=preload("res://scripts/fx/peaks_ridge_guidance.gd")
const MAP=preload("res://scripts/ui/minimap.gd")

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(854,400)
	for locale in ["en","fa"]:
		await _case(locale)
	await _vent_status()
	_measure()
	print("PEAKS_GUIDANCE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _arrow()->Node:
	return main.world.fx.overlay.get_node("Compass")

func _new(locale:String,feet:Vector2,active:bool)->void:
	if is_instance_valid(main.world):
		main._quit_to_title()
		await frames(9)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_q(1,"done")
	Game.set_q(2,"active" if active else "complete")
	Game.brann_set("anvil")
	Game.state["defeated"]={"boss":true} if active else {"boss":true,"boss2":true}
	Game.set_lang(locale)
	Game.set_setting("left_hand",locale=="fa")
	Game.set_setting("ui",1)
	Game.set_setting("compass",1)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	main.start_world()
	await frames(8)
	main.goto_map("peaks",feet)
	await frames(20)
	# Isolate route safety from ordinary encounters. The King remains a
	# genuine live actor, engagement is the actual guidance handoff.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world and not e.boss:
			e.queue_free()
	await frames(3)

func _case(locale:String)->void:
	await _new(locale,Vector2(2080,475),true)
	var w:Node=main.world
	if not check_ready(w):return
	var west:Sprite2D=w.get_node("Ground")
	var east:Sprite2D=w.get_node("GroundEast")
	check("native_split_ground_"+locale,w.size==Vector2(2250,920) and west.texture.get_size()*west.scale==Vector2(1150,920) and east.position==Vector2(1150,0) and east.texture.get_size()*east.scale==Vector2(1100,920))
	for box in [Rect2(3,3,140,130),Rect2(6,6,400,300)]:
		var r:Array[Rect2]=MAP.peaks_ground_layout(w.size,box)
		var merged:Rect2=r[0].merge(r[1])
		check("split_projection_"+locale+"_"+str(box.size.x),is_equal_approx(r[0].end.x,r[1].position.x) and is_equal_approx(r[0].size.y,r[1].size.y) and box.encloses(merged) and is_equal_approx(r[0].size.x/r[1].size.x,1150.0/1100.0) and is_equal_approx(merged.size.x/merged.size.y,2250.0/920.0),r)
	check("expanded_camera_"+locale,main.player.cam.map_size==w.size and main.player.cam.limit_right>2250)
	var canonical:=Game.compass_point("peaks")
	check("actual_king_still_canonical_"+locale,canonical.get("kind")=="boss" and canonical.get("pos")==Vector2(588,186) and _arrow().point==canonical and Game.world_graph()["peaks"]["w"]==2250,canonical)
	check("real_spring_marker_"+locale,GUIDE.stations(w).size()==1 and GUIDE.stations(w)[0].get_meta("point_id")=="peaks_quench_spring")
	check("actual_spring_talk_"+locale,is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="peaks_quench_spring" and await real_button("talk") and Game.peaks_quench_charged())
	await frames(25)
	check("charged_marker_and_boss_unchanged_"+locale,GUIDE.stations(w).size()==2 and Game.compass_point("peaks")==canonical and _arrow().point==canonical)
	check("localized_tracker_"+locale,main.hud.quest_l.text==GUIDE.hud_text(main.player) and not GUIDE.hud_text(main.player).is_empty(),main.hud.quest_l.text)
	_check_layout(locale+"_default")
	Game.set_setting("ui",2)
	main.hud.apply_layout()
	await frames(5)
	_check_layout(locale+"_large")
	Game.set_setting("ui",1)
	main.hud.apply_layout()
	await frames(5)
	var route:=await _follow("boss")
	check("real_safe_compass_to_king_handoff_"+locale,route["reached"] and route["slides"]==0 and route["danger"]==0 and route["hp_loss"]==0 and main.world.key=="peaks",route)
	await _new(locale,Vector2(2080,475),false)
	check("real_forest_target_after_kill_"+locale,Game.compass_point("peaks").get("to")=="forest" and GUIDE.stations(main.world).is_empty())
	var retreat:=await _follow("forest")
	check("real_forest_exit_from_east_"+locale,retreat["reached"] and retreat["slides"]==0 and retreat["danger"]==0 and retreat["hp_loss"]==0,retreat)

func check_ready(w:Node)->bool:
	var valid:bool=is_instance_valid(w) and w.key=="peaks" and w.has_node("GroundEast")
	check("expanded_real_world",valid)
	return valid

func _check_layout(label:String)->void:
	var q:Control=main.hud.quest
	var rect:=q.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,q.size)
	var overlap:=false
	for r:Rect2 in main.hud.pad.clue_label_blockers():
		if rect.intersects(r):overlap=true
	check("mobile_hud_"+label,get_viewport().get_visible_rect().encloses(rect) and not overlap and q.size.y<=75.0 and main.hud.quest_l.text_direction==(Control.TEXT_DIRECTION_RTL if Game.lang=="fa" else Control.TEXT_DIRECTION_LTR),rect)

func _vent_status()->void:
	await _new("en",Vector2(1510,270),true)
	var layer:Node=main.world.hazard_layer
	var saw_cross:=false
	var saw_wait_cold:=false
	var saw_warn:=false
	var saw_hot:=false
	for i in 300:
		var v:Dictionary=layer.vents[0]
		var msg:=GUIDE.hud_text(main.player)
		if not bool(v["warn"]) and not bool(v["hot"]):
			if "cross now" in msg:saw_cross=true
			if "Wait" in msg:saw_wait_cold=true
		elif bool(v["warn"]):saw_warn=saw_warn or "Wait" in msg
		else:saw_hot=saw_hot or "Wait" in msg
		await frames(1)
	check("native_vent_clock_safe_instructions",saw_cross and saw_wait_cold and saw_warn and saw_hot,[saw_cross,saw_wait_cold,saw_warn,saw_hot])

func _follow(mode:String)->Dictionary:
	var p:Node=main.player
	var trace:Array=[]
	var pad:Control=main.hud.pad
	var xform:=pad.get_global_transform_with_canvas()
	var origin:=Vector2(pad.size.x-110.0 if bool(Game.settings.get("left_hand",false)) else 110.0,pad.size.y-100.0)
	var ev:=InputEventScreenTouch.new()
	ev.index=19
	ev.position=xform*origin
	ev.pressed=true
	get_viewport().push_input(ev,true)
	await frames(1)
	var last:=ev.position
	var reached:=false
	var slides:=0
	var danger:=0
	var hp:float=Game.hp
	var low:=hp
	for i in 2200:
		if mode=="forest" and main.world.key=="forest":
			reached=true
			break
		if main.switching:
			await frames(1)
			continue
		if main.world.key!="peaks":break
		if mode=="boss" and not Game.fight.is_empty():
			reached=Game.fight.get("type","")=="boss2" and is_instance_valid(main.world.peaks_quench.king) and main.world.peaks_quench.king.engaged and main.world.peaks_quench.closed
			break
		slides+=int(p.get_slide_collision_count()>0)
		for h in main.world.hazards:
			danger+=int(h["rect"].intersects(p.body_rect()))
		for v in main.world.hazard_layer.vents:
			danger+=int(v["rect"].intersects(p.body_rect()))
		low=minf(low,Game.hp)
		if i%80==0:trace.append(p.global_position.round())
		var dir:=Vector2.from_angle(_arrow().rotation)
		var drag:=InputEventScreenDrag.new()
		drag.index=19
		drag.position=xform*(origin+dir*48.0)
		drag.relative=drag.position-last
		last=drag.position
		get_viewport().push_input(drag,true)
		await frames(1)
	ev=InputEventScreenTouch.new()
	ev.index=19
	ev.position=last
	get_viewport().push_input(ev,true)
	await frames(2)
	return {"reached":reached,"slides":slides,"danger":danger,"hp_loss":hp-low,"map":main.world.key,"feet":p.global_position,"trace":trace}

func _measure()->void:
	var target:={"pos":Vector2(588,186),"kind":"boss","exit":false}
	GUIDE.heading(Vector2(2080,475),target)
	var started:=Time.get_ticks_usec()
	var max_us:=0
	for i in 200:
		var t:=Time.get_ticks_usec()
		GUIDE.heading(Vector2(2080,475),target)
		max_us=maxi(max_us,Time.get_ticks_usec()-t)
	check("bounded_route_cache",GUIDE._routes.size()<=8 and GUIDE._nodes.size()<=2250,[GUIDE._routes.size(),GUIDE._nodes.size()])
	print("PEAKS_GUIDE_CPU_JSON "+JSON.stringify({"graph_build_us":GUIDE._graph_us,"warm_average_us":float(Time.get_ticks_usec()-started)/200.0,"warm_max_us":max_us,"cache":GUIDE._routes.size()}))
