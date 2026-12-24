extends "res://tests/caravan_fund_independent_qa.gd"
## Disposable isolated user:// profile; physical camp entry and real touch
## interaction. Fight's final lethal hit is staged (not played combat).
const CTRL:="res://scenes/stages/controllers/thornwood_toll.tscn"
const ITEMS:="res://scenes/stages/thornwood_toll/"

func npc_id(id:String)->Node:
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and main.world.ysort.is_ancestor_of(n) and n.get_meta("id","")==id:return n
	return null

func tap_native(id:String,hold:=1)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(hold if down else 2)
	return true

func talk_named(id:String)->bool:
	var target:Node=main.player.near_npc
	if not is_instance_valid(target) or target.get_meta("id","")!=id:return false
	if not await tap_native("talk"):return false
	await finish_dialogue()
	return true

func scene_check(label:String,box:bool,ledger:bool)->Node:
	var w:Node=main.world
	var c:Node=w.toll_encounter
	var count:=0
	for child in w.get_children():
		if child.scene_file_path==CTRL:count+=1
	check("controller_"+label,is_instance_valid(c) and c.scene_file_path==CTRL and c.get_parent()==w and c.world==w and count==1 and c.parley_radius==190.0)
	check("controller_alias_"+label,is_instance_valid(c) and w.camp_noticed==c.camp_noticed and w.parleying==c.parleying and w.truce==c.truce)
	for id:String in ["strongbox","ledger"]:
		var n:Node=npc_id(id)
		var present:bool=box if id=="strongbox" else ledger
		var occurrences:=0
		for node in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(node) and not node.is_queued_for_deletion() and w.ysort.is_ancestor_of(node) and node.get_meta("id","")==id:occurrences+=1
		var ok:bool=occurrences==(1 if present else 0)
		if present:
			ok=ok and is_instance_valid(n) and n.scene_file_path==ITEMS+id+".tscn" and n.position==(Vector2(251,282) if id=="strongbox" else Vector2(900,300)) and n.get_parent()==w.ysort and n.get_node("PaintedItem").owner==n and n.get_node("PaintedItem").texture!=null and n.get_node("TalkHint").owner==n and n.get_node("TalkHint").draw.get_connections().size()==1
		check("item_"+id+"_"+label,ok,occurrences)
	return c

func authored_audit()->void:
	var ps:PackedScene=load(CTRL)
	var c:Node=ps.instantiate()
	check("authored_toll_controller",c.scene_file_path==CTRL and c.get_script().resource_path=="res://scripts/toll_encounter.gd" and c.parley_radius==190.0)
	c.free()
	for id:String in ["strongbox","ledger"]:
		var p:PackedScene=load(ITEMS+id+".tscn")
		var n:Node2D=p.instantiate()
		check("authored_pickup_"+id,n.scene_file_path==ITEMS+id+".tscn" and n.get_meta("id","")==id and n.position==(Vector2(251,282) if id=="strongbox" else Vector2(900,300)) and n.get_node("PaintedItem").owner==n and n.get_node("PaintedItem").texture.resource_path=="res://assets/art/Items/"+id+".png" and n.get_node("TalkHint").owner==n)
		n.free()

func enter_camp()->bool:
	main.goto_map("forest",Vector2(600,800))
	await frames(45)
	return await cross_exit(Vector2.DOWN,"camp")

func camp_route(points:Array,label:String)->bool:
	for pos in points:
		if not await walk_to(pos,"camp",1100):
			check("walk_"+label,false,[main.player.global_position,main.world.parleying,main.hud.dialogue.visible])
			return false
	return true

func start_case(cls:String,lang:String)->void:
	seed(int(OS.get_environment("TOLL_ROUTE_SEED")) if OS.has_environment("TOLL_ROUTE_SEED") else (123 if cls=="rogue" else 2084))
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang(lang)
	Game.set_setting("left_hand",lang=="en")
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.Ch2.st()["step"]="done"
	Game.state["gold"]=500
	Game.state["day_t"]=0.78 # explicit night fixture, existing stealth modifier
	main.player.invuln=99999.0 # architecture and route isolation, not combat survival

func accept()->bool:
	main.goto_map("village",Vector2(313,246))
	await frames(15)
	var merchant:Node=main.player.near_npc
	var ok:bool=is_instance_valid(merchant) and merchant.get_meta("id","")=="merchant"
	if ok:
		ok=await tap_native("talk")
	if ok:
		# Inspect the live modal opened by the native Talk action, not merely the translation table.
		var expected:String=Game.t("Use Sneak and follow tall grass along the fence. Night helps, but getting too close to a patrol will expose you.","پنهان‌روی را فعال کن و از میان علف‌های بلند کنار حصار برو. شب کمک می‌کند، اما اگر زیادی به گشتی‌ها نزدیک شوی، لو می‌روی.")
		var advice:String=str(main.hud.dialogue.lines.back()) if not main.hud.dialogue.lines.is_empty() else ""
		check("merchant_live_stealth_advice_"+Game.lang,main.hud.dialogue.visible and advice.contains(expected) and Game.Toll.line("t_after2")==expected and not advice.contains("torchlight") and not advice.contains("مشعل"),advice)
		await finish_dialogue()
	main.hud.shop.close()
	return ok and Game.toll_st()=="active"

func settle(label:String,reward:int)->void:
	var purse:int=int(Game.state["gold"])
	var how:String=str(Game.toll()["how"])
	main.goto_map("village",Vector2(313,246))
	await frames(12)
	check("report_actual_merchant_"+label,await talk_named("merchant") and Game.toll_st()=="done" and int(Game.state["gold"])==purse+reward and Game.toll()["how"]==how)
	main.hud.shop.close()
	check("settlement_saved_"+label,Game.load_game() and Game.toll_st()=="done" and int(Game.state["gold"])==purse+reward)
	await talk_named("merchant")
	main.hud.shop.close()
	check("no_duplicate_payout_"+label,int(Game.state["gold"])==purse+reward)
	check("settled_camp_reentry_"+label,await enter_camp())
	if main.world.key=="camp":
		await frames(12)
		scene_check("done_"+label,false,not bool(Game.toll().get("ledger",false)))
		check("settled_camp_no_active_bandits_"+label,main.world.camp_foes().is_empty())

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	get_tree().root.size=Vector2i(1280,576)
	Game.new_game("rogue");Game.Tut.skip()
	main.start_world();await frames(10)
	Game.set_setting("sound",false);Game.set_setting("music",false);Game.set_setting("fx",0)
	authored_audit()
	await ghost_case()
	await reset_session()
	await parley_case("pay")
	await reset_session()
	await parley_case("fight")
	await reset_session()
	await legacy_case()
	await reset_session()
	start_case("rogue","fa")
	check("native_prequest_camp_gate",await enter_camp())
	scene_check("prequest",false,true)
	printerr("TOLL_SCENE_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func reset_session()->void:
	main._quit_to_title()
	await frames(12)
	main._on_start("warrior",false)
	await frames(12)

func ghost_case()->void:
	start_case("rogue","fa")
	check("ghost_actual_accept",await accept())
	check("ghost_native_camp_entry",await enter_camp())
	if main.world.key!="camp":return
	var c:Node=scene_check("ghost_active",true,true)
	var captain:Node=main.world.varga()
	var post:Vector2=captain.global_position
	check("ghost_actual_sneak_touch",await tap_native("sneak") and main.player.sneaking and Game.phase()==3)
	if not await camp_route([Vector2(100,475),Vector2(195,475),Vector2(195,290),Vector2(205,282)],"ghost_west_grass"):return
	check("ghost_actual_unnoticed_cover",main.player.sneaking and main.world.in_grass(main.player.global_position) and not main.world.camp_noticed and Game.toll_st()=="active")
	check("ghost_captain_keeps_post",captain.global_position.distance_to(post)<1.0 and not captain.engaged and captain.moves.is_empty(),[post,captain.global_position])
	var box:Node=npc_id("strongbox")
	check("ghost_actual_box_touch",await talk_named("strongbox") and Game.toll_st()=="box" and Game.toll()["how"]=="ghost")
	await frames(4)
	check("ghost_removed_exact_box_scene",not is_instance_valid(box) and npc_id("strongbox")==null and npc_id("ledger")!=null)
	scene_check("ghost_box",false,true)
	check("ghost_disk_state",Game.load_game() and Game.toll()["how"]=="ghost" and Game.toll_st()=="box")
	if not await camp_route([Vector2(195,290),Vector2(195,475),Vector2(100,475),Vector2(100,75)],"ghost_return_grass"):return
	check("ghost_return_remains_unseen",not main.world.camp_noticed and captain.global_position.distance_to(post)<1.0 and not captain.engaged and captain.moves.is_empty(),[post,captain.global_position])
	check("ghost_actual_camp_return",await cross_exit(Vector2.UP,"forest") and not is_instance_valid(c))
	await settle("ghost",150)

func walk_to_parley()->bool:
	for target in [Vector2(420,75),Vector2(600,80),Vector2(600,210)]:
		for i in 350:
			if main.world.parleying or main.hud.dialogue.visible:
				main.player.joy=Vector2.ZERO
				return main.world.parleying
			var d:Vector2=target-main.player.global_position
			if d.length()<5.0:break
			main.player.joy=d.normalized()
			await frames(1)
	main.player.joy=Vector2.ZERO
	return main.world.parleying

func parley_case(how:String)->void:
	start_case("warrior","en")
	check(how+"_actual_accept",await accept())
	check(how+"_actual_camp_gate",await enter_camp())
	if main.world.key!="camp":return
	var old:Node=scene_check(how+"_active",true,true)
	var starts: Array=[0]
	main.world.parley_started.connect(func():starts[0]+=1)
	check(how+"_actual_enemy_notice_parley",await walk_to_parley() and main.world.camp_foes().all(func(e):return e.parley) and starts[0]==1)
	await finish_dialogue()
	check(how+"_native_parley_options",main.hud.dialogue.choosing())
	if not main.hud.dialogue.choosing():return
	var index: int=-1
	for i in main._parley_opts.size():
		if main._parley_opts[i]["id"]==how:index=i
	check(how+"_native_choice",await press_choice(index))
	await finish_dialogue();await frames(6)
	if how=="pay":
		check("paid_truce_and_gold",main.world.truce and Game.toll()["how"]=="pay" and int(Game.state["gold"])==300 and main.world.camp_foes().all(func(e):return e.parley))
	else:
		check("fighting_persistent_flag",bool(Game.toll().get("fight_started",false)) and not main.world.truce and not main.world.parleying and main.world.camp_foes().all(func(e):return e.rally and not e.parley))
	check(how+"_saved_branch",Game.load_game() and (Game.toll()["how"]=="pay" if how=="pay" else bool(Game.toll()["fight_started"])))
	# Rebuild camp through the actual forest gate; preserve old branch state.
	check(how+"_actual_reentry",await enter_camp())
	if main.world.key!="camp":return
	scene_check(how+"_restored",true,true)
	check(how+"_old_controller_freed",not is_instance_valid(old))
	if how=="pay":
		check("paid_truce_restored",main.world.truce and main.world.camp_foes().size()==8 and main.world.camp_foes().all(func(e):return e.parley and not e.alert))
		if not await camp_route([Vector2(600,80),Vector2(600,335),Vector2(900,330)],"pay_ledger"):return
		var led:Node=npc_id("ledger")
		check("actual_ledger_touch",await talk_named("ledger") and bool(Game.toll().get("ledger",false)))
		await frames(4)
		check("ledger_freed_once",not is_instance_valid(led) and npc_id("ledger")==null)
		scene_check("pay_ledger_removed",true,false)
		if not await camp_route([Vector2(600,335),Vector2(251,315)],"pay_box"):return
	else:
		check("fight_hostility_restored_without_parley",not main.world.parleying and main.world.camp_foes().all(func(e):return e.alert and e.rally and not e.parley))
		var boss:Node=main.world.varga()
		if not is_instance_valid(boss):check("fight_captain_exists",false);return
		boss.hp=1.0;boss.hurt(500.0,false,Vector2.RIGHT)
		await frames(100)
		check("fight_actual_death_callback",Game.toll()["how"]=="fight" and main.world.camp_foes().is_empty())
		if not await camp_route([Vector2(100,475),Vector2(215,475),Vector2(210,305)],"fight_box"):return
	var box:Node=npc_id("strongbox")
	check(how+"_actual_box_touch",await talk_named("strongbox") and Game.toll_st()=="box" and Game.toll()["how"]==how)
	await frames(4)
	check(how+"_box_freed_once",not is_instance_valid(box) and npc_id("strongbox")==null)
	scene_check(how+"_box_state",false,how!="pay")
	check(how+"_box_saved",Game.load_game() and Game.toll_st()=="box" and Game.toll()["how"]==how)
	await settle(how,300 if how=="pay" else 100)

func legacy_case()->void:
	start_case("paladin","fa")
	Game.state["defeated"]={}
	Game.state["toll"]={"st":"active","how":"oath","truce":false,"fight_started":false,"ledger":true,"charm":true}
	var purse:int=int(Game.state["gold"])
	var potions:int=int(Game.state["potions"])
	check("write_legacy_toll_state",Game.try_save_game())
	check("legacy_migration_only_truce_not_rewards",Game.load_game() and Game.toll()["truce"]==true and int(Game.state["gold"])==purse and int(Game.state["potions"])==potions)
	check("legacy_actual_camp_gate",await enter_camp())
	scene_check("legacy_oath_active",true,false)
	check("legacy_actual_controller_truce",main.world.truce and main.world.camp_foes().size()==8 and main.world.camp_foes().all(func(e):return e.parley))
