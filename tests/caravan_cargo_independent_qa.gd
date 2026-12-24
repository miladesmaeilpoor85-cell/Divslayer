extends "res://tests/caravan_fund_independent_qa.gd"
## Native joystick touch/drag gestures and contextual Talk. No direct joy,
## player-position, cargo or reward mutation in the tested physical sequence.
## Setup may seed legacy progress and use a disposable profile for faults.
const JOY_FINGER:=11
var q1_snapshot: String
var hp_snapshot: float

func joystick_origin()->Vector2:
	var pad:Control=main.hud.pad
	return Vector2(pad.size.x-116.0 if bool(Game.settings.get("left_hand",false)) else 116.0,pad.size.y-105.0)

func joystick_touch(down:bool)->void:
	var pad:Control=main.hud.pad
	var ev:=InputEventScreenTouch.new()
	ev.index=JOY_FINGER
	ev.position=pad.get_global_transform_with_canvas()*joystick_origin()
	ev.pressed=down
	get_viewport().push_input(ev,true)

func joystick_drag(direction:Vector2)->void:
	var pad:Control=main.hud.pad
	var ev:=InputEventScreenDrag.new()
	ev.index=JOY_FINGER
	ev.position=pad.get_global_transform_with_canvas()*(pad.joy_origin+direction.normalized()*52.0)
	get_viewport().push_input(ev,true)

func walk_to(p:Vector2,key:String,limit:=900)->bool:
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:
		joystick_touch(false)
		return false
	var reached:=false
	for i in limit:
		if main.world.key!=key or main.switching or get_tree().paused:break
		var d:Vector2=p-main.player.global_position
		if d.length()<7.0:
			reached=true
			break
		joystick_drag(d)
		await frames(1)
	joystick_touch(false)
	await frames(3)
	return reached and pad.joy_id==-1 and main.player.joy==Vector2.ZERO

func cross_exit(d:Vector2,destination:String)->bool:
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:
		joystick_touch(false)
		return false
	for i in 200:
		if main.world.key!=destination and not main.switching:
			joystick_drag(d)
		if main.world.key==destination:
			break
		await frames(1)
	joystick_touch(false)
	await frames(48)
	return main.world.key==destination and pad.joy_id==-1 and main.player.joy==Vector2.ZERO

func relay()->Node:
	return main.world.get("caravan_relay") if main.world.key==MARKET else null

func phase()->String:
	var r:=relay()
	return str(r.get("phase")) if is_instance_valid(r) else ""

func saved_relay()->String:
	return str(Game.state.get("caravan_relay",""))

func visual_phase(tag:String,expected:String,branch:String)->void:
	var r:=relay()
	if not is_instance_valid(r):
		check(tag+"_visual_phase",false);return
	var cargo:Node2D=r.cargo
	var src:Node2D=r.west_pad if branch=="provisions" else r.east_pad
	var dst:Node2D=r.east_pad if branch=="provisions" else r.west_pad
	var weigh:Node2D=r.weigh_pad
	if not is_instance_valid(cargo) or not is_instance_valid(src) or not is_instance_valid(dst) or not is_instance_valid(weigh):
		check(tag+"_visual_phase",false);return
	var body:Node2D=cargo.get_node("Body")
	var crate:Sprite2D=cargo.get_node("Body/Crate")
	var owns:bool=r.scene_file_path=="res://scenes/stages/caravan_relay/caravan_relay.tscn" and r.get_parent()==main.world and cargo.scene_file_path=="res://scenes/stages/visuals/caravan_relay_visual.tscn" and cargo.get_parent()==main.world.ysort and crate.owner==cargo and crate.texture!=null
	for pad in [src,dst,weigh]:
		owns=owns and pad.scene_file_path=="res://scenes/stages/visuals/caravan_relay_pad.tscn" and pad.get_parent()==main.world
	var ok:bool=owns and cargo.variant==branch
	match expected:
		"":
			ok=owns and not cargo.visible and not src.visible and not dst.visible and not weigh.visible
		"ready":
			ok=ok and cargo.visible and cargo.mode=="source" and cargo.position==r.source_feet() and body.position==Vector2.ZERO and src.mode=="source" and dst.mode=="inactive" and weigh.mode=="inactive"
		"carrying","weighed":
			ok=ok and cargo.visible and cargo.mode=="carried" and cargo.global_position.distance_to(main.player.global_position)<3.0 and body.position.y<0 and body.z_index==1 and src.mode=="inactive"
			ok=ok and (weigh.mode=="weigh" and dst.mode=="inactive" if expected=="carrying" else weigh.mode=="inactive" and dst.mode=="destination")
		"done":
			ok=ok and cargo.visible and cargo.mode=="delivered" and cargo.position==r.destination_feet() and body.position==Vector2.ZERO and dst.mode=="delivered" and not src.visible and not weigh.visible
	check(tag+"_visual_phase",ok,[expected,cargo.mode,cargo.variant,cargo.position,src.mode,dst.mode,weigh.mode,body.position,owns])

func live_objective(tag:String,fragment:String)->void:
	check(tag+"_local_hud",main.hud.quest.visible and main.hud.quest_l.text==Game.objective() and Game.objective().contains(fragment),main.hud.quest_l.text)

func money()->int:return int(Game.state.get("gold",0))
func potions()->int:return int(Game.state.get("potions",0))

func assert_economy(tag:String,expected:Dictionary,coins:int,pots:int)->void:
	check(tag+"_fund_and_economy_untouched",Game.caravan_fund()==expected and money()==coins and potions()==pots and Game.q(1)=="active" and Game.quest_step("q1")==q1_snapshot and is_equal_approx(Game.hp,hp_snapshot) and not main.player.dead and Game.fight.is_empty(),[Game.caravan_fund(),money(),potions(),Game.q(1),Game.quest_step("q1"),Game.hp])

func sequence(points:Array,label:String)->bool:
	for pos:Vector2 in points:
		if not await walk_to(pos,MARKET,1200):
			check(label+"_walk_failed",false,[pos,main.player.global_position,phase(),main.hud.pad.joy_id])
			return false
	return true

func follow_phase(expected:String,label:String)->bool:
	await frames(24)
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	joystick_touch(true)
	var pad:Control=main.hud.pad
	if pad.joy_id!=JOY_FINGER:
		joystick_touch(false)
		check(label+"_joystick_acquired",false)
		return false
	var slides:=0
	var steps:=0
	for i in 1500:
		if phase()==expected or main.world.key!=MARKET or main.switching or get_tree().paused:break
		if main.player.get_slide_collision_count()>0:slides+=1
		joystick_drag(Vector2.from_angle(compass.rotation))
		await frames(1)
		steps+=1
	joystick_touch(false)
	await frames(4)
	var ok:bool=phase()==expected and pad.joy_id==-1 and main.player.joy==Vector2.ZERO and slides==0
	check(label+"_native_compass",ok,[phase(),steps,slides,main.player.global_position,Game.quest_target()])
	return ok

func start_board(label:String)->bool:
	if not await sequence([Vector2(750,780)],label+"_start"):return false
	check(label+"_board_near",is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("point_id","")=="caravan_relay_start" and main.player.near_npc.scene_file_path=="res://scenes/stages/caravan_relay/caravan_relay_start.tscn",main.player.global_position)
	return await read("caravan_relay_start")

func go_north_and_return(label:String)->bool:
	if not await sequence([Vector2(750,820),Vector2(650,820),Vector2(650,580),Vector2(650,395),Vector2(740,395),Vector2(740,95)],label+"_north"):return false
	if not await leave(label+"_native_exit"):return false
	check(label+"_load_game",Game.load_game())
	check(label+"_native_reenter",await enter())
	return main.world.key==MARKET

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world()
	await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1);Game.set_setting("compass",1)
	# A new traveler cannot collect cargo before the original decision and payout.
	Game.elder_lines()
	check("unclaimed_native_entry",await enter())
	check("unclaimed_relay_board_locked",not Game.quest_point_available(MARKET,"caravan_relay_start") and saved_relay()=="")
	if await sequence([Vector2(740,395),Vector2(650,395),Vector2(650,580),Vector2(650,820),Vector2(420,820)],"unclaimed_station"):
		check("unclaimed_station_cannot_begin",saved_relay()=="" and phase()!="carrying" and phase()!="weighed")
	for cls in ["warrior","mage","rogue","paladin"]:
		await cargo_case(cls)
	printerr("CARAVAN_CARGO_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func cargo_case(cls:String)->void:
	seed(4817)
	var provisions:bool=cls in ["warrior","rogue"]
	var branch:String="provisions" if provisions else "contract"
	var from_x:float=420.0 if provisions else 1080.0
	var to_x:float=1080.0 if provisions else 420.0
	var source:=Vector2(from_x,820)
	var destination:=Vector2(to_x,820)
	var weigh:=Vector2(750,650)
	if cls=="warrior":
		# Complete the pre-existing quest by the real award path (including old
		# save failures) with native joystick movement from the shared fixture.
		await scenario(cls)
	else:
		# Legacy saves claimed the original benefit without any relay record.
		Game.new_game(cls);Game.Tut.skip();main.player.revive();Game.elder_lines()
		Game.state["caravan_fund"]={"heard":["merchant","porter"],"choice":branch,"claimed":true}
		Game.state["gold"]=177;Game.state["potions"]=4
		Game.state.erase("caravan_relay")
		Game.save_game()
		check(cls+"_old_record_roundtrip",Game.load_game() and not Game.state.has("caravan_relay") and choice()==branch and claimed())
		Game.set_setting("left_hand",cls in ["mage","paladin"])
		Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
		get_tree().root.size=Vector2i(1280,576)
		check(cls+"_native_old_save_entry",await enter())
	if main.world.key!=MARKET:return
	q1_snapshot=Game.quest_step("q1")
	hp_snapshot=Game.hp
	var expected:Dictionary=Game.caravan_fund().duplicate(true)
	var coins:=money()
	var pots:=potions()
	var original_art:Dictionary=visible_props()
	check(cls+"_fund_claimed_before_relay",claimed() and choice()==branch and expected["heard"].size()==2 and saved_relay()=="" and original_art[branch]==2)
	check(cls+"_optional_relay_initial_exit_retained",Game.quest_target().get("kind")=="exit" and Game.quest_target().get("pos")==Vector2(740,10))
	check(cls+"_new_optional_board_available",Game.quest_point_available(MARKET,"caravan_relay_start"))
	if not Game.quest_point_available(MARKET,"caravan_relay_start"):return
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	# No cargo activity or payout until the deliberate start. Walk to a station.
	if not await sequence([Vector2(740,395),Vector2(650,395),Vector2(650,580),Vector2(650,820),source],cls+"_prestart"):return
	check(cls+"_prestart_no_pickup_no_award",saved_relay()=="" and phase()!="carrying" and phase()!="weighed" and money()==coins)
	visual_phase(cls+"_prestart","",branch)
	if not await sequence([Vector2(750,820),Vector2(750,780)],cls+"_board"):return
	if cls=="warrior":
		check("relay_block_initial_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("relay_failed_start_rollback",await start_board("failed_initial") and saved_relay()=="" and money()==coins)
		check("relay_unblock_initial_save",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_explicit_native_start",await start_board(cls) and saved_relay()=="ready" and phase()=="ready")
	if phase()!="ready":return
	visual_phase(cls+"_started","ready",branch)
	live_objective(cls+"_started",Game.t("cargo crate","صندوق بار"))
	check(cls+"_actual_source_target",Game.quest_target().get("pos")==source)
	if cls=="warrior":
		# Wrong station first, and delivery before weighing; no payout.
		if not await sequence([Vector2(750,820),destination],cls+"_wrong_source"):return
		check(cls+"_wrong_station_no_pickup",phase()=="ready" and money()==coins)
		if not await sequence([source],cls+"_real_source"):return
		check(cls+"_real_pickup_phase",phase()=="carrying" and money()==coins and Game.quest_target().get("pos")==weigh)
		if not await sequence([destination],cls+"_unweighed"):return
		check(cls+"_unweighed_delivery_denied",phase()=="carrying" and saved_relay()=="ready" and money()==coins)
		# Reset deliberately at the board and retry from the source.
		if not await sequence([Vector2(750,820),Vector2(750,780)],cls+"_reset"):return
		check(cls+"_native_reset",await start_board("reset") and phase()=="ready" and saved_relay()=="ready" and money()==coins)
		visual_phase(cls+"_reset","ready",branch)
	if not await follow_phase("carrying",cls+"_pickup"):return
	check(cls+"_weigh_target",Game.quest_target().get("pos")==weigh and saved_relay()=="ready")
	visual_phase(cls+"_pickup","carrying",branch)
	live_objective(cls+"_pickup",Game.t("weighing pad","جایگاه توزین"))
	assert_economy(cls+"_pickup",expected,coins,pots)
	if cls=="mage":
		# Reload a real durable ready record while the loaded map still holds
		# transient cargo. Move clear of the source before reloading so it
		# cannot be auto-picked immediately on the same physics tick.
		if not await sequence([Vector2(960,820)],"inside_map_reload"):return
		check("inside_map_saved_carry_intent",Game.try_save_game() and saved_relay()=="ready" and phase()=="carrying")
		check("inside_map_disk_load",Game.load_game())
		await frames(6)
		check("inside_map_reload_resets_carry",phase()=="ready" and saved_relay()=="ready")
		visual_phase("inside_map_reload","ready",branch)
		assert_economy("inside_map_reload",expected,coins,pots)
		if not await follow_phase("carrying","reload_retry_pickup"):return
	if not await follow_phase("weighed",cls+"_weigh"):return
	check(cls+"_delivery_target",Game.quest_target().get("pos")==destination and saved_relay()=="ready")
	visual_phase(cls+"_weighed","weighed",branch)
	live_objective(cls+"_weighed",Game.t("deliver the crate","به مقصد ببر"))
	assert_economy(cls+"_weigh",expected,coins,pots)
	if cls=="warrior":
		# Leaving with weighed cargo must reset transient state, not the original
		# benefit or reward. Use a known safe route around basin and benches.
		if not await go_north_and_return("pending_weighed"):return
		check(cls+"_roundtrip_resets_only_cargo",phase()=="ready" and saved_relay()=="ready" and original_art==visible_props())
		visual_phase(cls+"_roundtrip","ready",branch)
		assert_economy(cls+"_roundtrip",expected,coins,pots)
		if not await follow_phase("carrying","retry_pickup"):return
		if not await follow_phase("weighed","retry_weigh"):return
		# Atomic failed completion: do not mint or lose a valid transient load.
		check("relay_block_completion_save",DirAccess.make_dir_absolute(tmp)==OK)
		if not await sequence([Vector2(750,820),destination],"blocked_delivery"):return
		await frames(4)
		check("relay_failed_delivery_no_award",phase()=="weighed" and saved_relay()=="ready" and money()==coins)
		check("relay_unblock_completion_save",DirAccess.remove_absolute(tmp)==OK)
		await frames(8)
		check("relay_unblocked_still_requires_step_off",phase()=="weighed" and saved_relay()=="ready" and money()==coins)
		# Leave delivery radius to re-trigger a valid completion even if the
		# controller debounces an unsuccessful attempt while standing still.
		if not await sequence([Vector2(to_x,760),destination],"retry_delivery"):return
		await frames(6)
	else:
		if not await follow_phase("done",cls+"_delivery"):return
	check(cls+"_delivery_paid_once",phase()=="done" and saved_relay()=="done" and money()==coins+5 and not Game.quest_point_available(MARKET,"caravan_relay_start"))
	visual_phase(cls+"_done","done",branch)
	assert_economy(cls+"_done",expected,coins+5,pots)
	check(cls+"_old_art_untouched",visible_props()==original_art)
	check(cls+"_done_north_exit_target",Game.quest_target().get("kind")=="exit" and Game.quest_target().get("pos")==Vector2(740,10))
	if not await go_north_and_return("completed_"+cls):return
	check(cls+"_done_roundtrip",saved_relay()=="done" and phase()=="done" and not Game.quest_point_available(MARKET,"caravan_relay_start") and visible_props()==original_art)
	visual_phase(cls+"_done_roundtrip","done",branch)
	# Cross all stations again on the completed save.
	if not await sequence([Vector2(740,395),Vector2(650,395),Vector2(650,580),Vector2(750,650),Vector2(750,820),source,destination],cls+"_repeat"):return
	assert_economy(cls+"_repeat",expected,coins+5,pots)
	check(cls+"_no_repeat_reward",saved_relay()=="done" and phase()=="done")
