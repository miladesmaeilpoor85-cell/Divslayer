extends "res://tests/roadward_test.gd"
## Native synthetic touch joystick/Talk at 854x400; map foreground projection
## is checked structurally, not falsely reported as a device screenshot.
const GUIDE=preload("res://scripts/fx/zabol_expansion_guidance.gd")
const MAP=preload("res://scripts/ui/minimap.gd")

func run(m:Node)->void:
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
	for locale in ["en","fa"]:
		await _measures_case(locale)
	await _tutorial_priority()
	await _forest_and_caravan()
	_measure()
	print("ZABOL_GUIDANCE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _arrow()->Node:
	return main.world.fx.overlay.get_node("Compass")

func _new(locale:String,feet:Vector2,tutorial:=false)->void:
	main._quit_to_title()
	await frames(8)
	Game.new_game("warrior")
	if not tutorial:Game.Tut.skip()
	Game.set_lang(locale)
	Game.set_setting("left_hand",locale=="fa")
	Game.set_setting("ui",1)
	main.start_world()
	await frames(8)
	main.goto_map("village",feet)
	await frames(20)

func _check_projection(label:String)->void:
	var w:Node=main.world
	var north:Sprite2D=w.get_node("Ground")
	var south:Sprite2D=w.get_node("SouthDistrictGround")
	check("native_split_ground_"+label,w.size==Vector2(900,1350) and north.texture.get_size()*north.scale==Vector2(900,650) and south.position==Vector2(0,650) and south.texture.get_size()*south.scale==Vector2(900,700))
	for box in [Rect2(3,3,140,130),Rect2(6,6,400,300)]:
		var r:Array[Rect2]=MAP.village_ground_layout(w.size,box)
		var merged:Rect2=r[0].merge(r[1])
		check("split_projection_"+label+"_"+str(box.size.x),is_equal_approx(r[0].end.y,r[1].position.y) and is_equal_approx(r[0].size.x,r[1].size.x) and box.encloses(merged) and is_equal_approx(r[0].size.y/r[1].size.y,650.0/700.0) and is_equal_approx(merged.size.x/merged.size.y,900.0/1350.0),r)
	check("expanded_camera_size_"+label,main.player.cam.map_size==w.size and main.player.cam.limit_bottom>1350)

func _measures_case(locale:String)->void:
	await _new(locale,Vector2(540,575))
	_check_projection(locale)
	var canonical:=Game.compass_point("village")
	check("north_original_objective_"+locale,not canonical.is_empty() and _arrow().local_measures_point.is_empty())
	if not await travel([Vector2(540,710),Vector2(540,810),Vector2(300,810),Vector2(300,875)],locale+"_south"):return
	var p:Node=main.player
	var ctl:Node=main.world.measures
	check("real_south_court_arrival_"+locale,main.world.key=="village" and p.global_position.y>850.0 and main.player.cam.get_screen_center_position().y>650.0 and not ctl.active(),p.global_position)
	check("real_parcel_talk_"+locale,is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="measure_parcel_a" and await real_button("talk") and ctl.selected=="A")
	await frames(25)
	check("deliberate_local_scale_marker_"+locale,ctl.active() and _arrow().local_measures_point.get("pos")==Vector2(450,940) and Game.compass_point("village")==canonical and _arrow().point==canonical)
	check("compact_status_localized_"+locale,main.hud.quest_l.text==GUIDE.hud_text(p) and "\n" in main.hud.quest_l.text)
	_check_layout(locale+"_default")
	Game.set_setting("ui",2)
	main.hud.apply_layout()
	await frames(5)
	_check_layout(locale+"_large")
	Game.set_setting("ui",1)
	main.hud.apply_layout()
	await frames(5)
	var scale:=await _follow("scale")
	check("actual_compass_around_cabinet_"+locale,scale["reached"] and scale["slides"]==0 and scale["portal"]==0,scale)
	# Manually decline the optional local route by leaving the court as an
	# ordinary exploration action. The original north compass then takes over.
	if not await travel([Vector2(450,940),Vector2(540,940),Vector2(540,710)],locale+"_leave_activity"):return
	await frames(25)
	check("original_target_restored_"+locale,_arrow().local_measures_point.is_empty() and not ctl.active() and Game.compass_point("village")==canonical and main.hud.quest_l.text==Game.objective())
	var north:=await _follow("npc")
	check("north_compass_avoids_seam_and_internal_gate_"+locale,north["reached"] and north["slides"]==0 and north["portal"]==0,north)

func _check_layout(label:String)->void:
	var q:Control=main.hud.quest
	var rect:=q.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,q.size)
	var overlap:=false
	for r:Rect2 in main.hud.pad.clue_label_blockers():
		if rect.intersects(r):overlap=true
	check("mobile_hud_"+label,get_viewport().get_visible_rect().encloses(rect) and not overlap and q.size.y<=75.0 and main.hud.quest_l.text_direction==(Control.TEXT_DIRECTION_RTL if Game.lang=="fa" else Control.TEXT_DIRECTION_LTR),rect)

func _tutorial_priority()->void:
	await _new("en",Vector2(300,875),true)
	var p:Node=main.player
	var canonical:=Game.compass_point("village")
	check("tutorial_actual_target_in_south",not Game.Tut.target().is_empty() and canonical.get("pos")==Game.Tut.target().get("pos"),canonical)
	check("tutorial_parcel_real_talk",is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="measure_parcel_a" and await real_button("talk") and main.world.measures.selected=="A")
	await frames(25)
	check("tutorial_priority_not_overridden",_arrow().local_measures_point.is_empty() and _arrow().point==canonical and Game.compass_point("village")==canonical and main.hud.quest_l.text==Game.objective())
	# A paused/away drill is also protected: keep the actual canonical
	# campaign or tutorial target, whichever the existing Game chooses.
	Game.Tut.start()
	await frames(25)
	check("active_away_drill_not_overridden",Game.Tut.active() and _arrow().local_measures_point.is_empty() and _arrow().point==Game.compass_point("village") and main.hud.quest_l.text==Game.objective())
	Game.Tut.set_step("")
	await frames(25)
	var north:=await _follow("npc")
	check("tutorial_actual_north_talk_route",north["reached"] and north["slides"]==0 and north["portal"]==0,north)

func _forest_and_caravan()->void:
	await _new("en",Vector2(450,1150))
	# Existing campaign step is seeded by its own story transition; then
	# follow only the real north/east compass through the actual forest exit.
	Game.elder_lines()
	Game.stats_changed.emit()
	await frames(25)
	check("forest_actual_canonical_exit",Game.compass_point("village").get("to")=="forest")
	var forest:=await _follow("forest")
	check("forest_exit_from_expanded_south",forest["reached"] and forest["slides"]==0 and forest["portal"]==0,forest)
	if main.world.key!="forest":return
	await frames(30)
	check("old_forest_return_actual_touch",await touch_move(Vector2(-30,334),"village"))
	await frames(25)
	check("old_return_anchor_unchanged",main.world.key=="village" and main.player.global_position.distance_to(Vector2(863,334))<24.0,main.player.global_position)
	if main.world.key!="village":return
	if not await travel([Vector2(540,365),Vector2(540,575),Vector2(540,710),Vector2(540,825)],"intentional_caravan_approach"):return
	# Explicit selected exit test: only the caravan target is allowed to
	# intersect its own auto-trigger; gameplay still uses native touch.
	var caravan:=await _follow("caravan")
	check("intentional_caravan_gate_usable",caravan["reached"] and caravan["slides"]==0,caravan)
	if main.world.key!="zabol_caravanserai":return
	await frames(30)
	check("old_caravan_return_actual_touch",await touch_move(Vector2(740,-30),"village"))
	await frames(25)
	check("old_caravan_anchor_unchanged",main.world.key=="village" and main.player.global_position.distance_to(Vector2(740,575))<24.0,main.player.global_position)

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
	var portal:=0
	var portal_rect:=Rect2(680,630,120,20)
	for i in 1500:
		if mode=="forest" and main.world.key=="forest" or mode=="caravan" and main.world.key=="zabol_caravanserai":
			reached=true
			break
		if main.switching:
			await frames(1)
			continue
		if main.world.key!="village":break
		if mode=="scale" and p.global_position.distance_to(Vector2(450,940))<43.0:
			reached=true
			break
		if mode=="npc" and is_instance_valid(p.near_npc) and p.near_npc.global_position.distance_to(Vector2(Game.compass_point("village")["pos"]))<2.0:
			reached=true
			break
		slides+=int(p.get_slide_collision_count()>0)
		if portal_rect.intersects(p.body_rect()):portal+=1
		if i%50==0:trace.append(p.global_position.round())
		var arrow:Node=_arrow()
		var dir:=Vector2.from_angle(arrow.rotation)
		if mode=="caravan":
			var guide:=GUIDE.heading(p.global_position,{"pos":Vector2(740,640),"to":"zabol_caravanserai","exit":true})
			dir=(guide-(p.global_position-Vector2(0,17))).normalized()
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
	await frames(10)
	return {"reached":reached,"slides":slides,"portal":portal,"map":main.world.key,"feet":p.global_position,"trace":trace}

func _measure()->void:
	var target:={"pos":Vector2(443,334),"kind":"npc","exit":false}
	GUIDE.heading(Vector2(450,1150),target)
	var started:=Time.get_ticks_usec()
	var max_us:=0
	for i in 200:
		var t:=Time.get_ticks_usec()
		GUIDE.heading(Vector2(450,1150),target)
		max_us=maxi(max_us,Time.get_ticks_usec()-t)
	check("bounded_route_cache",GUIDE._routes.size()<=8 and GUIDE._nodes.size()<=1320,[GUIDE._routes.size(),GUIDE._nodes.size()])
	print("ZABOL_GUIDE_CPU_JSON "+JSON.stringify({"graph_build_us":GUIDE._graph_us,"warm_average_us":float(Time.get_ticks_usec()-started)/200.0,"warm_max_us":max_us,"cache":GUIDE._routes.size()}))
