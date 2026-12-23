extends "res://tests/forest_glen_route_test.gd"
## Native Godot physical movement, contextual mobile Talk, and real choice controls.
## Run only under a disposable XDG user profile; save failure tests create an
## empty directory at user://save.json.tmp and remove only that directory.
const MARKET := "zabol_caravanserai"

func fund()->Dictionary:
	return Game.state.get("caravan_fund",{})

func choice()->String:
	return str(fund().get("choice",""))

func claimed()->bool:
	return bool(fund().get("claimed",false))

func heard()->Array:
	return fund().get("heard",[])

func visible_props()->Dictionary:
	var counts:Dictionary={"provisions":0,"contract":0}
	var locations:Dictionary={Vector2(300,800):"provisions",Vector2(380,800):"provisions",Vector2(1120,790):"contract",Vector2(1200,790):"contract"}
	for node in get_tree().get_nodes_in_group("caravan_consequence"):
		if node is Sprite2D and node.get_parent()==main.world.ysort and node.texture!=null and node.is_visible_in_tree() and locations.has(node.position) and node.get_meta("caravanChoice","")==locations[node.position]:
			var tag:String=locations[node.position]
			counts[tag]+=1
	return counts

func walk(points:Array,label:String)->bool:
	for pos in points:
		if not await walk_to(pos,MARKET,900):
			check(label+str(pos),false,main.player.global_position)
			return false
	return true

func open_talk(id:String)->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("point_id","")!=id:return false
	var pad:Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=5
		ev.position=pos
		ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	return main.hud.dialogue.visible

func read(id:String)->bool:
	var opened:=await open_talk(id)
	if opened:await finish_dialogue()
	return opened

func press_choice(index:int,cancel_touch:=false)->bool:
	var d:Control=main.hud.dialogue
	if not d.choosing() or index<0 or index>=d._choice_box.get_child_count():return false
	var b:Button=d._choice_box.get_child(index)
	if b.disabled:return false
	d._choice_scroll.ensure_control_visible(b)
	await get_tree().process_frame
	await get_tree().process_frame
	OS.delay_msec(maxi(0,int(d._block_until)-Time.get_ticks_msec()+2))
	var p:Vector2=get_tree().root.get_final_transform()*(b.get_global_transform_with_canvas()*(b.size/2.0))
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=3
		ev.position=p
		ev.pressed=down
		ev.canceled=cancel_touch and not down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func enter()->bool:
	main.goto_map("village",Vector2(740,575))
	await frames(45)
	return await cross_exit(Vector2.DOWN,MARKET)

func leave(label:String)->bool:
	var exited:=await cross_exit(Vector2.UP,"village")
	check(label,exited and main.player.global_position.distance_to(Vector2(740,575))<2,[main.world.key,main.player.global_position])
	return exited

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.set_setting("ui",1)
	for cls in ["warrior","mage","rogue","paladin"]:
		await scenario(cls)
	printerr("CARAVAN_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func scenario(cls:String)->void:
	seed(23318)
	var branch: String="provisions" if cls in ["warrior","rogue"] else "contract"
	var option:int=0 if branch=="provisions" else 1
	var reverse:bool=cls in ["rogue","paladin"]
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(854,400) if cls in ["warrior","paladin"] else Vector2i(1280,576)
	Game.elder_lines()
	var q1before:String=Game.quest_step("q1")
	var quest_before:String=Game.q(1)
	var gold:int=int(Game.state.get("gold",0))
	var potions:int=int(Game.state.get("potions",0))
	var hp:float=Game.hp
	check("real_entry_"+cls,await enter() and main.player.global_position.distance_to(Vector2(740,95))<2 and main.world.size==Vector2(1500,1100),[main.world.key,main.player.global_position])
	if main.world.key!=MARKET:return
	var signal_count:int=Game.stats_changed.get_connections().size()
	check("initial_outcome_art_hidden_"+cls,visible_props()=={"provisions":0,"contract":0},visible_props())
	check("noncombat_"+cls,main.world.stats["enemies"]==0 and Game.fight.is_empty() and Game.quest_step("q1")==q1before)
	check("initial_locked_"+cls,choice()=="" and not claimed() and heard().is_empty() and not Game.quest_point_available(MARKET,"caravan_steward") and not Game.quest_point_available(MARKET,"caravan_provisions") and not Game.quest_point_available(MARKET,"caravan_contract"))
	# Physically find the two viewpoints, reversing order in two classes.
	var first:String="porter" if reverse else "merchant"
	var second:String="merchant" if reverse else "porter"
	var fpos:=Vector2(1160,395) if reverse else Vector2(340,395)
	var spos:=Vector2(340,395) if reverse else Vector2(1160,395)
	if not await walk([Vector2(740,395),fpos],"first_route_"+cls):return
	check("first_read_"+cls,await read("caravan_"+first) and heard().has(first) and heard().size()==1)
	check("one_viewpoint_not_enough_"+cls,not Game.quest_point_available(MARKET,"caravan_steward") and choice()=="" and int(Game.state["gold"])==gold and int(Game.state["potions"])==potions)
	if Game.quest_point_available(MARKET,"caravan_"+first):
		await read("caravan_"+first)
	check("repeat_viewpoint_not_counted_"+cls,heard().size()==1)
	if not await walk([spos],"second_route_"+cls):return
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		check("block_perspective_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_perspective_rollback",await read("caravan_"+second) and heard().size()==1 and not heard().has(second))
		check("unblock_perspective_save",DirAccess.remove_absolute(tmp)==OK)
	check("second_read_"+cls,await read("caravan_"+second) and heard().has(second) and heard().size()==2 and Game.quest_point_available(MARKET,"caravan_steward"))
	# Walk around the basin, then approach the steward from south.
	var lane:float=650.0 if reverse else 850.0
	if not await walk([Vector2(lane,395),Vector2(lane,580),Vector2(750,580)],"steward_route_"+cls):return
	check("real_three_choices_"+cls,await open_talk("caravan_steward") and main.hud.dialogue.choosing() and main.hud.dialogue._choice_box.get_child_count()==3)
	if not main.hud.dialogue.choosing():return
	check("native_cancelled_touch_no_commit_"+cls,await press_choice(option,true) and choice()=="" and not claimed())
	if not main.hud.dialogue.choosing(): return
	check("explicit_leave_no_commit_"+cls,await press_choice(2) and choice()=="" and not claimed() and int(Game.state["gold"])==gold and int(Game.state["potions"])==potions)
	await finish_dialogue()
	check("reopen_steward_"+cls,await open_talk("caravan_steward") and main.hud.dialogue.choosing())
	if cls=="warrior":
		check("block_choice_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_choice_rollback",await press_choice(option) and choice()=="" and not claimed())
		await finish_dialogue()
		check("unblock_choice_save",DirAccess.remove_absolute(tmp)==OK)
		check("choice_retry_dialogue",await open_talk("caravan_steward") and main.hud.dialogue.choosing())
	check("selected_choice_"+cls,await press_choice(option) and choice()==branch and not claimed())
	await finish_dialogue()
	check("chosen_art_visible_immediately_"+cls,int(visible_props().get(branch,0))==2 and int(visible_props().get("contract" if option==0 else "provisions",0))==0,visible_props())
	check("no_reward_until_site_"+cls,int(Game.state["gold"])==gold and int(Game.state["potions"])==potions and Game.quest_point_available(MARKET,"caravan_"+branch) and not Game.quest_point_available(MARKET,"caravan_"+("contract" if option==0 else "provisions")))
	if cls=="warrior":
		if not await walk([Vector2(650,580),Vector2(650,395),Vector2(740,395),Vector2(740,95)],"pending_leave_route"):return
		if not await leave("pending_real_leave"):return
		check("pending_game_load",Game.load_game() and choice()==branch and not claimed() and heard().size()==2)
		check("pending_real_reenter",await enter() and choice()==branch and not claimed())
		check("pending_reentry_no_signal_leak",Game.stats_changed.get_connections().size()==signal_count,[signal_count,Game.stats_changed.get_connections().size()])
		if not await walk([Vector2(740,395),Vector2(650,395),Vector2(650,580),Vector2(750,580)],"pending_steward_return"):return
	# Physically approach the opposite site before the chosen one.
	var wrong:=Vector2(1160,830) if option==0 else Vector2(340,830)
	var right:=Vector2(340,830) if option==0 else Vector2(1160,830)
	if not await walk([Vector2(wrong.x,580),wrong],"wrong_site_route_"+cls):return
	check("wrong_site_no_reward_"+cls,Game.quest_point_interact(MARKET,"caravan_"+("contract" if option==0 else "provisions")).is_empty() and not claimed() and int(Game.state["gold"])==gold and int(Game.state["potions"])==potions)
	if not await walk([Vector2(wrong.x,580),Vector2(right.x,580),right],"right_site_route_"+cls):return
	if cls=="warrior":
		check("block_claim_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_claim_rollback",await read("caravan_"+branch) and not claimed() and choice()==branch and int(Game.state["gold"])==gold and int(Game.state["potions"])==potions)
		check("unblock_claim_save",DirAccess.remove_absolute(tmp)==OK)
	check("real_site_reward_"+cls,await read("caravan_"+branch) and claimed() and choice()==branch and int(Game.state["gold"])==gold+(20 if option==1 else 0) and int(Game.state["potions"])==potions+(3 if option==0 else 0))
	check("repeat_reward_denied_"+cls,Game.quest_point_interact(MARKET,"caravan_"+branch).is_empty() and int(Game.state["gold"])==gold+(20 if option==1 else 0) and int(Game.state["potions"])==potions+(3 if option==0 else 0))
	check("only_chosen_art_visible_"+cls,int(visible_props().get(branch,0))==2 and int(visible_props().get("contract" if option==0 else "provisions",0))==0,visible_props())
	check("q1_and_hp_untouched_"+cls,Game.quest_step("q1")==q1before and Game.q(1)==quest_before and Game.hp==hp and Game.fight.is_empty())
	if not await walk([Vector2(right.x,580),Vector2(650,580),Vector2(650,395),Vector2(740,395),Vector2(740,95)],"complete_leave_route_"+cls):return
	if not await leave("complete_real_leave_"+cls):return
	check("complete_game_load_"+cls,Game.load_game() and claimed() and choice()==branch and heard().size()==2 and int(Game.state["gold"])==gold+(20 if option==1 else 0) and int(Game.state["potions"])==potions+(3 if option==0 else 0))
	check("complete_reentry_"+cls,await enter() and claimed() and choice()==branch and not Game.quest_point_available(MARKET,"caravan_"+branch))
	check("complete_reentry_no_signal_leak_"+cls,Game.stats_changed.get_connections().size()==signal_count,[signal_count,Game.stats_changed.get_connections().size()])
	if main.world.key==MARKET:check("chosen_art_persists_"+cls,int(visible_props().get(branch,0))==2 and int(visible_props().get("contract" if option==0 else "provisions",0))==0,visible_props())
