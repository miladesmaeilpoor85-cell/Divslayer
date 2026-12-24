extends "res://tests/caravan_cargo_independent_qa.gd"
## Real native joystick/Talk/attack/spell/potion gestures. A chapter-four
## equipment checkpoint is staged; no enemy hp, AI, damage, loot or hero
## combat stats are modified after setup. Run with disposable user://.
const HIGHLAND:="alborz_highland"
const PARENT_MAP:="alborz"
const BEACON:="highland_beacon"
const FORK:="highland_fork"
const ACTION_FINGER:=12
const HighlandCompass=preload("res://scripts/fx/compass.gd")
var action_counts:Dictionary={}
var loot_before:Dictionary={}

func controller()->Node:
	return main.world.get("highland") if main.world.key==HIGHLAND else null

func highland_phase()->String:
	var c:=controller()
	return str(c.get("phase")) if is_instance_valid(c) else ""

func highland_route()->String:return str(Game.state.get("highland_route",""))
func highland_done()->bool:return bool(Game.state.get("highland_done",false))

func patrols()->Array:
	var out:Array=[]
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and not n.dead and n.world==main.world and not n.is_queued_for_deletion():out.append(n)
	return out

## JSON numbers reload as floats; compare exact semantic state, including
## every nested quest field, rather than misclassifying 0 and 0.0 as progress.
func normalized_numbers(value:Variant)->Variant:
	if value is Dictionary:
		var out:Dictionary={}
		for k in value:out[k]=normalized_numbers(value[k])
		return out
	if value is Array:
		return value.map(func(v):return normalized_numbers(v))
	if value is float and is_equal_approx(value,round(value)):
		return int(round(value))
	return value

func story_snapshot()->Dictionary:
	return normalized_numbers({"q":[Game.q(1),Game.q(2),Game.q(3)],"brann":Game.brann(),"c2":Game.Ch2.st(),"c3":Game.Ch3.st(),"c4":Game.Ch4.st(),"defeated":Game.state.get("defeated",{}),"sigils":Game.shrines_done()})

func ledger_snapshot()->Dictionary:
	return normalized_numbers({"gold":money(),"xp":int(Game.state.get("xp",0)),"level":Game.lvl(),"contracts":Game.state.get("contracts",{}),"kills":Game.state.get("v18",{}).get("kills",{}),"lifetime_kills":Game.Ach.stat("kills"),"bag":Game.Gear.bag(),"equipped":Game.Gear.eq()})

func setup_checkpoint(cls:String)->Dictionary:
	seed(18961)
	Game.new_game(cls);Game.Tut.skip()
	# Slightly weaker ordinary chapter-four equipment than the existing
	# level-20/weapon-6 scout benchmark; no test ATK/HP or invulnerability.
	Game.state["level"]=19;Game.state["weapon"]=4;Game.state["armor"]=5
	Game.state["potions"]=5;Game.state["gold"]=500;Game.state["xp_next"]=100000
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.brann_set("done");Game.Ch2.set_step("done");Game.Ch3.set_step("done");Game.Ch4.set_step("rescue")
	Game.state["defeated"]={"boss":true,"boss2":true,"matriarch":true,"arbiter":true,"glaciertitan":true,"ancientwyrm":true,"kondrow":true,"zahhak":true}
	main.player.revive()
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)
	action_counts={}
	return story_snapshot()

func parent_enter(label:String)->bool:
	# Staged nearest legal parent checkpoint, followed by actual gate movement.
	main.goto_map(PARENT_MAP,Vector2(620,80))
	for n in patrols():n.set_physics_process(false)
	await frames(45)
	var gate_found:=false
	for a in get_tree().get_nodes_in_group("exits"):
		if main.world.is_ancestor_of(a) and a.get_meta("to","")==HIGHLAND:
			gate_found=a.get_meta("rect")==Rect2(560,0,120,20)
	check(label+"_actual_parent_gate",gate_found)
	if not gate_found:return false
	var ok:=await cross_exit(Vector2.UP,HIGHLAND)
	check(label+"_physical_highland_entry",ok and main.player.global_position.distance_to(Vector2(1000,1440))<3 and main.world.scene_file_path=="res://scenes/maps/alborz_highland.tscn" and main.world.size==Vector2(2000,1500),[main.world.key,main.player.global_position])
	return ok

func path_walk(points:Array,label:String)->bool:
	for pos:Vector2 in points:
		if not await walk_to(pos,HIGHLAND,1500):
			check(label+"_walk_failed",false,[pos,main.player.global_position,patrols().size(),Game.hp])
			return false
	return true

func outpost_path(route:String,at_fork:=true)->Array:
	var x:float=520 if route=="west" else 1480
	return ([Vector2(1000,1120)] if at_fork else [])+[Vector2(750 if route=="west" else 1250,1010),Vector2(x,900),Vector2(x,740)]

func outpost_to_fork(route:String)->Array:
	return [Vector2(520 if route=="west" else 1480,900),Vector2(750 if route=="west" else 1250,1010),Vector2(1000,1120)]

func beacon_path(route:String)->Array:
	var x:float=520 if route=="west" else 1480
	return [Vector2(x,350),Vector2(1000,350),Vector2(1000,150)]

func native_read_id(id:String,label:String)->bool:
	var n:Node=main.player.near_npc
	check(label+"_native_marker",is_instance_valid(n) and n.get_meta("point_id","")==id and n.scene_file_path.ends_with("/"+id+".tscn"),main.player.global_position)
	return await read(id)

func action_touch(id:String)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new()
	down.index=ACTION_FINGER;down.position=pos;down.pressed=true
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(ACTION_FINGER,"")==id
	await frames(1)
	var up:=InputEventScreenTouch.new()
	up.index=ACTION_FINGER;up.position=pos;up.pressed=false
	get_viewport().push_input(up,true)
	await frames(1)
	if ok:action_counts[id]=int(action_counts.get(id,0))+1
	return ok

func closest_enemy()->Node:
	var best:Node=null
	var distance:=INF
	for n in patrols():
		var d:float=main.player.pc().distance_to(n.center())
		if d<distance:distance=d;best=n
	return best

## Tangential avoidance for the bot only: if a straight movement contact
## persists, move sideways around the wall. Native collision, AI and attacks
## remain production; this is not a proof of every player path.
func fight_real(label:String,original:Array,death_count:Array,stop_at_one:=false)->bool:
	var p:Node=main.player
	var start_hits:int=p.hits_landed
	var start_swings:int=p.swings
	var start_damage:float=p.damage_taken
	var saw_ai:=false
	var moved_enemy:=false
	var homes:Dictionary={}
	for n in original:
		homes[n.get_instance_id()]=n.global_position
	var cooldown:=0
	var spell_cd:=0
	var potion_cd:=0
	var avoidance:=0
	var detour:=Vector2.ZERO
	var steps:=0
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:
		joystick_touch(false);check(label+"_attack_joystick_acquired",false);return false
	for i in 3000:
		if p.dead or main.world.key!=HIGHLAND or get_tree().paused:break
		if patrols().is_empty() or (stop_at_one and death_count[0]>=1):break
		var target:=closest_enemy()
		if not is_instance_valid(target):break
		for n in patrols():
			saw_ai=saw_ai or bool(n.alert)
			moved_enemy=moved_enemy or n.global_position.distance_to(homes.get(n.get_instance_id(),n.global_position))>10
		var to:Vector2=target.center()-p.pc()
		var d:float=to.length()
		var move:=to.normalized() if d>44 else Vector2.ZERO
		if p.get_slide_collision_count()>0 and d>65 and avoidance<=0:
			# Follow one free wall edge, then resume pursuit.
			var col:KinematicCollision2D=p.get_slide_collision(0)
			var tangent:=col.get_normal().orthogonal()
			detour=tangent if tangent.dot(to)>=0 else -tangent
			avoidance=42 if absf(tangent.dot(to))>0.1 else 60
		if avoidance>0 and d>70:
			move=detour
			avoidance-=1
		joystick_drag(move)
		if d<67 and cooldown<=0 and p.atk_cd<=0.0:
			await action_touch("attack")
			cooldown=13
		elif d<245 and spell_cd<=0 and (Game.cls=="mage" or avoidance>0) and Game.mp>4:
			# Ordinary equipped bolt; no direct damage or caster calls.
			await action_touch("skill1")
			spell_cd=90
		if Game.hp<Game.max_hp()*0.35 and potions()>0 and potion_cd<=0:
			await action_touch("potion")
			potion_cd=60
		cooldown-=1;spell_cd-=1;potion_cd-=1
		await frames(1)
		steps+=1
	joystick_touch(false);await frames(6)
	var reached:bool=(death_count[0]>=1 if stop_at_one else death_count[0]==original.size() and patrols().is_empty())
	var ok:bool=reached and not p.dead and saw_ai and (moved_enemy or stop_at_one) and p.hits_landed>start_hits and p.swings>start_swings and pad.joy_id==-1 and p.joy==Vector2.ZERO
	check(label+"_real_combat",ok,[steps,death_count[0],patrols().size(),p.hits_landed-start_hits,p.swings-start_swings,p.damage_taken-start_damage,Game.hp,action_counts.duplicate(true),saw_ai,moved_enemy])
	if not ok:
		for n in patrols():printerr(label+"_survivor "+str([n.type,n.global_position,n.hp,n.max_hp,p.global_position,n.alert]))
	return ok

func activation(route:String,label:String,already_at_post:=false)->Array:
	if not already_at_post and not await path_walk(outpost_path(route),label+"_approach"):return []
	var id:String="highland_"+route
	var ok:=await native_read_id(id,label+"_activate")
	await frames(6)
	var foes:=patrols()
	check(label+"_native_patrol_spawn",ok and highland_route()==route and highland_phase()=="active" and foes.size()==3 and not Game.quest_point_available(HIGHLAND,"highland_"+("east" if route=="west" else "west")),[highland_route(),highland_phase(),foes.size()])
	var types:Array=[]
	for n in foes:types.append(n.type)
	types.sort()
	check(label+"_authored_enemy_mix",types==(["serpentarcher","serpentarcher","serpentguard"] if route=="west" else ["serpentarcher","serpentguard","serpentguard"]),types)
	check(label+"_not_one_hit_fallback_scaled",foes.all(func(n):return n.max_hp>100.0),foes.map(func(n):return [n.type,n.max_hp,n.gold,n.xp]))
	return foes

func death_observer(foes:Array)->Array:
	var count:Array=[0]
	for n in foes:
		n.normal_defeat_completed.connect(func():count[0]+=1,CONNECT_ONE_SHOT)
	return count

func approach_reinforcements(route:String,label:String)->Array:
	var x:float=520 if route=="west" else 1480
	# Actual walk north around the ridge. No spawn while outside the 165px
	# trigger. The beacon remains locked during the second live beat.
	if not await path_walk([Vector2(x,740),Vector2(x,350),Vector2(1000,350)],label+"_signal_approach"):return []
	check(label+"_north_approach_no_early_reinforcement",highland_phase()=="approach_beacon" and patrols().is_empty() and not Game.quest_point_available(HIGHLAND,BEACON))
	if not await path_walk([Vector2(1000,280)],label+"_native_trigger"):return []
	var second:=patrols()
	check(label+"_actual_reinforcement_activation",highland_phase()=="reinforcement" and second.size()==2 and not Game.quest_point_available(HIGHLAND,BEACON) and Game.quest_point_interact(HIGHLAND,BEACON).is_empty(),[highland_phase(),second.size(),main.player.global_position])
	var second_types:Array=second.map(func(n):return n.type)
	check(label+"_opposite_reinforcement_mix",second_types==(["serpentguard","serpentguard"] if route=="west" else ["serpentarcher","serpentarcher"]),second_types)
	return second

func follow_native_compass(label:String,exit_room:bool=false,target_id:String="")->bool:
	await frames(24)
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	var pad:Control=main.hud.pad
	joystick_touch(true)
	if pad.joy_id!=JOY_FINGER:
		joystick_touch(false);check(label+"_compass_touch_acquired",false);return false
	var steps:=0
	var slides:=0
	for i in 2000:
		if main.player.dead or main.world.key!=HIGHLAND or main.switching:break
		if not exit_room and is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")==target_id:break
		if main.player.get_slide_collision_count()>0:slides+=1
		joystick_drag(Vector2.from_angle(compass.rotation))
		await frames(1)
		steps+=1
	joystick_touch(false);await frames(48 if exit_room else 5)
	var reached:bool=main.world.key==PARENT_MAP if exit_room else is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")==target_id
	var ok:bool=reached and slides==0 and pad.joy_id==-1 and main.player.joy==Vector2.ZERO and (not exit_room or main.player.global_position.distance_to(Vector2(620,80))<3)
	check(label+"_native_compass_route",ok,[steps,slides,main.world.key,main.player.global_position,Game.quest_target()])
	return ok

func bounded_compass_cache_probe()->void:
	# Geometry-only stress after native route evidence: many opposite-side
	# moving targets must never retain unbounded BFS maps.
	for y in [520,600,680,760]:
		for x in [1280,1400,1520,1640,1760]:
			HighlandCompass.guidance_position(HIGHLAND,Vector2(520,700),{"pos":Vector2(x,y),"kind":"boss"})
	var cache:Dictionary=HighlandCompass._highland_routes
	var order:Array=HighlandCompass._highland_route_order
	check("moving_target_nav_cache_bounded",cache.size()==order.size() and cache.size()==8,[cache.size(),order.size()])

func return_parent(label:String,route:String,from_beacon:=false)->bool:
	if from_beacon:
		if not await path_walk([Vector2(1000,350),Vector2(520 if route=="west" else 1480,350),Vector2(520 if route=="west" else 1480,740)],label+"_beacon_to_post"):return false
	if not await path_walk(outpost_to_fork(route)+[Vector2(1000,1440)],label+"_towards_south"):return false
	var ok:=await cross_exit(Vector2.DOWN,PARENT_MAP)
	check(label+"_physical_return",ok and main.player.global_position.distance_to(Vector2(620,80))<3,[main.world.key,main.player.global_position])
	return ok

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1);Game.set_setting("compass",1)
	for cls in ["warrior","mage","rogue","paladin"]:
		await scenario_highland(cls)
	if main.world.key==HIGHLAND:bounded_compass_cache_probe()
	printerr("HIGHLAND_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func scenario_highland(cls:String)->void:
	var story:=setup_checkpoint(cls)
	var route:String="west" if cls in ["warrior","rogue"] else "east"
	if not await parent_enter(cls):return
	var c:=controller()
	check(cls+"_fresh_no_patrol_no_reward",is_instance_valid(c) and highland_phase()=="ready" and highland_route()=="" and not highland_done() and patrols().is_empty())
	if not is_instance_valid(c):return
	if cls=="warrior":
		var ground:Sprite2D=main.world.get_node("Ground")
		check("actual_authored_ground_scene",ground.owner==main.world and ground.texture!=null and ground.texture.resource_path.contains("alborz_highland"),ground.texture.resource_path)
	check(cls+"_distant_beacon_denied",Game.quest_point_interact(HIGHLAND,BEACON).is_empty() and not highland_done())
	if not await path_walk([Vector2(1000,1120)],cls+"_fork"):return
	check(cls+"_native_fork_hints_not_commit",await native_read_id(FORK,cls+"_fork") and highland_route()=="" and patrols().is_empty() and not highland_done())
	check(cls+"_both_outposts_available",Game.quest_point_available(HIGHLAND,"highland_west") and Game.quest_point_available(HIGHLAND,"highland_east"))
	var ledger:=ledger_snapshot()
	if cls=="rogue":
		# Visit the real distant beacon before choosing any route. It may be
		# reached physically but cannot be interacted with before defeating a patrol.
		if not await path_walk(outpost_path(route)+beacon_path(route),"early_beacon"):return
		check("early_physical_beacon_locked",not Game.quest_point_available(HIGHLAND,BEACON) and (not is_instance_valid(main.player.near_npc) or main.player.near_npc.get_meta("point_id","")!=BEACON) and Game.quest_point_interact(HIGHLAND,BEACON).is_empty() and not highland_done() and ledger_snapshot()==ledger,main.player.global_position)
		if not await path_walk([Vector2(1000,350),Vector2(520,350),Vector2(520,740)]+outpost_to_fork(route),"early_beacon_return"):return
	var at_post:=false
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		if not await path_walk(outpost_path(route),"failed_start_approach"):return
		check("block_outpost_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_outpost_rollback",await native_read_id("highland_west","failed_outpost") and highland_route()=="" and highland_phase()=="ready" and patrols().is_empty() and ledger_snapshot()==ledger)
		check("unblock_outpost_save",DirAccess.remove_absolute(tmp)==OK)
		at_post=true
	var foes:=await activation(route,cls,at_post)
	if foes.size()!=3:return
	var deaths:=death_observer(foes)
	var old_controller:=controller()
	check(cls+"_beacon_locked_during_live_combat",not Game.quest_point_available(HIGHLAND,BEACON) and Game.quest_point_interact(HIGHLAND,BEACON).is_empty() and not highland_done())
	if cls=="warrior":
		# Partial actual death; leave/reload may reset patrol, but must not
		# mint any global XP, gold, loot or kill progress.
		if not await fight_real("partial_west",foes,deaths,true):return
		check("partial_actual_death_no_economy_credit",deaths[0]>=1 and not patrols().is_empty() and ledger_snapshot()==ledger,[deaths[0],ledger_snapshot(),ledger])
		if not await path_walk([Vector2(520,740)],"partial_retreat_to_post"):return
		if not await return_parent("partial_west",route):return
		check("partial_old_controller_freed",not is_instance_valid(old_controller))
		check("partial_saved_route_no_reward",Game.load_game() and highland_route()==route and not highland_done() and ledger_snapshot()==ledger)
		if not await parent_enter("partial_reenter"):return
		check("partial_reentry_patrol_waits_for_talk",highland_phase()=="ready" and patrols().is_empty() and Game.quest_point_available(HIGHLAND,"highland_west") and not Game.quest_point_available(HIGHLAND,"highland_east"))
		if not await follow_native_compass("chosen_west_retry",false,"highland_west"):return
		foes=await activation(route,"retry_west",true)
		if foes.size()!=3:return
		deaths=death_observer(foes)
	if not await fight_real(cls+"_first_beat",foes,deaths):return
	check(cls+"_first_three_deaths_unlock_signal_yard_not_beacon",highland_phase()=="approach_beacon" and deaths[0]==3 and patrols().is_empty() and not Game.quest_point_available(HIGHLAND,BEACON))
	check(cls+"_first_no_patrol_farm_or_campaign_credit",ledger_snapshot()==ledger and story_snapshot()==story,[ledger_snapshot(),ledger,story_snapshot()])
	var second:=await approach_reinforcements(route,cls)
	if second.size()!=2:return
	if cls=="mage":
		# Abandon the live reinforcement fight after genuinely clearing the
		# first group. Reload must retain the chosen route but reset BOTH
		# groups, not permit the beacon or retain any free reward.
		var late_old:=controller()
		if not await return_parent("reinforcement_retreat",route,true):return
		check("reinforcement_retreat_old_controller_freed",not is_instance_valid(late_old))
		check("reinforcement_retreat_saved_route_only",Game.load_game() and highland_route()==route and not highland_done() and ledger_snapshot()==ledger and story_snapshot()==story)
		if not await parent_enter("reinforcement_reenter"):return
		check("reinforcement_reentry_both_beats_reset",highland_phase()=="ready" and patrols().is_empty() and Game.quest_point_available(HIGHLAND,"highland_east") and not Game.quest_point_available(HIGHLAND,BEACON))
		foes=await activation(route,"reinforcement_retry")
		if foes.size()!=3:return
		deaths=death_observer(foes)
		if not await fight_real("reinforcement_retry_first_beat",foes,deaths):return
		check("reinforcement_retry_actual_first_deaths",deaths[0]==3 and highland_phase()=="approach_beacon" and ledger_snapshot()==ledger and not Game.quest_point_available(HIGHLAND,BEACON))
		second=await approach_reinforcements(route,"reinforcement_retry")
		if second.size()!=2:return
	var second_deaths:=death_observer(second)
	if not await fight_real(cls+"_reinforcement_beat",second,second_deaths):return
	check(cls+"_both_beats_clear_actual_five_deaths",highland_phase()=="cleared" and deaths[0]==3 and second_deaths[0]==2 and patrols().is_empty() and Game.quest_point_available(HIGHLAND,BEACON))
	check(cls+"_no_patrol_farm_or_campaign_credit",ledger_snapshot()==ledger and story_snapshot()==story,[ledger_snapshot(),ledger,story_snapshot()])
	if not await path_walk([Vector2(1000,150)],cls+"_beacon"):return
	var pre_gold:=money()
	var pre_pots:=potions()
	if cls=="warrior":
		check("block_beacon_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_beacon_rollback",await native_read_id(BEACON,"failed_beacon") and not highland_done() and highland_phase()=="cleared" and money()==pre_gold and potions()==pre_pots)
		check("unblock_beacon_save",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_actual_beacon_claim",await native_read_id(BEACON,cls+"_beacon") and highland_done() and highland_phase()=="done" and money()==pre_gold+15 and potions()==pre_pots+1)
	await frames(8)
	check(cls+"_no_duplicate_beacon",not Game.quest_point_available(HIGHLAND,BEACON) and Game.quest_point_interact(HIGHLAND,BEACON).is_empty() and money()==pre_gold+15 and potions()==pre_pots+1)
	check(cls+"_completed_story_untouched",story_snapshot()==story and Game.fight.is_empty())
	if cls=="warrior":
		if not await follow_native_compass("completed_beacon_to_return",true):return
	else:
		if not await return_parent(cls,route,true):return
	check(cls+"_original_main_alborz_unchanged",Game.Ch4.step()=="rescue" and patrols().size()==3 and not Game.Ch4.exit_block("alborz_eyrie").is_empty() and Game.quest_target().get("map")==PARENT_MAP and story_snapshot()==story,[Game.quest_target(),patrols().size(),Game.Ch4.st()])
	check(cls+"_durable_completed_load",Game.load_game() and highland_route()==route and highland_done() and money()==pre_gold+15 and potions()==pre_pots+1)
	if not await parent_enter(cls+"_completed_reentry"):return
	check(cls+"_done_reentry_no_patrol_no_offer",highland_phase()=="done" and patrols().is_empty() and not Game.quest_point_available(HIGHLAND,"highland_west") and not Game.quest_point_available(HIGHLAND,"highland_east") and not Game.quest_point_available(HIGHLAND,BEACON))
	check(cls+"_completed_reentry_no_repeat_credit",money()==pre_gold+15 and potions()==pre_pots+1 and story_snapshot()==story,[money(),pre_gold+15,potions(),pre_pots+1,story_snapshot(),story])
