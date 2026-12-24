extends Node
## Native story ridge and cold armour route, with actual map/hero instances.
var main: Node
var failures:=0
func check(label:String,ok:bool,detail:Variant="")->void:
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label+" "+str(detail))
func frames(n:int)->void:
	for i in n: await get_tree().physics_frame
func king()->Node:
	for b in get_tree().get_nodes_in_group("bosses"):
		if b.world==main.world and b.type=="boss2":return b
	return null
func point(id:String)->Node:
	for p in get_tree().get_nodes_in_group("quest_points"):
		if p.get_parent()==main.world.ysort and p.get_meta("point_id","")==id:return p
	return null
func walk(target:Vector2)->bool:
	for i in 720:
		var offset:Vector2=target-main.player.global_position
		if offset.length()<4.0:
			main.player.joy=Vector2.ZERO
			await frames(2)
			return true
		main.player.joy=offset.normalized()
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false
func talk(id:String)->void:
	main.player.interact.emit(point(id))
	await frames(2)
func run(m:Node)->void:
	main=m
	Game.new_game("paladin")
	Game.set_q(1,"done")
	Game.set_q(2,"active")
	Game.state["defeated"]={"boss":true}
	Game.v18()["seen"]["boss2"]=true
	main.start_world()
	await frames(5)
	main.goto_map("peaks",Vector2(573,890))
	await frames(45)
	var w:Node=main.world
	var b:Node=king()
	check("real_story_map_expanded",w.size==Vector2(2250,920) and w.hazards.size()==7 and w.hazard_layer.vents.size()==1)
	check("original_exits_and_new_enemies",w.stats["exits"]==7 and w.stats["enemies"]==11,w.stats)
	check("king_waits",is_instance_valid(b) and not b.engaged and b.global_position==Vector2(588,186),b.global_position)
	check("native_spring_stage",is_instance_valid(point("peaks_quench_spring")) and point("peaks_quench_valve")==null)
	check("remote_spring_refused",Game.quest_point_interact("peaks","peaks_quench_spring").is_empty() and not Game.peaks_quench_charged())
	# Isolate collision/route from combat; independent live-population suite covers fights.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==w and e!=b: e.queue_free()
	await frames(3)
	var route:= [Vector2(725,870),Vector2(1080,870),Vector2(1080,795),Vector2(1230,795),Vector2(1330,780),Vector2(1450,795),Vector2(1660,795),Vector2(1840,760),Vector2(1840,680),Vector2(2050,680),Vector2(2080,475)]
	var walk_ok:=true
	var hp:float=Game.hp
	for v in route:
		if not await walk(v):
			walk_ok=false
			break
	check("physical_south_route",walk_ok and main.world==w and is_equal_approx(Game.hp,hp),main.player.global_position)
	check("king_still_waiting_before_spring",not b.engaged and b.global_position==Vector2(588,186))
	var gold:int=Game.state["gold"]
	await talk("peaks_quench_spring")
	check("native_talk_charges_without_reward",Game.peaks_quench_charged() and Game.state["gold"]==gold and Game.q(2)=="active")
	check("valve_stage_now_instantiated",is_instance_valid(point("peaks_quench_valve")))
	check("retalk_no_reward",not Game.quest_point_interact("peaks","peaks_quench_spring").get("advanced",true) and Game.state["gold"]==gold)
	check("persisted_spring",Game.load_game() and Game.peaks_quench_charged())
	# Exercise actual map roundtrip and live local engagement after restoring the charge.
	main.goto_map("peaks",Vector2(820,190))
	main.player.revive()
	await frames(15)
	w=main.world
	b=king()
	check("local_king_engaged_and_gate_closed",b.engaged and w.peaks_quench.closed and w.wall_rects.has(Rect2(1150,160,30,260)))
	var before:=Game.quest_point_interact("peaks","peaks_quench_valve")
	check("far_king_does_not_consume",not before.get("advanced",true) and not w.peaks_quench.used)
	b.global_position=Vector2(730,190)
	b.heat=100.0
	b.armor=true
	b.vent=0.0
	b.inv=0.0
	b.staggered=0.0
	var old_hp:float=b.hp
	b.hurt(10.0,false,Vector2.ZERO)
	var armoured_damage:float=old_hp-b.hp
	await talk("peaks_quench_valve")
	check("real_vent_and_armor_open",w.peaks_quench.used and b.vent>0.0 and b.heat==0.0 and not b.armor)
	old_hp=b.hp
	b.hurt(10.0,false,Vector2.ZERO)
	check("native_hurt_increased", old_hp-b.hp>armoured_damage, [armoured_damage,old_hp-b.hp])
	check("no_second_release",not Game.quest_point_interact("peaks","peaks_quench_valve").get("advanced",true))
	b.die()
	await frames(6)
	check("actual_victory_reopens_gates",not w.peaks_quench.closed and not w.wall_rects.has(Rect2(1150,160,30,260)) and Game.is_defeated("boss2"))
	Game.rehearsal=true
	main.goto_map("peaks",Vector2(573,890))
	await frames(5)
	check("practice_original_map",main.world.size==Vector2(1150,920) and main.world.hazards.size()==4 and main.world.hazard_layer.vents.is_empty() and main.world.peaks_quench==null)
	Game.rehearsal=false
	get_tree().quit(1 if failures else 0)
