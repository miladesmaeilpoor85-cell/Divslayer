extends "res://tests/roadward_test.gd"
## Isolate pathfinding from combat. Start at the real latch, open using native
## Talk, physically enter and then follow only the live compass heading.
## The real inscription/return objective is never replaced by the side room.
func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size = Vector2i(1280,576)
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	for locale in ["en","fa"]:
		for route in ["inscription","boss","return"]:
			await _walk_from_reliquary(locale,route)
	print("RELIQUARY_COMPASS_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _walk_from_reliquary(locale: String, route: String) -> void:
	var returning := route=="return"
	var tag := locale + "_" + route
	main._quit_to_title()
	await frames(7)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang(locale)
	Game.set_setting("left_hand",locale=="fa")
	Game.set_q(1,"complete" if returning else "active")
	Game.set_quest_step("q1","crypt_inscription" if route=="inscription" else "boss_ready")
	if returning:
		Game.state["defeated"]={"boss":true}
	main.start_world()
	await frames(8)
	main.goto_map("dungeon",Vector2(150,76))
	await frames(8)
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and foe.world==main.world:
			foe.queue_free()
	await frames(8)
	var p: Node=main.player
	var compass: Node=main.world.fx.overlay.get_node("Compass")
	var canonical:=Game.compass_point("dungeon")
	var expected: bool = canonical.get("to")=="forest" if returning else (canonical.get("kind")=="boss" if route=="boss" else canonical.get("pos")==Vector2(760,540))
	check("canonical_"+tag,expected,canonical)
	check("real_locked_room_"+tag,is_instance_valid(main.world.reliquary) and not main.world.reliquary.opened and not compass._reliquary_egress)
	check("real_latch_talk_"+tag,is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="reliquary_latch" and await real_button("talk") and main.world.reliquary.opened)
	await frames(5)
	check("no_outside_route_change_"+tag,not compass._reliquary_egress and Game.compass_point("dungeon")==canonical)
	if not main.world.reliquary.opened:return
	if not await touch_move(Vector2(60,76)):check("actual_room_entry_"+tag,false,p.global_position);return
	var interior := Vector2(26,52) if locale=="fa" else Vector2(60,76)
	if not await touch_move(interior):check("interior_align_"+tag,false,p.global_position);return
	await frames(12)
	check("actual_room_entry_"+tag,Rect2(0,0,80,80).encloses(p.body_rect()) and compass._reliquary_egress,p.global_position)
	check("compass_visible_inside_"+tag,compass.visible and compass.point==canonical)
	var hp0:=Game.hp
	var slides:=0
	var hazard_frames:=0
	var early_switch:=false
	var same_target:=true
	var south_egress:=false
	var handed_off:=false
	var trace: Array=[]
	var reached:=false
	var hp_before_handoff:=hp0
	for i in 1000:
		if main.switching or main.world.key!="dungeon":
			early_switch = not returning
			break
		if route=="inscription" and is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="crypt_inscription":
			reached=true
			break
		# Boss-ready navigation ends at the actual encounter handoff; do not
		# follow a compass into live combat or count deliberate boss damage
		# as a route collision. The boss may respawn via the real Q1 gate.
		if route=="boss" and not Game.fight.is_empty():
			reached=Game.fight.get("type","")=="boss" and live_arzhang_count()==1
			break
		hp_before_handoff=Game.hp
		var feet: Vector2=p.global_position
		if p.get_slide_collision_count()>0:slides+=1
		for h in main.world.hazards:
			if h["rect"].intersects(p.body_rect()):hazard_frames+=1
		if feet.y>120 and feet.x>53 and feet.x<67:
			south_egress=true
		if feet.y>125 and not compass._reliquary_egress:handed_off=true
		same_target = same_target and Game.compass_point("dungeon")==canonical
		if i%45==0:trace.append(feet.round())
		p.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
	p.joy=Vector2.ZERO
	if route!="boss":
		await frames(45)
	if returning:reached=main.world.key=="forest"
	check("south_opening_"+tag,south_egress and handed_off,trace)
	check("real_canonical_destination_"+tag,reached and not early_switch,[main.world.key,p.global_position,trace])
	var route_hp: float=hp_before_handoff if route=="boss" else Game.hp
	check("zero_wall_hazard_"+tag,slides==0 and hazard_frames==0 and is_equal_approx(route_hp,hp0),[slides,hazard_frames,route_hp,hp0])
	if route=="boss":
		check("actual_boss_handoff_"+tag,reached and live_arzhang_count()==1 and canonical.get("kind")=="boss",Game.fight)
	check("unchanged_objective_"+tag,same_target and Game.reliquary_state()["open"] and not Game.reliquary_state()["claimed"])
