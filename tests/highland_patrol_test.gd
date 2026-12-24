extends "res://tests/caravan_relay_test.gd"
## Real native map & outpost Talk; ordinary Player combat actions against
## live patrol AI, no forced foe death/HP edits. Chapter IV modest gear.
const HIGH := "alborz_highland"
const FORK := Vector2(1000,1120)
const WEST_OUT := Vector2(520,740)
const EAST_OUT := Vector2(1480,740)
const BEACON := Vector2(1000,150)

func ctl() -> Node:
	return main.world.highland

func travel(ps: Array, tag: String) -> bool:
	for p in ps:
		if not await touch_move(p):
			check("native_route_stall_"+tag,false,[p,main.player.global_position])
			return false
	return true

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	for spec in [["warrior","west"],["mage","east"],["rogue","west"],["paladin","east"]]:
		await case(spec[0],spec[1])
	print("HIGHLAND_RESULT "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func case(cls: String,route: String) -> void:
	var tag := cls+"_"+route
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	seed(61841)
	Game.state["level"]=19
	Game.state["weapon"]=4
	Game.state["armor"]=5
	Game.state["gold"]=70
	Game.state["potions"]=5
	for q in [1,2,3]:
		Game.state["q%d"%q]="done"
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.st()["scout_rescued"]=true
	Game.Ch4.set_step("done")
	Game.hp=Game.max_hp()
	Game.state["map"]=HIGH
	Game.state["x"]=1000.0
	Game.state["y"]=1440.0
	var xp0:=int(Game.state["xp"])
	var gold0:=int(Game.state["gold"])
	var c4:=Game.state["c4"].duplicate(true) as Dictionary
	check("old_save_no_highland_state_"+tag,Game.try_save_game() and Game.load_game() and not Game.state.has("highland_route"))
	main._on_start("",true)
	await frames(12)
	check("actual_packed_map_no_roamers_"+tag,main.world.key==HIGH and main.world.size==Vector2(2000,1500) and ctl().phase=="ready" and ctl().patrol.is_empty())
	check("distant_outpost_denied_"+tag,Game.quest_point_interact(HIGH,"highland_"+route).is_empty() and not Game.state.has("highland_route"))
	if not await travel([FORK],tag):return
	check("native_fork_dialogue_"+tag,await read("highland_fork") and Game.highland_route()=="")
	var path := [Vector2(750,1010),Vector2(520,900),WEST_OUT] if route=="west" else [Vector2(1250,1010),Vector2(1480,900),EAST_OUT]
	if not await travel(path,tag):return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_activation_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_activation_no_foes",await read("highland_west") and Game.highland_route()=="" and ctl().phase=="ready" and ctl().patrol.is_empty())
		check("restore_activation_save",DirAccess.remove_absolute(tmp)==OK)
	check("native_outpost_talk_"+tag,await read("highland_"+route) and Game.highland_route()==route and ctl().phase=="active" and ctl().remaining()==3)
	# A developer-side missing foe is not a defeat; ready retry must remain.
	if cls=="warrior":
		ctl().patrol[0].dismiss_arena_summon()
		await frames(2)
		check("unconfirmed_dismissal_not_clear",ctl().phase=="ready" and Game.highland_route()==route and not Game.highland_done() and not Game.quest_point_available(HIGH,"highland_beacon") and int(Game.state["gold"])==70)
		check("native_retry_after_dismissal",await read("highland_"+route) and ctl().phase=="active" and ctl().remaining()==3)
	var types: Array=[]
	var hps: Array=[]
	for foe in ctl().patrol:
		types.append(foe.type)
		hps.append(foe.max_hp)
		check("patrol_is_live_native_"+tag+"_"+str(types.size()),foe.highland_patrol and not foe.dead and foe.world==main.world)
	check("distinct_composition_"+tag,types.count("serpentarcher")== (2 if route=="west" else 1) and types.count("serpentguard")== (1 if route=="west" else 2),[types,hps])
	check("other_outpost_and_early_beacon_denied_"+tag,Game.quest_point_interact(HIGH,"highland_east" if route=="west" else "highland_west").is_empty() and Game.quest_point_interact(HIGH,"highland_beacon").is_empty())
	var p: Node=main.player
	if not await fight("active","approach_beacon",tag+"_outpost"):return
	check("no_repeatable_kill_payout_"+tag,int(Game.state["gold"])==gold0 and int(Game.state["xp"])==xp0 and Game.state["c4"]==c4)
	check("north_beacon_approach_not_claimable_"+tag,Game.quest_target().get("pos")==BEACON and not Game.quest_point_available(HIGH,"highland_beacon"))
	var bx:=520.0 if route=="west" else 1480.0
	if not await travel([Vector2(bx,350),Vector2(1000,350),Vector2(1000,280)],tag):return
	check("native_approach_spawns_reinforcements_"+tag,ctl().phase=="reinforcement" and ctl().remaining()==2 and ctl().patrol.size()==5 and not Game.quest_point_available(HIGH,"highland_beacon"))
	if ctl().phase!="reinforcement":return
	var expected_type: String="serpentguard" if route=="west" else "serpentarcher"
	check("opposite_reinforcement_archetype_"+tag,ctl().patrol.slice(3).all(func(foe):return is_instance_valid(foe) and foe.type==expected_type and foe.highland_patrol))
	if not await fight("reinforcement","cleared",tag+"_final"):return
	check("no_final_patrol_kill_payout_"+tag,int(Game.state["gold"])==gold0 and int(Game.state["xp"])==xp0 and Game.state["c4"]==c4)
	check("north_beacon_target_"+tag,Game.quest_target().get("pos")==BEACON and Game.quest_point_available(HIGH,"highland_beacon"))
	if not await travel([BEACON],tag):return
	var potions_before:=int(Game.state["potions"])
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_beacon_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_beacon_rollback",await read("highland_beacon") and ctl().phase=="cleared" and not Game.highland_done() and int(Game.state["gold"])==70 and int(Game.state["potions"])==potions_before)
		check("restore_beacon_save",DirAccess.remove_absolute(tmp)==OK)
	check("native_beacon_once_"+tag,await read("highland_beacon") and Game.highland_done() and ctl().phase=="done" and int(Game.state["gold"])==85 and int(Game.state["potions"])==potions_before+1 and Game.quest_point_interact(HIGH,"highland_beacon").is_empty())
	main._quit_to_title()
	await frames(8)
	main._on_start("",true)
	await frames(12)
	check("durable_done_no_patrol_respawn_"+tag,main.world.key==HIGH and Game.highland_done() and Game.highland_route()==route and ctl().phase=="done" and ctl().patrol.is_empty() and int(Game.state["gold"])==85 and int(Game.state["potions"])==potions_before+1)

func fight(phase: String, expected: String, tag: String) -> bool:
	var p: Node=main.player
	var start_hp:=Game.hp
	var low:=Game.hp
	var swings:int=p.swings
	var hits:int=p.hits_landed
	var sigs:int=p.sig_uses
	var t:=0.0
	# AI-driven patrol. Use ordinary attack, signature, movement, dodge and
	# potion methods. Combat progresses only through real damage/defeat.
	for i in 60*60:
		if p.dead or ctl().phase!=phase:break
		t+=1.0/60.0
		low=minf(low,Game.hp)
		var foe: Node=ctl().next_foe(p.global_position)
		if not is_instance_valid(foe):break
		var to: Vector2=foe.global_position-p.global_position
		var gap: float=p.pc().distance_to(foe.center())
		p.joy=to.normalized() if gap>35.0 else Vector2.ZERO
		# Native obstacle avoidance in the west approach: get through the
		# central opening before flanking the archers' stone wall.
		if phase=="active" and Game.highland_route()=="west" and p.global_position.y>620.0 and foe.global_position.y<620.0:
			p.joy=p.global_position.direction_to(Vector2(520,605))
		if i%6==0:
			if p.shove_cd<=0.0 and gap<170.0:
				if Game.cls=="rogue" and gap>48.0:p.toggle_sneak()
				p.signature()
			if p.atk_cd<=0.0 and gap<62.0:p.attack()
			if p.can_dodge() and foe.contact_windup>0.0 and foe.contact_windup<0.08:
				p.joy=to.orthogonal().normalized()
				p.dodge()
			if Game.hp<Game.max_hp()*0.32:p.drink()
		await frames(1)
	p.joy=Vector2.ZERO
	check("real_combat_clear_"+tag,ctl().phase==expected and ctl().remaining()==0 and not p.dead and p.hits_landed>hits,[t,low,start_hp,Game.hp,p.swings-swings,p.hits_landed-hits,p.sig_uses-sigs,Game.state["potions"],ctl().remaining(),p.global_position])
	return ctl().phase==expected
