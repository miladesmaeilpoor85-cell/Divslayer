extends "res://tests/roadward_test.gd"
## Native synthetic touch on the expanded same-world marsh. Initial saved
## site flags are fixture inputs; actual altar Talk must open the bridge.
## Tests verify projection arithmetic rather than claiming GPU screenshots.
const GUIDE=preload("res://scripts/fx/shadowfen_nursery_guidance.gd")
const MAP=preload("res://scripts/ui/minimap.gd")

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(854,400)
	for locale in ["en","fa"]:
		await _case(locale)
	await _exit_case()
	await _measure()
	print("SHADOWFEN_GUIDANCE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _arrow()->Node:
	return main.world.fx.overlay.get_node("Compass")

func _new(locale:String,feet:Vector2,sites:bool,restored:=false,q3_active:=true)->void:
	if is_instance_valid(main.world):
		main._quit_to_title()
		await frames(9)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_q(1,"done")
	Game.set_q(2,"done")
	Game.set_q(3,"active" if q3_active else "complete")
	Game.brann_set("anvil")
	Game.state["defeated"]={"boss":true,"boss2":true} if q3_active else {"boss":true,"boss2":true,"matriarch":true}
	# Fixture only: simulate the two previously recorded sites. The altar
	# transition itself must use genuine native Talk and controller.
	Game.state["shadowfen_brood"]={"west":sites,"east":sites,"restored":restored}
	Game.set_lang(locale)
	Game.set_setting("left_hand",locale=="fa")
	Game.set_setting("ui",1)
	Game.set_setting("compass",1)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	main.start_world()
	await frames(8)
	main.goto_map("shadowfen",feet)
	await frames(20)
	# Isolate body-route safety from regular combat and the old optional Toad King; the real Matriarch
	# remains present, and its actual engagement is the handoff.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world and e.type!="matriarch":
			e.queue_free()
	await frames(3)

func _case(locale:String)->void:
	await _new(locale,Vector2(600,1925),false)
	var w:Node=main.world
	if not check_ready(w):return
	var north:Sprite2D=w.get_node("Ground")
	var south:Sprite2D=w.get_node("GroundSouth")
	check("native_split_ground_"+locale,w.size==Vector2(1200,2050) and north.texture.get_size()*north.scale==Vector2(1200,1000) and south.position==Vector2(0,1000) and south.texture.get_size()*south.scale==Vector2(1200,1050))
	for box in [Rect2(3,3,140,130),Rect2(6,6,400,300)]:
		var r:Array[Rect2]=MAP.village_ground_layout(w.size,box,1000.0)
		var merged:Rect2=r[0].merge(r[1])
		check("split_projection_"+locale+"_"+str(box.size.x),is_equal_approx(r[0].end.y,r[1].position.y) and is_equal_approx(r[0].size.x,r[1].size.x) and box.encloses(merged) and is_equal_approx(r[0].size.y/r[1].size.y,1000.0/1050.0) and is_equal_approx(merged.size.x/merged.size.y,1200.0/2050.0),r)
	check("expanded_camera_"+locale,main.player.cam.map_size==w.size and main.player.cam.limit_bottom>2050)
	var canonical:=Game.compass_point("shadowfen")
	check("matriarch_remains_canonical_"+locale,canonical.get("kind")=="boss" and canonical.get("pos")==Vector2(692,200) and _arrow().point==canonical and Game.world_graph()["shadowfen"]["h"]==2050,canonical)
	check("closed_actual_bridge_"+locale,not GUIDE.bridge_open(w) and w.wall_rects.has(GUIDE.BRIDGE))
	check("live_optional_markers_"+locale,not GUIDE.stations(w).is_empty() and not GUIDE.hud_text(main.player).is_empty(),GUIDE.stations(w).size())
	_check_layout(locale+"_default")
	Game.set_setting("ui",2)
	main.hud.apply_layout()
	await frames(5)
	_check_layout(locale+"_large")
	Game.set_setting("ui",1)
	main.hud.apply_layout()
	await frames(5)
	var closed_route:=await _follow("boss")
	check("closed_safe_compass_to_matriarch_"+locale,closed_route["reached"] and closed_route["slides"]==0 and closed_route["danger"]==0 and closed_route["hp_loss"]==0 and closed_route["bridge"]==0,closed_route)
	await _new(locale,Vector2(600,1925),true)
	w=main.world
	canonical=Game.compass_point("shadowfen")
	var before:=GUIDE._graph_builds
	check("prepared_but_bridge_still_closed_"+locale,Game.shadowfen_brood_record().get("west",false) and Game.shadowfen_brood_record().get("east",false) and not GUIDE.bridge_open(w) and w.wall_rects.has(GUIDE.BRIDGE))
	check("actual_altar_talk_"+locale,is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="shadowfen_brood_altar" and await real_button("talk"))
	await frames(25)
	check("persisted_restoration_actual_open_"+locale,Game.shadowfen_brood_record().get("restored",false) and GUIDE.bridge_open(w) and not w.wall_rects.has(GUIDE.BRIDGE))
	check("live_route_cache_invalidated_"+locale,GUIDE._graph_builds>before and _arrow().point==canonical and Game.compass_point("shadowfen")==canonical,[before,GUIDE._graph_builds])
	check("localized_open_tracker_"+locale,main.hud.quest_l.text==GUIDE.hud_text(main.player) and not GUIDE.hud_text(main.player).is_empty(),main.hud.quest_l.text)
	Game.set_setting("ui",2)
	main.hud.apply_layout()
	await frames(5)
	_check_layout(locale+"_open_large")
	Game.set_setting("ui",1)
	main.hud.apply_layout()
	await frames(5)
	var open_route:=await _follow("boss")
	check("open_uses_shorter_bridge_to_same_boss_"+locale,open_route["reached"] and open_route["slides"]==0 and open_route["danger"]==0 and open_route["hp_loss"]==0 and open_route["bridge"]>0 and open_route["distance"]<closed_route["distance"],{"closed":closed_route,"open":open_route})

func check_ready(w:Node)->bool:
	var valid:bool=is_instance_valid(w) and w.key=="shadowfen" and w.has_node("GroundSouth")
	check("expanded_real_world",valid)
	return valid

func _check_layout(label:String)->void:
	var q:Control=main.hud.quest
	var rect:=q.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,q.size)
	var overlap:=false
	for r:Rect2 in main.hud.pad.clue_label_blockers():
		if rect.intersects(r):overlap=true
	check("mobile_hud_"+label,get_viewport().get_visible_rect().encloses(rect) and not overlap and q.size.y<=75.0 and main.hud.quest_l.text_direction==(Control.TEXT_DIRECTION_RTL if Game.lang=="fa" else Control.TEXT_DIRECTION_LTR),rect)

func _exit_case()->void:
	await _new("en",Vector2(600,1925),true,true,false)
	check("canonical_peaks_exit_after_matriarch",Game.compass_point("shadowfen").get("to")=="peaks")
	var route:=await _follow("peaks")
	check("actual_peaks_exit_from_south",route["reached"] and route["slides"]==0 and route["danger"]==0 and route["hp_loss"]==0,route)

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
	var bridge:=0
	var hp:float=Game.hp
	var low:=hp
	var distance:=0.0
	var prev:Vector2=p.global_position
	for i in 3000:
		if mode=="peaks" and main.world.key=="peaks":
			reached=true
			break
		if main.switching:
			await frames(1)
			continue
		if main.world.key!="shadowfen":break
		if mode=="boss" and not Game.fight.is_empty():
			reached=Game.fight.get("type","")=="matriarch" and is_instance_valid(main.world.shadowfen_brood.sorceress) and main.world.shadowfen_brood.sorceress.engaged and main.world.shadowfen_brood.closed
			break
		slides+=int(p.get_slide_collision_count()>0)
		for h in main.world.hazards:
			danger+=int(h["rect"].intersects(p.body_rect()))
		bridge+=int(GUIDE.BRIDGE.intersects(p.body_rect()))
		low=minf(low,Game.hp)
		distance+=prev.distance_to(p.global_position)
		prev=p.global_position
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
	return {"fight":Game.fight.get("type",""),"reached":reached,"slides":slides,"danger":danger,"bridge":bridge,"hp_loss":hp-low,"distance":distance,"map":main.world.key,"feet":p.global_position,"trace":trace}

func _measure()->void:
	await _new("en",Vector2(600,1925),true,true,true)
	var target:={"pos":Vector2(692,200),"kind":"boss","exit":false}
	GUIDE.heading(main.world,Vector2(600,1925),target)
	var before:=GUIDE._graph_builds
	var started:=Time.get_ticks_usec()
	var max_us:=0
	for i in 200:
		var t:=Time.get_ticks_usec()
		GUIDE.heading(main.world,Vector2(600,1925),target)
		max_us=maxi(max_us,Time.get_ticks_usec()-t)
	check("bounded_route_cache_and_warm_builds",GUIDE._routes.size()<=8 and GUIDE._nodes.size()<=2680 and GUIDE._graph_builds==before,[GUIDE._routes.size(),GUIDE._nodes.size(),before])
	print("SHADOWFEN_GUIDE_CPU_JSON "+JSON.stringify({"graph_build_us":GUIDE._graph_us,"warm_average_us":float(Time.get_ticks_usec()-started)/200.0,"warm_max_us":max_us,"cache":GUIDE._routes.size(),"builds":GUIDE._graph_builds}))
