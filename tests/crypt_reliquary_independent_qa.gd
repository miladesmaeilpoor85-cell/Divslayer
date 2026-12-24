extends "res://tests/caravan_cargo_independent_qa.gd"
## Real native simulated touch/joystick, heavy hold/contact and actual hostile
## guardian combat. Prior Q1 and old saves are staged; unrelated dungeon mobs
## isolated only for the class-tactic measurements. Guardian stays live native.
## Use a disposable XDG profile. No direct mutation of guardian or puzzle.
const CRYPT:="dungeon"
const LATCH:="reliquary_latch"
const CHEST:="reliquary_chest"
const SOUTH:=Rect2(40,80,40,40)
const EAST:=Rect2(80,40,40,40)
var relic:Node
var route_steps:=0

func normalize(v:Variant)->Variant:
	if v is Dictionary:
		var d:Dictionary={}
		for k in v:d[k]=normalize(v[k])
		return d
	if v is Array:return v.map(func(a):return normalize(a))
	if v is float and is_equal_approx(v,round(v)):return int(round(v))
	return v

func ledger()->Dictionary:
	return normalize({"q":[Game.q(1),Game.q(2),Game.q(3)],"q1_step":Game.quest_step("q1"),"quest_progress":Game.state.get("quest_progress",{}),"defeated":Game.state.get("defeated",{}),"shrines":Game.state.get("shrines",{}),"sigils":Game.state.get("sigils",{}),"brann":Game.brann(),"xp":int(Game.state.get("xp",0)),"level":Game.lvl(),"gold":money(),"potions":potions(),"bag":Game.Gear.bag(),"contracts":Game.state.get("contracts",{}),"kills":Game.state.get("v18",{}).get("kills",{}),"picked":Game.state.get("picked",[]),"lifetime_kills":Game.Ach.stat("kills"),"lifetime_parries":Game.Ach.stat("parries"),"ult":Game.ult()})

func state_r()->Dictionary:
	return Game.call("reliquary_state")

func guardian()->Node:
	return relic.get("guardian") if is_instance_valid(relic) else null

func precise(pos:Vector2,key:=CRYPT,limit:=1200)->bool:
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:joystick_touch(false);return false
	var ok:=false
	for i in limit:
		if main.world.key!=key or main.switching or get_tree().paused or main.player.dead:break
		var d:Vector2=pos-main.player.global_position
		if d.length()<0.85:ok=true;break
		var e:=InputEventScreenDrag.new();e.index=JOY_FINGER
		e.position=pad.get_global_transform_with_canvas()*(pad.joy_origin+d.normalized()*52.0*clampf(d.length()/7.0,0.15,1.0))
		get_viewport().push_input(e,true);await frames(1)
	joystick_touch(false);await frames(3)
	return ok and pad.joy_id==-1 and main.player.joy==Vector2.ZERO

func path(points:Array,label:String)->bool:
	for pos:Vector2 in points:
		if not await precise(pos):
			check(label+"_walk",false,[pos,main.player.global_position,Game.hp]);return false
		route_steps+=1
	return true

func action_tap(id:String,hold_frames:=2)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new();down.index=8;down.position=pos;down.pressed=true
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(8,"")==id
	await frames(hold_frames)
	var up:=InputEventScreenTouch.new();up.index=8;up.position=pos;up.pressed=false
	get_viewport().push_input(up,true);await frames(2)
	return ok

func setup_profile(cls:String,active:=false)->void:
	seed(123)
	Game.new_game(cls);Game.Tut.skip()
	# Ordinary early-crypt equipment, no HP/ATK test hooks or invulnerability.
	Game.state["level"]=3;Game.state["weapon"]=2;Game.state["armor"]=1;Game.state["potions"]=5;Game.state["gold"]=300
	Game.state["xp_next"]=10000
	if active:
		Game.set_q(1,"active");Game.begin_quest_progress("q1","crypt_entry")
	else:
		Game.set_q(1,"done");Game.state["defeated"]={"boss":true}
	main.player.revive()
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en");Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)

func isolate_old_mobs()->void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world and not n.boss and not bool(n.get("reliquary_guardian")):n.queue_free()
	await frames(6)

func enter_crypt(label:String)->bool:
	main.goto_map("forest",Vector2(560,127))
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world and not n.boss:n.queue_free()
	await frames(45)
	var gate:=await cross_exit(Vector2.UP,CRYPT)
	relic=main.world.get("reliquary") if gate else null
	check(label+"_native_crypt_gate",gate and main.world.scene_file_path=="res://scenes/maps/dungeon.tscn" and main.player.global_position.distance_to(Vector2(413,764))<3,[main.world.key,main.player.global_position])
	if gate:await isolate_old_mobs()
	return gate

func old_chest_present()->bool:
	for n in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(n) and main.world.is_ancestor_of(n) and n.get_meta("key","")=="dungeon:0" and n.get_meta("kind","")=="chest" and n.position.distance_to(Vector2(162,624))<1:return true
	return false

func northwest(label:String)->bool:
	# x200 avoids original walk-over chest (162,624).
	return await path([Vector2(413,700),Vector2(260,700),Vector2(200,690),Vector2(200,450),Vector2(160,400),Vector2(60,170)],label)

func leave_crypt(label:String)->bool:
	if not await path([Vector2(60,170),Vector2(160,400),Vector2(200,450),Vector2(200,690),Vector2(260,700),Vector2(413,700),Vector2(460,764)],label):return false
	var ok:=await cross_exit(Vector2.DOWN,"forest")
	check(label+"_actual_forest_return",ok,[main.world.key,main.player.global_position])
	return ok

func panels_art_matches(expected_open:bool)->bool:
	if not is_instance_valid(relic):return false
	var ok:=true
	for pair in [["EastPanel",Vector2(40,52)],["SouthPanel",Vector2(40,40)]]:
		var panel:StaticBody2D=relic.get_node(pair[0])
		var shape:CollisionShape2D=panel.get_node("CollisionShape2D")
		var art:Sprite2D=panel.get_node("PanelArt")
		var painted:Vector2=art.region_rect.size*art.scale
		ok=ok and panel.owner==relic and shape.owner==relic and art.owner==relic and shape.shape.size==pair[1] and painted.is_equal_approx(pair[1]) and shape.disabled==expected_open and art.visible!=expected_open and art.texture!=null
	return ok and relic.get_node("EastSill").visible==expected_open and relic.get_node("SouthSill").visible==expected_open

func panels_closed()->bool:
	return not state_r().get("open",false) and main.world.wall_hit(SOUTH.grow(-3)) and main.world.wall_hit(EAST.grow(-3))

func panels_open()->bool:
	return state_r().get("open",false) and not main.world.wall_hit(SOUTH.grow(-3)) and not main.world.wall_hit(EAST.grow(-3))

func marker_at(id:String,at:Vector2,label:String)->bool:
	if not await precise(at):check(label+"_approach",false,main.player.global_position);return false
	var n:Node=main.player.near_npc
	var ok:bool=is_instance_valid(n) and n.get_meta("point_id","")==id and n.scene_file_path.ends_with(id+".tscn")
	check(label+"_actual_marker",ok,[main.player.global_position,n.scene_file_path if is_instance_valid(n) else "missing"])
	return ok

func wait_attack()->void:
	for i in 200:
		if main.player.atk_cd<=0.0 and main.player._pending_attack.is_empty():break
		await frames(1)

func south_strike(heavy:bool,label:String)->bool:
	if not await path([Vector2(60,165),Vector2(60,155)],label):return false
	await wait_attack()
	var old:int=main.player.swings
	var tap:=await action_tap("attack",36 if heavy else 2)
	await frames(40)
	var ok:bool=tap and main.player.swings>old and main.player.facing=="up"
	check(label+"_native_impact",ok,[main.player.swings-old,main.player.global_position,main.player.facing])
	return ok

func fight_native(label:String,lasso:=false,ranged:=false)->bool:
	var e:=guardian()
	if not is_instance_valid(e):check(label+"_guardian_missing",false);return false
	var p:Node=main.player
	var hp_before:float=e.hp
	var hero_hp:=Game.hp
	var start_swings:int=p.swings
	var start_hits:int=p.hits_landed
	var real_deaths:Array=[0]
	e.normal_defeat_completed.connect(func():real_deaths[0]+=1,CONNECT_ONE_SHOT)
	var move_steps:=0
	var saw_alert:=false
	var saw_spell:=false
	var saw_ranged_damage:=false
	var actual_damage:=false
	var lasso_used:=false
	var lasso_stunned:=false
	var max_move:=0.0
	var home:Vector2=e.global_position
	var cast_cd:=0
	var avoided:=0
	var detour:=Vector2.ZERO
	joystick_touch(true)
	for i in 2000:
		if is_instance_valid(e):actual_damage=actual_damage or e.hp<hp_before
		if p.dead or not is_instance_valid(e) or e.dead:break
		var d:Vector2=e.center()-p.pc()
		var gap:=d.length()
		saw_alert=saw_alert or bool(e.alert)
		max_move=maxf(max_move,e.global_position.distance_to(home))
		lasso_stunned=lasso_stunned or (lasso_used and e.has_status("stun"))
		var move:=d.normalized() if gap>(115.0 if ranged else 43.0) else (-d.normalized() if ranged and gap<75.0 else Vector2.ZERO)
		if p.get_slide_collision_count()>0 and gap>65 and avoided<=0:
			var n:Vector2=p.get_slide_collision(0).get_normal().orthogonal()
			detour=n if n.dot(d)>0 else -n;avoided=35
		if avoided>0:move=detour;avoided-=1
		joystick_drag(move)
		if lasso and not lasso_used and gap<200 and p.shove_cd<=0.0 and p.attacking<=0:
			joystick_touch(false);await frames(2)
			var sig0:int=p.sig_uses
			await action_tap("shove",1);await frames(6)
			lasso_used=p.sig_uses>sig0
			lasso_stunned=lasso_stunned or e.has_status("stun")
			joystick_touch(true)
		if ranged and gap<260 and cast_cd<=0 and Game.mp>4.0:
			var eh:float=e.hp
			var sr:bool=await action_tap("skill1",2)
			for _f in 20:
				if not main.world.spells.shots.is_empty():saw_spell=true
				if not is_instance_valid(e) or e.dead or e.hp<eh:
					saw_ranged_damage=saw_ranged_damage or (sr and gap>60.0);break
				await frames(1)
			cast_cd=50
		elif not ranged and gap<75 and p.atk_cd<=0 and p._pending_attack.is_empty():await action_tap("attack",2)
		if Game.hp<Game.max_hp()*0.32 and potions()>0 and i%80==0:await action_tap("potion")
		cast_cd-=1;move_steps+=1;await frames(1)
	joystick_touch(false);await frames(6)
	var ok:bool=not p.dead and real_deaths[0]==1 and saw_alert and actual_damage and p.hits_landed==start_hits and (saw_ranged_damage and saw_spell if ranged else p.swings>start_swings) and (lasso_stunned and lasso_used if lasso else true)
	check(label+"_genuine_combat",ok,[move_steps,real_deaths[0],saw_alert,lasso_used,lasso_stunned,saw_spell,saw_ranged_damage,p.swings-start_swings,p.hits_landed-start_hits,hero_hp,Game.hp,hp_before,max_move,actual_damage])
	return ok

func warrior_route()->bool:
	if not await path([Vector2(150,155)],"warrior_guard_approach"):return false
	if not await fight_native("warrior",true,false):return false
	check("warrior_guardian_durable_death",state_r().get("guardian_defeated",false))
	if not await path([Vector2(150,170),Vector2(60,170)],"warrior_south"):return false
	if not await south_strike(false,"warrior_light_rejected"):return false
	check("warrior_light_cannot_open",panels_closed())
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	check("warrior_panel_save_block",DirAccess.make_dir_absolute(tmp)==OK)
	if not await south_strike(true,"warrior_heavy_failed_save"):return false
	check("warrior_failed_panel_rollback",panels_closed())
	check("warrior_panel_save_unblock",DirAccess.remove_absolute(tmp)==OK)
	if not await south_strike(true,"warrior_actual_heavy_open"):return false
	check("warrior_heavy_both_panels_open",panels_open())
	check("warrior_open_checkpoint_load",Game.load_game() and state_r().get("open",false) and not state_r().get("claimed",false))
	main.goto_map(CRYPT,Vector2(float(Game.state["x"]),float(Game.state["y"])));await frames(45);relic=main.world.get("reliquary");await isolate_old_mobs()
	check("warrior_open_both_persist_guard_absent",panels_open() and state_r().get("guardian_defeated",false) and not is_instance_valid(guardian()))
	return panels_open()

func mage_route()->bool:
	if not await path([Vector2(150,155)],"mage_guard_approach"):return false
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	var before:=ledger()
	check("mage_guardian_save_block",DirAccess.make_dir_absolute(tmp)==OK)
	if not await fight_native("mage_failed_save_kill",false,true):
		DirAccess.remove_absolute(tmp);return false
	check("mage_failed_guardian_no_farm",state_r().get("guardian_defeated",false) and ledger()==before)
	check("mage_guardian_save_unblock",DirAccess.remove_absolute(tmp)==OK)
	# Immediate actual reload before another ordinary checkpoint persists
	# the pending in-session defeat. A blocked disk write cannot be farmed.
	check("mage_guardian_retry_disk_load",Game.load_game() and not state_r().get("guardian_defeated",false))
	if not await enter_crypt("mage_guardian_retry") or not await northwest("mage_guardian_retry"):return false
	if not await path([Vector2(150,155)],"mage_guardian_reentry_approach"):return false
	check("mage_guardian_actual_respawn",is_instance_valid(guardian()) and not guardian().dead)
	if not await fight_native("mage_retry",false,true):return false
	check("mage_guardian_saved_no_farm",state_r().get("guardian_defeated",false) and ledger()==before)
	return await latch_route("mage")

func rogue_route()->bool:
	var e:=guardian()
	check("rogue_guardian_alive_unalerted",is_instance_valid(e) and not e.dead and not e.alert and main.player.sneaking)
	if not await path([Vector2(140,170),Vector2(150,76)],"rogue_quiet_east"):return false
	check("rogue_reaches_latch_alive_unalerted",is_instance_valid(e) and not e.dead and not e.alert and main.player.sneaking,[main.player.global_position,e.global_position if is_instance_valid(e) else "missing"])
	if not await marker_at(LATCH,Vector2(150,76),"rogue_quiet_latch"):return false
	check("rogue_native_manual_latch",await action_tap("talk") and panels_open() and is_instance_valid(e) and not e.dead and not e.alert)
	return panels_open()

func paladin_route()->bool:
	var e:=guardian()
	if not is_instance_valid(e):return false
	if not await path([Vector2(150,155)],"paladin_guard_approach"):return false
	var p:Node=main.player
	var parries0:int=p.parries
	var hp0:=Game.hp
	var saw_windup:=false
	joystick_touch(true)
	for i in 420:
		if p.dead or not is_instance_valid(e) or e.dead:break
		var to:Vector2=e.center()-p.pc()
		joystick_drag(to.normalized() if to.length()>32 else Vector2.ZERO)
		if e.contact_windup>0.0:
			saw_windup=true
			if e.contact_windup<0.15:break
		await frames(1)
	joystick_touch(false)
	var stamina0:float=p.stamina
	var blocked:=await action_tap("block",30)
	check("paladin_real_native_guard",saw_windup and blocked and (p.parries>parries0 or (Game.hp<hp0 and p.stamina<stamina0)) and not p.dead,[saw_windup,p.parries-parries0,Game.hp,hp0,p.stamina,stamina0,e.global_position if is_instance_valid(e) else "missing"])
	return await latch_route("paladin")

func latch_route(label:String)->bool:
	if not await path([Vector2(150,170),Vector2(150,76)],label+"_latch_path"):return false
	if not await marker_at(LATCH,Vector2(150,76),label+"_latch"):return false
	check(label+"_manual_latch_native_talk",await action_tap("talk") and panels_open())
	return panels_open()

func claim(label:String,from_south:bool)->bool:
	if from_south:
		if not await path([Vector2(60,135),Vector2(60,106)],label+"_south_entry"):return false
	else:
		if not await path([Vector2(150,76),Vector2(90,76)],label+"_east_entry"):return false
	var before_partial:=money()
	Game.quest_point_interact(CRYPT,CHEST)
	check(label+"_partial_body_inside_cannot_claim",main.player.global_position.distance_to(Vector2(60,76))<34 and not Rect2(0,0,80,80).encloses(main.player.body_rect()) and not state_r().get("claimed",false) and money()==before_partial,[main.player.global_position,money()])
	if not await path([Vector2(60,76)],label+"_full_room_entry"):return false
	if not await marker_at(CHEST,Vector2(60,76),label+"_chest"):return false
	var coins:=money()
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if label=="warrior":
		check("reward_save_block",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_claim_rollback",await action_tap("talk") and not state_r().get("claimed",false) and money()==coins and panels_open())
		check("reward_save_unblock",DirAccess.remove_absolute(tmp)==OK)
	check(label+"_one_time_claim",await action_tap("talk") and state_r().get("claimed",false) and money()==coins+20,[coins,money(),state_r()])
	Game.quest_point_interact(CRYPT,CHEST)
	check(label+"_repeat_claim_denied",money()==coins+20 and not Game.quest_point_available(CRYPT,CHEST))
	return state_r().get("claimed",false) and money()==coins+20

func class_case(cls:String)->void:
	await setup_profile(cls,cls=="warrior" or cls=="rogue")
	if not await enter_crypt(cls):return
	var before:=ledger();var hp:=Game.hp
	check(cls+"_initial_real_controller",is_instance_valid(relic) and relic.scene_file_path=="res://scenes/stages/controllers/crypt_reliquary.tscn" and panels_closed() and not state_r().get("claimed",false) and old_chest_present())
	if not is_instance_valid(relic):return
	check(cls+"_authored_closed_panel_art_collision_parity",panels_art_matches(false))
	var e:=guardian()
	check(cls+"_real_guardian",is_instance_valid(e) and not e.dead and e.reliquary_guardian and e.type=="skeleton" and e.world==main.world)
	if not is_instance_valid(e):return
	check(cls+"_initial_chest_locked",not Game.quest_point_available(CRYPT,CHEST) and Game.quest_point_interact(CRYPT,CHEST).is_empty())
	if cls=="rogue":await action_tap("sneak")
	if not await northwest(cls):return
	var solved:=false
	match cls:
		"warrior":solved=await warrior_route()
		"mage":solved=await mage_route()
		"rogue":solved=await rogue_route()
		"paladin":solved=await paladin_route()
	if not solved:return
	await frames(3)
	check(cls+"_authored_open_panel_art_collision_parity",panels_art_matches(true))
	Game.quest_point_interact(CRYPT,CHEST)
	check(cls+"_distant_claim_denied",not state_r().get("claimed",false) and money()==300)
	if not await claim(cls,cls=="warrior"):return
	before["gold"]=320
	check(cls+"_no_campaign_or_farm_change",ledger()==before and old_chest_present() and not main.player.dead,[ledger(),before,Game.hp,hp])
	if not await path([Vector2(60,135),Vector2(60,170)],cls+"_open_south_exit"):return
	if not await leave_crypt(cls+"_claimed_leave"):return
	check(cls+"_disk_claim",Game.load_game() and state_r().get("claimed",false) and money()==320 and ledger()==before)
	if not await enter_crypt(cls+"_reenter"):return
	check(cls+"_durable_open_and_no_guard",panels_open() and panels_art_matches(true) and state_r().get("claimed",false) and not is_instance_valid(guardian()) and not relic.get_node("ChestClosed").visible and relic.get_node("ChestEmpty").visible and old_chest_present() and money()==320,[state_r(),money()])

func legacy_cases()->void:
	for pos in [Vector2(60,76),Vector2(100,70),Vector2(150,155)]:
		await setup_profile("rogue")
		Game.state["map"]=CRYPT;Game.state["x"]=pos.x;Game.state["y"]=pos.y
		var old:=ledger()
		check("legacy_disk_seed_"+str(pos),Game.try_save_game() and Game.load_game())
		main.goto_map(CRYPT,Vector2(float(Game.state["x"]),float(Game.state["y"])));await frames(45);relic=main.world.get("reliquary")
		await isolate_old_mobs()
		check("legacy_locked_recovery_"+str(pos),main.player.global_position.distance_to(Vector2(150,155))<3 and not main.world.wall_hit(main.player.body_rect().grow(-1)) and panels_closed() and not state_r().get("claimed",false) and ledger()==old,[main.player.global_position,state_r()])

func scope_cases()->void:
	Game.new_game("warrior");Game.Tut.skip();main.player.revive()
	main.goto_map(CRYPT,Vector2(413,764));await frames(15)
	check("old_pre_zal_crypt_no_reliquary",not is_instance_valid(main.world.get("reliquary")) and not Game.quest_point_available(CRYPT,LATCH) and not main.world.wall_hit(SOUTH.grow(-3)))
	await setup_profile("warrior")
	Game.rehearsal=true
	main.goto_map(CRYPT,Vector2(413,764));await frames(15)
	check("rehearsal_no_reliquary",not is_instance_valid(main.world.get("reliquary")) and not Game.quest_point_available(CRYPT,LATCH))
	Game.rehearsal=false
	Game.Ch2.set_step("done")
	main.goto_map("sanctum",Vector2(613,590));await frames(30)
	main.start_rush()
	for i in 300:
		if main.world.key==CRYPT and main.world.rush:break
		await frames(1)
	check("native_rush_memory_excludes_reliquary",main.world.key==CRYPT and main.world.rush and not is_instance_valid(main.world.get("reliquary")) and not Game.quest_point_available(CRYPT,LATCH),main.world.scene_file_path)
	if is_instance_valid(main.rush_run):main.rush_run.abort()

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1)
	for cls in ["warrior","mage","rogue","paladin"]:await class_case(cls)
	await legacy_cases()
	await scope_cases()
	check("all_four_native_claims",results.has("warrior_one_time_claim") and results.has("mage_one_time_claim") and results.has("rogue_one_time_claim") and results.has("paladin_one_time_claim"),route_steps)
	printerr("CRYPT_RELIQUARY_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
