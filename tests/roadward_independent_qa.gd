extends "res://tests/caravan_cargo_independent_qa.gd"
## Real mobile joystick/Talk/signature/cover. Prior Toll settlement is seeded
## as an old save; no local target HP, status, position or controller progress
## mutation during genuine class or ordinary route. Explicit adversarial old
## callback is a negative-only test. Disposable XDG user profile required.
const CAMP:="camp"
const CONSOLE:="roadward_console"
const WEST:="roadward_west"
const EAST:="roadward_east"
const COLD:=Rect2(400,555,108,50)
var ward:Node
var movement_steps:=0

func normalize(v:Variant)->Variant:
	if v is Dictionary:
		var d:Dictionary={}
		for k in v:d[k]=normalize(v[k])
		return d
	if v is Array:return v.map(func(a):return normalize(a))
	if v is float and is_equal_approx(v,round(v)):return int(round(v))
	return v

func ledger()->Dictionary:
	return normalize({"toll":Game.toll(),"q":[Game.q(1),Game.q(2),Game.q(3)],"brann":Game.brann(),"c2":Game.Ch2.st(),"sigils":Game.state.get("sigils",{}),"defeated":Game.state.get("defeated",{}),"xp":int(Game.state.get("xp",0)),"level":Game.lvl(),"gold":money(),"potions":potions(),"bag":Game.Gear.bag(),"contracts":Game.state.get("contracts",{}),"kills":Game.state.get("v18",{}).get("kills",{}),"lifetime_kills":Game.Ach.stat("kills"),"tutorial":Game.Tut.st()})

func phase()->String:
	return str(ward.get("phase")) if is_instance_valid(ward) else "missing"

func done()->bool:
	return bool(Game.state.get("roadward_claimed",false))

func path(points:Array,label:String)->bool:
	for pos:Vector2 in points:
		if not await walk_to(pos,CAMP,1400):
			check(label+"_walk",false,[pos,main.player.global_position,phase(),Game.hp]);return false
		movement_steps+=1
	return true

func action_tap(id:String,hold_frames:=2)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var point:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new();down.index=8;down.position=point;down.pressed=true
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(8,"")==id
	await frames(hold_frames)
	var up:=InputEventScreenTouch.new();up.index=8;up.position=point;up.pressed=false
	get_viewport().push_input(up,true);await frames(2)
	return ok

func wait_cd()->void:
	for i in 1000:
		if main.player.shove_cd<=0.0 and main.player.attacking<=0.0:break
		await frames(1)

func signature(label:String,steer:=Vector2.ZERO)->bool:
	await wait_cd()
	var old:int=main.player.sig_uses
	if steer!=Vector2.ZERO:joystick_touch(true);joystick_drag(steer);await frames(1)
	var tap:=await action_tap("shove",1)
	if steer!=Vector2.ZERO:joystick_touch(false)
	await frames(2)
	var ok:bool=tap and main.player.sig_uses==old+1
	check(label+"_actual_signature",ok,[old,main.player.sig_uses,main.player.shove_cd,main.player.global_position])
	return ok

func setup_profile(cls:String,settled:=true,skip_tutorial:=true)->void:
	seed(4912);Game.new_game(cls)
	if skip_tutorial:Game.Tut.skip()
	else:Game.state["tut"]={"step":"strike","hits":1,"rolls":0}
	main.player.revive()
	Game.set_q(1,"done");Game.set_q(2,"done");Game.set_q(3,"active")
	Game.state["defeated"]={"boss":true,"boss2":true};Game.state["brann"]="done"
	Game.state["toll"]={"st":"done" if settled else "active","how":"ghost","ledger":true,"truce":false,"fight_started":false}
	Game.state["gold"]=500
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en");Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)

func enter_camp(label:String)->bool:
	main.goto_map("forest",Vector2(600,800))
	# Keep the old forest checkpoint encounter isolated from our actual gate.
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world and not n.boss:n.queue_free()
	await frames(45)
	var gate:=await cross_exit(Vector2.DOWN,CAMP)
	ward=main.world.get("roadward") if gate else null
	check(label+"_actual_camp_gate",gate and main.world.scene_file_path=="res://scenes/maps/camp.tscn" and main.player.global_position.distance_to(Vector2(100,72))<3,[main.world.key,main.player.global_position])
	return gate

func console_from_entry(label:String)->bool:
	return await path([Vector2(600,80),Vector2(600,205)],label)

func leave_camp(label:String)->bool:
	if not await path([Vector2(600,205),Vector2(600,80),Vector2(100,74)],label):return false
	var ok:=await cross_exit(Vector2.UP,"forest")
	check(label+"_real_exit",ok,[main.world.key,main.player.global_position])
	return ok

func choose_start(index:int,label:String,cancel:=false)->bool:
	var n:Node=main.player.near_npc
	var ok:bool=is_instance_valid(n) and n.get_meta("point_id","")==CONSOLE and n.scene_file_path.ends_with("roadward_console.tscn")
	check(label+"_actual_console_marker",ok,main.player.global_position)
	if not ok:return false
	check(label+"_actual_choice",await open_talk(CONSOLE) and main.hud.dialogue.choosing())
	if not main.hud.dialogue.choosing():return false
	var phase_before:=phase()
	var choice_ok:=await press_choice(index,cancel)
	await frames(5)
	var expected:String=phase_before if cancel else "trial" if index==0 else "fallback" if index==1 else "idle"
	check(label+"_native_choice_result",choice_ok and phase()==expected and (main.hud.dialogue.choosing() if cancel else not main.hud.dialogue.visible),[phase(),expected])
	return choice_ok and phase()==expected

func actual_effigy()->Node:
	return ward.get("effigy") if is_instance_valid(ward) else null

func warrior_route()->bool:
	if not await path([Vector2(680,240),Vector2(680,440),Vector2(600,440)],"warrior_stance"):return false
	var e:=actual_effigy()
	check("warrior_live_effigy",is_instance_valid(e) and e.roadward_effigy and e.global_position.distance_to(Vector2(600,270))<3)
	if not is_instance_valid(e):return false
	var home:Vector2=e.global_position
	# Aim down, away from selected real effigy; a button alone cannot solve.
	if not await signature("warrior_wrong_direction",Vector2.DOWN):return false
	await frames(90)
	check("warrior_wrong_lasso_denied",phase()=="trial" and is_instance_valid(e) and e.global_position.distance_to(home)<5 and not e.has_status("stun"),e.global_position)
	if not await path([Vector2(600,440)],"warrior_correct_stance"):return false
	if not await signature("warrior_lasso"):return false
	var saw_stun:=false;var farthest:=0.0
	for i in 150:
		if is_instance_valid(e):
			saw_stun=saw_stun or e.has_status("stun")
			farthest=maxf(farthest,e.global_position.distance_to(home))
		if phase()=="solved":break
		await frames(1)
	check("warrior_actual_lasso_displacement",phase()=="solved" and saw_stun and farthest>60,[phase(),farthest,saw_stun])
	return phase()=="solved"

func bolt_shots()->Array:
	return main.world.bossfx.shots.filter(func(s):return s.has("roadward_token"))

func wait_bolt()->bool:
	for i in 240:
		if not bolt_shots().is_empty():return true
		await frames(1)
	return false

func mage_route()->bool:
	if not await path([Vector2(730,300),Vector2(730,420)],"mage_disc"):return false
	var hp:=Game.hp
	var no_ward:bool=main.player.ward_t<=0.0
	check("mage_real_unwarded_bolt_launched",await wait_bolt() and no_ward)
	# Do nothing, then try ordinary guard on next actual impact: neither is ward.
	for i in 120:
		if bolt_shots().is_empty():break
		await frames(1)
	check("mage_unwarded_not_certified",phase()=="trial" and Game.hp==hp and main.player.ward_t<=0.0)
	check("mage_guard_bolt_launched",await wait_bolt())
	var guarded:=await action_tap("block",110)
	check("mage_ordinary_guard_not_ward",guarded and phase()=="trial" and main.player.ward_t<=0.0 and Game.hp==hp)
	# A real native dodge of another tagged bolt is not ward absorption.
	check("mage_dodge_bolt_launched",await wait_bolt())
	var rolls0:int=main.player.rolls_n
	joystick_touch(true);joystick_drag(Vector2.RIGHT);await frames(1)
	var rolled:=await action_tap("dodge",1)
	joystick_touch(false);await frames(50)
	check("mage_actual_dodge_not_ward",rolled and main.player.rolls_n==rolls0+1 and phase()=="trial" and main.player.ward_t<=0.0 and Game.hp==hp,[main.player.rolls_n,rolls0,main.player.global_position,Game.hp])
	# Leave an unfinished trial, not claiming a projectile was still alive
	# by the time the player physically reaches the distant north exit.
	if not await path([Vector2(730,300),Vector2(600,205)],"mage_retreat"):return false
	var old_token:int=ward.token
	if not await leave_camp("mage_partial_leave"):return false
	check("mage_partial_disk_reload",Game.load_game() and not done())
	if not await enter_camp("mage_partial_reentry") or not await console_from_entry("mage_retry"):return false
	check("mage_transient_reset",phase()=="idle" and bolt_shots().is_empty(),[phase(),old_token,ward.token])
	if not await choose_start(0,"mage_retry"):return false
	if not await path([Vector2(730,300),Vector2(730,420)],"mage_new_disc"):return false
	if not await signature("mage_native_feather"):return false
	var ward_before:float=main.player.ward_t
	var saw_bolt:=false
	for i in 240:
		saw_bolt=saw_bolt or not bolt_shots().is_empty()
		if phase()=="solved":break
		await frames(1)
	check("mage_real_bolt_absorbs_ward",phase()=="solved" and saw_bolt and ward_before>0.0 and main.player.ward_t<=0.0 and Game.hp==hp,[phase(),saw_bolt,ward_before,main.player.ward_t,Game.hp,hp])
	return phase()=="solved"

func rogue_route()->bool:
	# Visible shot from the clear waypoint cannot certify an ordinary arrow.
	if not await path([Vector2(360,300),Vector2(210,300),Vector2(210,450)],"rogue_visible_approach"):return false
	var e:=actual_effigy()
	check("rogue_visible_alerted",is_instance_valid(e) and e.alert and not main.player.sneaking)
	if not await signature("rogue_visible_arrow"):return false
	await frames(55)
	check("rogue_visible_arrow_denied",phase()!="solved" and not done())
	if not await path([Vector2(210,300),Vector2(360,300),Vector2(600,205)],"rogue_retry"):return false
	if not await choose_start(0,"rogue_retry"):return false
	# Sneak BEFORE approaching the stationary watcher; real inside-west grass.
	if not await action_tap("sneak"):return false
	if not await path([Vector2(360,300),Vector2(210,300),Vector2(210,450)],"rogue_hidden_approach"):return false
	e=actual_effigy()
	var covered:bool=main.player.sneaking and main.world.in_grass(main.player.global_position) and main.player.stealth_mul()<=0.27 and is_instance_valid(e) and not e.alert
	check("rogue_actual_unalerted_grass",covered,[main.player.global_position,main.player.stealth_mul(),e.alert if is_instance_valid(e) else "missing"])
	if not covered:return false
	if not await signature("rogue_hidden_miss",Vector2.LEFT):return false
	var actual_shot:Dictionary={}
	for s in main.world.spells.shots:
		if s.get("roadward_hidden",false):actual_shot=s.duplicate(true);break
	check("rogue_hidden_real_launch_has_token",not actual_shot.is_empty() and not main.player.sneaking,actual_shot.get("roadward_token",-1))
	await frames(50)
	check("rogue_hidden_miss_not_success",phase()=="trial")
	if not await path([Vector2(210,300),Vector2(360,300),Vector2(600,205)],"rogue_generation_retry"):return false
	if not await choose_start(0,"rogue_generation_retry"):return false
	e=actual_effigy()
	# Adversarial callback only: old real shot record cannot certify a new trial.
	check("rogue_generation_changed",ward.token!=int(actual_shot.get("roadward_token",-1)))
	ward.on_arrow_hit(e,actual_shot)
	check("rogue_stale_token_denied",phase()=="trial" and not done())
	if not main.player.sneaking:await action_tap("sneak")
	if not await path([Vector2(360,300),Vector2(210,300),Vector2(210,450)],"rogue_real_approach"):return false
	e=actual_effigy()
	check("rogue_second_unalerted_grass",main.player.sneaking and main.world.in_grass(main.player.global_position) and is_instance_valid(e) and not e.alert)
	if not await signature("rogue_hidden_hit"):return false
	var saw_real_shot:=false
	for i in 90:
		for s in main.world.spells.shots:
			if s.get("roadward_hidden",false) and int(s.get("roadward_token",-1))==ward.token:saw_real_shot=true
		if phase()=="solved":break
		await frames(1)
	check("rogue_real_hidden_projectile_hit",phase()=="solved" and saw_real_shot and not main.player.sneaking,[phase(),saw_real_shot])
	return phase()=="solved"

func paladin_route()->bool:
	if not await path([Vector2(500,410),Vector2(374,500),Vector2(374,590)],"paladin_west"):return false
	check("paladin_real_cold_field",main.world.on_ice(Rect2(430,555,26,34)) and not main.world.on_ice(main.player.body_rect()))
	var hp:=Game.hp
	if not await path([Vector2(535,590)],"paladin_cold_unprotected"):return false
	check("paladin_unprotected_freeze_denied",phase()=="trial" and main.player.statuses.has("freeze") and Game.hp==hp)
	if not await path([Vector2(374,590)],"paladin_cold_return"):return false
	for i in 300:
		if not main.player.statuses.has("freeze"):break
		await frames(1)
	if not await signature("paladin_bypass_fire"):return false
	check("paladin_cast_alone_not_success",phase()=="trial" and main.player.fire_t>0.0)
	if not await path([Vector2(374,530),Vector2(535,530),Vector2(535,590)],"paladin_bypass"):return false
	check("paladin_cold_bypass_denied",phase()=="trial" and not done())
	if not await path([Vector2(374,590)],"paladin_wrong_direction"):return false
	check("paladin_wrong_direction_denied",phase()=="trial" and not done())
	for i in 300:
		if not main.player.statuses.has("freeze"):break
		await frames(1)
	if not await signature("paladin_actual_fire"):return false
	var saw_cold:=false;var no_freeze:=true
	joystick_touch(true)
	for i in 150:
		if COLD.intersects(main.player.body_rect()):
			saw_cold=saw_cold or main.world.on_ice(main.player.body_rect())
			no_freeze=no_freeze and not main.player.statuses.has("freeze") and main.player.fire_t>0.0
		if main.player.body_rect().position.x>=COLD.end.x:break
		joystick_drag(Vector2.RIGHT);await frames(1)
	joystick_touch(false);await frames(5)
	check("paladin_full_body_fire_crossing",phase()=="solved" and saw_cold and no_freeze and main.player.body_rect().position.x>=COLD.end.x and Game.hp==hp,[phase(),saw_cold,no_freeze,main.player.global_position,main.player.fire_t,Game.hp])
	return phase()=="solved"

func return_console(cls:String)->bool:
	match cls:
		"warrior":return await path([Vector2(680,440),Vector2(680,300),Vector2(600,205)],"warrior_return")
		"mage":return await path([Vector2(730,300),Vector2(600,205)],"mage_return")
		"rogue":return await path([Vector2(210,300),Vector2(360,300),Vector2(600,205)],"rogue_return")
		"paladin":return await path([Vector2(535,500),Vector2(500,410),Vector2(600,205)],"paladin_return")
	return false

func claim(label:String,fail_save:=false)->bool:
	var n:Node=main.player.near_npc
	check(label+"_claim_console",is_instance_valid(n) and n.get_meta("point_id","")==CONSOLE and phase()=="solved")
	var start_gold:=money()
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if fail_save:
		check(label+"_block_reward_save",DirAccess.make_dir_absolute(tmp)==OK)
		check(label+"_failed_reward_rolls_back",await action_tap("talk") and not done() and phase()=="solved" and money()==start_gold)
		check(label+"_unblock_reward_save",DirAccess.remove_absolute(tmp)==OK)
	check(label+"_reward_once",await action_tap("talk") and done() and phase()=="done" and money()==start_gold+15,[money(),start_gold,phase()])
	Game.quest_point_interact(CAMP,CONSOLE)
	check(label+"_duplicate_denied",money()==start_gold+15)
	return done() and money()==start_gold+15

func fallback_case()->void:
	await setup_profile("paladin",true,false)
	Game.hp=1.0 # explicit old low-health fixture; no invulnerability/recovery
	var before:=ledger();var hp:=Game.hp
	if not await enter_camp("fallback") or not await console_from_entry("fallback"):return
	check("fallback_preserves_old_tutorial",Game.Tut.step()=="strike")
	if not await choose_start(1,"fallback"):return
	if not await path([Vector2(300,510),Vector2(270,580)],"fallback_first_west"):return
	check("fallback_west_first_works",await action_tap("talk") and phase()=="fallback" and ward._stones==[WEST] and money()==500)
	if not await path([Vector2(300,510),Vector2(600,205)],"fallback_reset"):return
	if not await choose_start(1,"fallback_reset"):return
	check("fallback_restart_clears_only_attempt",ward._stones.is_empty() and not done() and money()==500)
	Game.quest_point_interact(CAMP,EAST)
	check("fallback_remote_stone_denied",ward._stones.is_empty())
	if not await path([Vector2(760,350),Vector2(950,550)],"fallback_east"):return
	check("fallback_first_actual_stone",await action_tap("talk") and phase()=="fallback" and ward._stones==[EAST])
	Game.quest_point_interact(CAMP,EAST)
	check("fallback_duplicate_stone_denied",phase()=="fallback" and ward._stones==[EAST])
	if not await path([Vector2(600,570),Vector2(270,580)],"fallback_west"):return
	check("fallback_second_actual_stone",await action_tap("talk") and phase()=="solved" and not done() and money()==500)
	if not await path([Vector2(300,510),Vector2(600,205)],"fallback_return"):return
	if not await claim("fallback",true):return
	before["gold"]=515
	check("fallback_equal_reward_no_other_progress",ledger()==before and Game.hp==hp and Game.Tut.step()=="strike",[ledger(),before])

func class_case(cls:String)->void:
	await setup_profile(cls)
	var before:=ledger();var hp:=Game.hp
	if not await enter_camp(cls) or not await console_from_entry(cls):return
	var old_live:Array=[]
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and not n.dead and n.world==main.world and not n.is_queued_for_deletion():old_live.append(n.type)
	check(cls+"_old_toll_clean_camp",phase()=="idle" and old_live.is_empty() and Game.toll_st()=="done" and not done(),[old_live,main.world.stats["enemies"],phase()])
	if cls=="warrior":
		if not await choose_start(0,"cancelled_touch",true):return
		check("native_cancelled_choice_no_effect",await press_choice(2) and phase()=="idle")
	if not await choose_start(0,cls):return
	var floor_names:Array=["WarriorFloor","MageFloor","RogueFloor","PaladinFloor","StoneWestFloor","StoneEastFloor"]
	var chosen:String=cls.capitalize()+"Floor"
	var art_ok:bool=ward.scene_file_path=="res://scenes/stages/controllers/roadward.tscn" and ward.get_node("ConsoleFloor").visible
	for f:String in floor_names:
		var sprite:Sprite2D=ward.get_node(f)
		art_ok=art_ok and sprite.visible==(f==chosen) and sprite.owner==ward and sprite.texture!=null
	check(cls+"_only_selected_floor_visible",art_ok,chosen)
	var solved:=false
	match cls:
		"warrior":solved=await warrior_route()
		"mage":solved=await mage_route()
		"rogue":solved=await rogue_route()
		"paladin":solved=await paladin_route()
	if not solved:return
	Game.quest_point_interact(CAMP,CONSOLE)
	check(cls+"_distant_claim_denied",phase()=="solved" and not done() and money()==500)
	if not await return_console(cls):return
	if not await claim(cls,cls=="warrior"):return
	before["gold"]=515
	check(cls+"_no_farming_or_campaign_change",ledger()==before and Game.hp==hp and not main.player.dead,[ledger(),before,Game.hp,hp])
	if not await leave_camp(cls+"_claimed_leave"):return
	check(cls+"_disk_claim",Game.load_game() and done() and money()==515 and ledger()==before)
	if not await enter_camp(cls+"_reenter"):return
	var post_art:bool=ward.get_node("ConsoleFloor").visible
	for f:String in floor_names:post_art=post_art and not ward.get_node(f).visible
	check(cls+"_durable_beacon_no_trial",phase()=="done" and not Game.quest_point_available(CAMP,CONSOLE) and actual_effigy()==null and money()==515 and post_art,[phase(),money(),post_art])

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1)
	# Existing active Toll cannot expose the new optional console.
	await setup_profile("warrior",false)
	if await enter_camp("active_toll"):
		check("active_toll_roadward_locked",not Game.quest_point_available(CAMP,CONSOLE) and Game.quest_point_interact(CAMP,CONSOLE).is_empty())
	for cls in ["warrior","mage","rogue","paladin"]:await class_case(cls)
	await fallback_case()
	check("all_five_rewards_earned",results.has("warrior_reward_once") and results.has("mage_reward_once") and results.has("rogue_reward_once") and results.has("paladin_reward_once") and results.has("fallback_reward_once"),movement_steps)
	printerr("ROADWARD_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
