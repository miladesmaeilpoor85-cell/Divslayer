extends Node
## Native local encounter event semantics, path, save, restoration and original boss.
var main:Node
var failures:=0
func check(label:String,ok:bool,v:Variant="")->void:
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label+" "+str(v))
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func marker(id:String)->Node:
	for p in get_tree().get_nodes_in_group("quest_points"):
		if p.get_parent()==main.world.ysort and p.get_meta("point_id","")==id:return p
	return null
func boss()->Node:
	for b in get_tree().get_nodes_in_group("bosses"):
		if b.world==main.world and b.type=="matriarch":return b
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
	main.player.interact.emit(marker(id))
	await frames(2)
func clear_ordinary(w:Node)->void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==w and not e.shadowfen_brood_foe and e.type!="matriarch":e.queue_free()
	await frames(3)
func run(m:Node)->void:
	main=m
	Game.new_game("paladin")
	Game.Tut.skip()
	Game.set_q(1,"done")
	Game.set_q(2,"done")
	Game.set_q(3,"active")
	Game.state["defeated"]={"boss":true,"boss2":true}
	Game.v18()["seen"]["matriarch"]=true
	main.start_world()
	await frames(5)
	main.goto_map("shadowfen",Vector2(1093,554))
	await frames(45)
	var w:Node=main.world
	var ctl:Node=w.shadowfen_brood
	var b:Node=boss()
	check("real_expanded_world",w.size==Vector2(1200,2050) and w.hazards.size()==13 and w.stats["exits"]==3 and w.grass.size()==7)
	check("true_boss_old_anchor",is_instance_valid(b) and b.global_position==Vector2(692,200) and not b.engaged,b.global_position)
	check("dormant_nests_outside_arena",ctl.egg_nodes.size()==2 and not ctl.activated["west"] and not ctl.activated["east"] and w.count_arena("bogegg")==0)
	check("bridge_initially_solid",not ctl.bridge_open and w.wall_rects.has(ctl.BRIDGE))
	check("remote_inspect_rejected",Game.quest_point_interact("shadowfen","shadowfen_brood_east").is_empty())
	# Isolate collision and egg lifecycle; independent live-population suite covers fights.
	await clear_ordinary(w)
	var route:=[Vector2(1100,970),Vector2(1070,1170),Vector2(785,1170),Vector2(785,1460),Vector2(850,1570)]
	var ok:=true
	var hp:float=Game.hp
	for v in route:
		if not await walk(v):ok=false;break
	check("physical_east_route",ok and main.world==w and is_equal_approx(Game.hp,hp),main.player.global_position)
	check("local_native_activation",ctl.activated["east"] and not ctl.activated["west"] and not b.engaged)
	var gold:int=Game.state["gold"]
	var xp:int=Game.state["xp"]
	var first:Node=ctl.egg_nodes["east"][0]
	first.apply_status("burn",1.0,1.0)
	check("native_fire_destroys_one_egg",first.dead and ctl.resolved["east"]==[true,false])
	await frames(450)
	var child:Node=ctl.child_nodes["east"][1]
	check("actual_hatch_creates_live_toad",is_instance_valid(child) and child.type=="toad" and not child.dead and not ctl.site_cleared("east"))
	if is_instance_valid(child):
		child.hurt(child.hp+1,false,Vector2.ZERO)
	await frames(2)
	check("actual_native_child_death_resolves_site",ctl.site_cleared("east") and Game.state["gold"]==gold and Game.state["xp"]==xp)
	await talk("shadowfen_brood_east")
	check("native_talk_records_east",Game.shadowfen_brood_record()["east"] and not Game.shadowfen_brood_record()["west"])
	check("saved_east",Game.load_game() and Game.shadowfen_brood_record()["east"])
	main.goto_map("shadowfen",Vector2(340,1530))
	main.player.revive()
	await frames(5)
	w=main.world
	ctl=w.shadowfen_brood
	await clear_ordinary(w)
	check("committed_site_never_respawns",not ctl.egg_nodes.has("east") and ctl.egg_nodes.has("west"))
	for e in ctl.egg_nodes["west"]:
		e.hurt(e.hp+1,false,Vector2.ZERO)
	await frames(2)
	await talk("shadowfen_brood_west")
	check("both_sites_committed",Game.shadowfen_brood_record()["west"] and Game.shadowfen_brood_record()["east"] and not ctl.bridge_open)
	var h:int=Game.herbs()
	var ess:int=Game.essence()
	main.player.global_position=Vector2(600,1925)
	await frames(2)
	await talk("shadowfen_brood_altar")
	check("real_altar_opens_and_rewards_once",ctl.bridge_open and not w.wall_rects.has(ctl.BRIDGE) and Game.herbs()==h+2 and Game.essence()==ess+1)
	check("no_repeat_reward",Game.quest_point_interact("shadowfen","shadowfen_brood_altar").is_empty() and Game.herbs()==h+2)
	var returned:=true
	for v in [Vector2(600,1760),Vector2(455,1760),Vector2(455,1480),Vector2(455,1065),Vector2(435,1065),Vector2(430,970)]:
		if not await walk(v):returned=false;break
	check("physical_restored_bridge_return",returned,main.player.global_position)
	check("main_q3_still_unchanged",Game.q(3)=="active" and not Game.is_defeated("matriarch"))
	main.goto_map("shadowfen",Vector2(800,300))
	await frames(12)
	w=main.world
	ctl=w.shadowfen_brood
	b=boss()
	check("actual_old_boss_engaged_gates_closed",is_instance_valid(b) and b.engaged and ctl.closed and w.wall_rects.has(Rect2(370,1000,95,26)))
	b.die()
	await frames(6)
	check("actual_old_boss_victory_preserved",Game.is_defeated("matriarch") and not ctl.closed and not w.wall_rects.has(Rect2(370,1000,95,26)))
	Game.rehearsal=true
	main.goto_map("shadowfen",Vector2(600,500))
	await frames(5)
	check("original_rehearsal_arena_preserved",main.world.size==Vector2(1200,1000) and main.world.hazards.size()==9 and main.world.grass.size()==5 and main.world.shadowfen_brood==null)
	Game.rehearsal=false
	var old_ng:int=Game.ng()
	var old_herbs:int=Game.herbs()
	var old_essence:int=Game.essence()
	Game.start_ng()
	main.goto_map("shadowfen",Vector2(1093,554))
	await frames(5)
	check("ng_resets_story_but_retains_one_time_restoration",Game.ng()==old_ng+1 and Game.q(3)=="not_started" and not Game.is_defeated("matriarch") and Game.shadowfen_brood_record()["restored"] and main.world.shadowfen_brood.bridge_open and main.world.shadowfen_brood.egg_nodes.is_empty() and Game.herbs()==old_herbs and Game.essence()==old_essence)
	get_tree().quit(1 if failures else 0)
