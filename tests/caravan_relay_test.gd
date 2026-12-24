extends "res://tests/caravan_fund_independent_qa.gd"
## Real native screen-touch movement across the southern yard. Old fund
## saves, optional activation, source/scale/destination, reset and save retry.
const BOARD := Vector2(750,780)
const WEST := Vector2(420,820)
const EAST := Vector2(1080,820)
const WEIGH := Vector2(750,650)
const MID := Vector2(750,820)

func relay() -> Node:
	return main.world.caravan_relay

func touch_move(p: Vector2, dest_map := "") -> bool:
	var pad: Control=main.hud.pad
	var xform:=pad.get_global_transform_with_canvas()
	var origin:=Vector2(pad.size.x-110.0 if bool(Game.settings.get("left_hand",false)) else 110.0,pad.size.y-100.0)
	var touch:=InputEventScreenTouch.new()
	touch.index=19
	touch.position=xform*origin
	touch.pressed=true
	get_viewport().push_input(touch,true)
	await frames(1)
	var last:=touch.position
	var reached:=false
	for i in 700:
		if dest_map!="" and main.world.key==dest_map:
			reached=true
			break
		if main.switching:
			await frames(1)
			continue
		var d: Vector2=p-main.player.global_position
		if dest_map=="" and d.length()<6.0:
			reached=true
			break
		var drag:=InputEventScreenDrag.new()
		drag.index=19
		drag.position=xform*(origin+d.normalized()*48.0)
		drag.relative=drag.position-last
		last=drag.position
		get_viewport().push_input(drag,true)
		await frames(1)
	touch=InputEventScreenTouch.new()
	touch.index=19
	touch.position=last
	get_viewport().push_input(touch,true)
	await frames(3)
	return reached

func touch_way(ps: Array, tag: String) -> bool:
	for p in ps:
		if not await touch_move(p):
			check("touch_route_stall_"+tag,false,[p,main.player.global_position])
			return false
	return true

func target_is(p: Vector2) -> bool:
	return Game.quest_target().get("pos")==p and Game.quest_target().get("kind")=="pickup"

func show_cargo(mode: String, p: Vector2) -> bool:
	var c: Node2D=relay().cargo
	return c.is_visible_in_tree() and c.mode==mode and c.variant==choice() and c.get_parent()==main.world.ysort and c.global_position.distance_to(p)<3.0

func carry_at_hero() -> bool:
	return show_cargo("carried",main.player.global_position+Vector2(0,0.5))

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		await relay_case(cls)
	# NG+ retains the already-claimed fund and relay completion together,
	# so it cannot mint a second small reward. A genuinely new hero has neither.
	Game.start_ng()
	main.goto_map(MARKET,Vector2(740,95))
	await frames(6)
	check("ng_keeps_once_only_relay",Game.ng()==1 and Game.caravan_relay_state()=="done" and claimed() and relay().phase=="done" and not Game.quest_point_available(MARKET,"caravan_relay_start") and not Game.claim_caravan_relay(relay()) and int(Game.state["gold"])==75)
	Game.state["caravan_fund"]={"heard":["merchant","porter"],"choice":"invalid","claimed":true}
	await frames(3)
	check("invalid_fund_branch_cannot_relay",Game.caravan_relay_state()=="" and not Game.quest_point_available(MARKET,"caravan_relay_start") and not Game.claim_caravan_relay(relay()) and int(Game.state["gold"])==75)
	Game.new_game("warrior")
	await frames(3)
	check("fresh_hero_no_relay_inheritance",not Game.state.has("caravan_relay") and not Game.state.has("caravan_fund") and Game.caravan_relay_state()=="" and not Game.claim_caravan_relay(relay()))
	printerr("CARAVAN_RELAY_RESULT "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func relay_case(cls: String) -> void:
	var branch: String="provisions" if cls in ["warrior","rogue"] else "contract"
	var source:=WEST if branch=="provisions" else EAST
	var destination:=EAST if branch=="provisions" else WEST
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	# Legacy already-claimed fund, no relay state. Preserve its reward.
	Game.state["caravan_fund"]={"heard":["merchant","porter"],"choice":branch,"claimed":true}
	Game.state["gold"]=70
	Game.state["potions"]=4
	Game.state["map"]=MARKET
	Game.state["x"]=740.0
	Game.state["y"]=95.0
	check("legacy_disk_roundtrip_"+cls,Game.try_save_game() and Game.load_game() and claimed() and choice()==branch and not Game.state.has("caravan_relay"))
	main._on_start("",true)
	await frames(20)
	check("legacy_compass_return_and_no_cargo_"+cls,Game.quest_target().get("kind")=="exit" and Game.quest_target().get("pos")==Vector2(740,10) and relay().phase=="" and not relay().cargo.visible and Game.quest_point_available(MARKET,"caravan_relay_start"))
	var board: Node = main.world.ysort.get_node_or_null("QuestPoint_caravan_relay_start")
	check("old_save_physical_board_visible_"+cls,is_instance_valid(board) and board.visible and board.has_node("BoardArt") and board.get_node("BoardArt").texture!=null and board.get_node("BoardArt").is_visible_in_tree())
	check("distant_start_denied_"+cls,Game.quest_point_interact(MARKET,"caravan_relay_start").is_empty() and not Game.state.has("caravan_relay"))
	if not await touch_way([Vector2(740,395),Vector2(650,395),Vector2(650,580),Vector2(750,580),BOARD],cls):return
	check("intentional_start_talk_"+cls,await read("caravan_relay_start") and Game.caravan_relay_state()=="ready" and relay().phase=="ready")
	check("visible_source_and_real_target_"+cls,show_cargo("source",source) and target_is(source))
	if not await touch_way([MID,source],cls):return
	check("physical_pickup_touch_"+cls,relay().phase=="carrying" and carry_at_hero() and target_is(WEIGH))
	# Walk directly to the wrong end before weighing: no reward.
	if not await touch_way([MID,destination],cls):return
	check("unweighed_destination_rejected_"+cls,relay().phase=="carrying" and carry_at_hero() and int(Game.state["gold"])==70 and not Game.claim_caravan_relay(relay()))
	var warning:=Game.t("Weigh the cargo first.","ابتدا بار را توزین کن.")
	var seen: bool=main.hud.notify.text_l.text==warning
	for q in main.hud.notify.queue:
		seen=seen or str(q[0])==warning
	check("wrong_destination_feedback_"+cls,seen,[main.hud.notify.text_l.text,main.hud.notify.queue])
	if cls=="warrior":
		if not await touch_way([MID,BOARD],cls):return
		check("explicit_reset_returns_crate_"+cls,await read("caravan_relay_start") and relay().phase=="ready" and show_cargo("source",source))
		if not await touch_way([MID,source],cls):return
		check("real_pickup_after_reset_"+cls,relay().phase=="carrying")
		# Normal leave and reenter the district while carrying; only stable
		# intent persists. Use the clear west-of-well lane.
		if not await touch_way([MID,Vector2(650,820),Vector2(650,580),Vector2(650,395),Vector2(740,395),Vector2(740,95)],cls):return
		check("real_exit_with_cargo_resets_attempt_"+cls,await touch_move(Vector2(740,-20),"village") and Game.caravan_relay_state()=="ready")
		if main.world.key!="village":return
		check("real_reenter_from_village_"+cls,await touch_move(Vector2(740,700),MARKET))
		if main.world.key!=MARKET:return
		check("fresh_map_source_restored_"+cls,relay().phase=="ready" and show_cargo("source",source) and int(Game.state["gold"])==70)
		if not await touch_way([Vector2(740,395),Vector2(650,395),Vector2(650,580),Vector2(650,820),source],cls):return
	elif cls=="mage":
		# Exact load of saved ready intent while carrying resets transient work.
		check("save_reload_resets_carry_"+cls,Game.load_game())
		await frames(3)
		check("reload_has_source_not_payload_"+cls,relay().phase=="ready" and show_cargo("source",source))
		if not await touch_way([MID,source],cls):return
	if not await touch_way([MID,WEIGH],cls):return
	check("weighed_by_touch_movement_"+cls,relay().phase=="weighed" and carry_at_hero() and target_is(destination))
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_delivery_save",DirAccess.make_dir_absolute(tmp)==OK)
		if not await touch_way([MID,destination],cls):return
		check("failed_delivery_atomic",relay().phase=="weighed" and Game.caravan_relay_state()=="ready" and int(Game.state["gold"])==70 and carry_at_hero())
		check("unblock_delivery_save",DirAccess.remove_absolute(tmp)==OK)
		await frames(30)
		check("failed_delivery_not_auto_awarded",relay().phase=="weighed" and int(Game.state["gold"])==70)
		if not await touch_way([MID,destination],cls):return
	else:
		if not await touch_way([MID,destination],cls):return
	check("real_delivery_once_"+cls,relay().phase=="done" and Game.caravan_relay_state()=="done" and int(Game.state["gold"])==75 and int(Game.state["potions"])==4 and show_cargo("delivered",destination) and not Game.claim_caravan_relay(relay()))
	check("unchanged_original_fund_and_return_"+cls,claimed() and choice()==branch and Game.quest_target().get("kind")=="exit" and not Game.quest_point_available(MARKET,"caravan_relay_start"))
	main._quit_to_title()
	await frames(8)
	main._on_start("",true)
	await frames(12)
	check("continue_persists_delivered_scene_"+cls,main.world.key==MARKET and relay().phase=="done" and Game.caravan_relay_state()=="done" and show_cargo("delivered",destination) and int(Game.state["gold"])==75 and int(Game.state["potions"])==4)
