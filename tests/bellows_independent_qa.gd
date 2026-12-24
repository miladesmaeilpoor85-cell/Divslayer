extends "res://tests/caravan_cargo_independent_qa.gd"
## Real native simulated touch/joystick; fixture seeds earlier story completion,
## isolates normal roamers, and checks each valve/console interaction physically.
## Use an empty disposable XDG profile. No direct mutation of puzzle heat.
const FORGE:="emberforge"
const A:="bellows_a"
const B:="bellows_b"
const C:="bellows_c"
const CONSOLE:="bellows_console"
const FEET:={A:Vector2(480,800),B:Vector2(620,800),C:Vector2(760,800),CONSOLE:Vector2(660,690)}

func heat()->Array:
	return Array(Game.call("bellows_heat")).duplicate()

func claimed_bellows()->bool:
	return bool(Game.call("bellows_claimed"))

func solved_bellows()->bool:
	return bool(Game.call("bellows_solved"))

func obsidian()->int:
	return int(Game.state.get("obsidian",0))

func state_before()->Array:
	return [Game.q(1),Game.q(2),Game.q(3),Game.brann(),Game.state.get("defeated",{}).duplicate(true),Game.shrines_done(),int(Game.state.get("gold",0)),int(Game.state.get("xp",0))]

func freeze_roamers()->void:
	# Isolate machinery interactions from unrelated respawning map fights.
	# The true authored boss population is checked separately before clearing.
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world:
			n.queue_free()
	await frames(6)

func establish(cls:String,brann_status:String,defeated:Dictionary)->void:
	Game.new_game(cls)
	Game.Tut.skip();main.player.revive()
	Game.set_q(1,"done");Game.set_q(2,"done");Game.set_q(3,"active")
	Game.state["brann"]=brann_status
	Game.state["defeated"]=defeated.duplicate(true)
	Game.state["obsidian"]=9
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(1280,576)
	main.goto_map(FORGE,Vector2(620,800))
	await frames(45)

func approach(id:String,label:String)->bool:
	# Enter the middle aisle below the crates and above the southern vent.
	# Console y690 is accessed from the central aisle, avoiding floor loot.
	if not await walk_to(Vector2(620,800),FORGE,1000):
		check(label+"_center_walk",false,main.player.global_position);return false
	if id==CONSOLE:
		if not await walk_to(Vector2(660,800),FORGE,400):
			check(label+"_console_aisle",false);return false
	var ok:=await walk_to(FEET[id],FORGE,800)
	var n:Node=main.player.near_npc
	check(label+"_physical_marker",ok and is_instance_valid(n) and n.get_meta("point_id","")==id and n.global_position.distance_to(FEET[id])<2 and n.scene_file_path.begins_with("res://scenes/stages/bellows/"),[id,main.player.global_position,n.scene_file_path if is_instance_valid(n) else "missing"])
	return ok and is_instance_valid(n) and n.get_meta("point_id","")==id

func expect_heat(tag:String,want:Array)->void:
	var h:=heat()
	var total:=0
	var bounded:=h.size()==3
	for x in h:
		total+=int(x);bounded=bounded and int(x)>=0 and int(x)<=4
	check(tag+"_heat",h==want and bounded and total==6,[h,want,total])
	var r:Node=main.world.get("bellows")
	if is_instance_valid(r) and r.visible:
		var names: Array=["الف","ب","پ"] if Game.lang=="fa" else ["A","B","C"]
		var ok:bool=r.scene_file_path=="res://scenes/stages/controllers/emberforge_bellows.tscn" and r.get_parent()==main.world and r._labels.size()==3
		var visible_count:=0
		var touch_blocks:Array[Rect2]=main.hud.pad.clue_label_blockers()
		var safe:=get_viewport().get_visible_rect().grow(-4.0)
		for i in 3:
			var label:Label=r._labels[i]
			ok=ok and label.text==("%s  %s/۴" if Game.lang=="fa" else "%s  %s/4") % [names[i],Game.num(want[i])]
			if label.is_visible_in_tree():
				visible_count+=1
				var screen_rect:Rect2=label.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,label.size)
				ok=ok and safe.encloses(screen_rect)
				for block in touch_blocks:ok=ok and not block.intersects(screen_rect)
		check(tag+"_localized_safe_quantities",ok and (visible_count>0 or main.player.global_position.distance_to(FEET[CONSOLE])<30),[r._labels[0].text,r._labels[1].text,r._labels[2].text,visible_count])
		if main.player.global_position.distance_to(FEET[CONSOLE])<30:
			var expected:String=Game.t("A%d B%d C%d | aim 2" % [want[0],want[1],want[2]], "الف %s ب %s پ %s | هدف ۲" % [Game.num(want[0]),Game.num(want[1]),Game.num(want[2])])
			if solved_bellows():expected=Game.t("2 / 2 / 2 | claim", "۲ / ۲ / ۲ | پاداش")
			if claimed_bellows():expected=Game.t("2 / 2 / 2 | settled", "۲ / ۲ / ۲ | تکمیل شد")
			var crect:Rect2=r._console.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,r._console.size)
			var blocks:=touch_blocks.filter(func(b):return b.intersects(crect))
			check(tag+"_compact_console_readout",r._console.text==expected and r._console.is_visible_in_tree() and blocks.is_empty() and safe.encloses(crect),[r._console.text,expected,r._console.visible,crect,blocks,safe])

func tap_valve(id:String)->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("point_id","")!=id:return false
	var pad:Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var events:Array=[]
	var trace:=func(target:Node):events.append(target.get_meta("point_id",""))
	main.player.interact.connect(trace)
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=5;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	main.player.interact.disconnect(trace)
	var nonmodal:bool=not main.hud.dialogue.visible and not get_tree().paused
	if not nonmodal:await finish_dialogue()
	return events==[id] and nonmodal

func operation(id:String,want:Array,label:String)->bool:
	if not await approach(id,label):return false
	var before_obs:=obsidian()
	var ok:=await tap_valve(id)
	check(label+"_native_talk",ok)
	expect_heat(label,want)
	check(label+"_no_early_reward",obsidian()==before_obs,[obsidian(),before_obs])
	return ok and heat()==want

func real_roundtrip(label:String)->bool:
	for pos:Vector2 in [Vector2(620,800),Vector2(550,800),Vector2(550,550),Vector2(80,550)]:
		if not await walk_to(pos,FORGE,1200):
			check(label+"_return_route",false,[pos,main.player.global_position]);return false
	printerr("ROUTE_HP before exit ",label," ",Game.hp)
	var exited:=await cross_exit(Vector2.LEFT,"peaks")
	printerr("ROUTE_HP after exit ",label," ",Game.hp)
	check(label+"_real_west_exit",exited and main.player.global_position.distance_to(Vector2(935,854))<3,[main.world.key,main.player.global_position])
	if not exited:return false
	await freeze_roamers()
	# The Forge is an interior door: walk to the authored target, then use
	# the real contextual Enter control. Merely overlapping it must not travel.
	var gate:Node2D=main.world.forge_entrance
	var near_gate:=false
	if is_instance_valid(gate):
		near_gate=await walk_to(gate.global_position,"peaks",200)
		await frames(6)
	var pad:Control=main.hud.pad
	var button:Dictionary=pad.buttons().get("talk",{})
	check(label+"_real_contextual_peaks_gate",near_gate and main.world.key=="peaks" and not main.switching and main.player.near_npc==gate and button.get("label","")==Game.t("Enter","ورود"))
	if not near_gate or main.world.key!="peaks" or main.player.near_npc!=gate or button.is_empty():return false
	var touched:Array=[]
	var observe:=func(n:Node):touched.append(n.get_meta("id",""))
	main.player.interact.connect(observe)
	var point:Vector2=pad.get_global_transform_with_canvas()*button["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=5;ev.position=point;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	main.player.interact.disconnect(observe)
	await frames(60)
	var entered:bool=main.world.key==FORGE and touched==["forge_entrance"]
	printerr("ROUTE_HP after enter ",label," ",Game.hp)
	check(label+"_real_peaks_gate",entered and main.player.global_position.distance_to(Vector2(43,534))<3,[main.world.key,main.player.global_position])
	if not entered:return false
	await freeze_roamers()
	for pos:Vector2 in [Vector2(80,550),Vector2(550,550),Vector2(550,800),Vector2(620,800)]:
		if not await walk_to(pos,FORGE,1200):
			check(label+"_reentry_route",false,[pos,main.player.global_position]);return false
	printerr("ROUTE_HP end ",label," ",Game.hp)
	return true

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1)
	# Gate negative cases: both bosses and completed turn-in required.
	var both:={"boss":true,"boss2":true,"anvilward":true,"ignarok":true}
	await establish("warrior","anvil",{"boss":true,"boss2":true})
	var live:=0
	for n in get_tree().get_nodes_in_group("bosses"):
		if n.world==main.world and n.type=="anvilward" and not n.dead:live+=1
	check("old_anvilward_live",live==1,live)
	check("before_boss_locked",not Game.quest_point_available(FORGE,A) and not Game.quest_point_available(FORGE,CONSOLE) and Game.quest_point_interact(FORGE,A).is_empty())
	await establish("mage","ignarok_done",both)
	check("bosses_done_but_turnin_locked",not Game.quest_point_available(FORGE,A) and not Game.quest_point_available(FORGE,CONSOLE))
	await establish("rogue","done",{"boss":true,"boss2":true,"anvilward":true})
	check("done_state_without_both_bosses_locked",not Game.quest_point_available(FORGE,A) and not Game.quest_point_available(FORGE,CONSOLE))
	for cls in ["warrior","mage","rogue","paladin"]:
		await solve_test(cls,both)
	printerr("BELLOWS_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func solve_test(cls:String,both:Dictionary)->void:
	await establish(cls,"done",both)
	await freeze_roamers()
	var story:=state_before()
	var campaign_target:=Game.quest_target().duplicate(true)
	if cls=="warrior":
		# Inject encounter state only for the lock guard, not a fake battle.
		Game.fight={"type":"ignarok"}
		check("active_fight_blocks_machinery",not Game.quest_point_available(FORGE,A) and Game.quest_point_interact(FORGE,A).is_empty())
		Game.fight.clear()
		Game.rush={"i":0}
		check("rush_blocks_machinery",not Game.quest_point_available(FORGE,A) and Game.quest_point_interact(FORGE,A).is_empty())
		Game.rush.clear()
	var hp0:=Game.hp
	var obs0:=obsidian()
	check(cls+"_controller_and_map",main.world.scene_file_path=="res://scenes/maps/emberforge.tscn" and is_instance_valid(main.world.get("bellows")))
	expect_heat(cls+"_old_save_initial",[4,2,0])
	check(cls+"_not_solved_not_claimed",not solved_bellows() and not claimed_bellows())
	# Initial C is empty; it is reachable but incapable of altering state.
	if not await operation(C,[4,2,0],cls+"_empty_block"):return
	# The remote A is not a valid interaction from the C bank.
	Game.quest_point_interact(FORGE,A)
	expect_heat(cls+"_remote_transfer_denied",[4,2,0])
	if not await operation(B,[4,1,1],cls+"_fill_c_1"):return
	if not await operation(B,[4,0,2],cls+"_fill_c_2"):return
	if not await operation(C,[4,0,2],cls+"_capacity_block"):return
	if not await approach(CONSOLE,cls+"_reset"):return
	check(cls+"_reset_choice_visible",await open_talk(CONSOLE) and main.hud.dialogue.choosing())
	if not main.hud.dialogue.choosing():return
	check(cls+"_reset_cancelled_native_touch",await press_choice(1,true) and main.hud.dialogue.choosing())
	expect_heat(cls+"_cancel_keeps_heat",[4,0,2])
	check(cls+"_keep_native_choice",await press_choice(0) and not main.hud.dialogue.visible)
	await frames(12)
	expect_heat(cls+"_keep_current_heat",[4,0,2])
	check(cls+"_reset_reopen",await open_talk(CONSOLE) and main.hud.dialogue.choosing())
	check(cls+"_explicit_reset_native_choice",await press_choice(1) and not main.hud.dialogue.visible)
	await frames(12)
	expect_heat(cls+"_reset",[4,2,0])
	# Actual failed primary checkpoint must roll back a legal transfer.
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	if cls=="warrior":
		if not await approach(A,cls+"_fault_transfer"):return
		check(cls+"_block_transfer_save",DirAccess.make_dir_absolute(tmp)==OK)
		check(cls+"_failed_transfer_talk",await tap_valve(A))
		expect_heat(cls+"_failed_transfer_rollback",[4,2,0])
		check(cls+"_unblock_transfer_save",DirAccess.remove_absolute(tmp)==OK)
	if not await operation(A,[3,3,0],cls+"_solution_1"):return
	if not await operation(B,[3,2,1],cls+"_solution_2"):return
	if cls=="mage":
		printerr("ROUTE_HP before partial load ",Game.hp)
		check(cls+"_before_restore_local_hp",Game.hp==hp0)
		check(cls+"_partial_disk_load",Game.load_game())
		printerr("ROUTE_HP after partial load ",Game.hp)
		main.goto_map(FORGE,Vector2(620,800));await freeze_roamers();await frames(45)
		printerr("ROUTE_HP after return to map ",Game.hp)
		check(cls+"_restored_local_hp",Game.hp==hp0)
		expect_heat(cls+"_partial_reentry",[3,2,1])
		if not await real_roundtrip(cls+"_partial"):return
		check(cls+"_after_route_hp",Game.hp==hp0)
		expect_heat(cls+"_partial_physical_return",[3,2,1])
	if not await operation(A,[2,3,1],cls+"_solution_3"):return
	if not await operation(B,[2,2,2],cls+"_solution_4"):return
	check(cls+"_balanced_not_claimed",solved_bellows() and not claimed_bellows() and obsidian()==obs0)
	Game.quest_point_interact(FORGE,CONSOLE)
	check(cls+"_distant_claim_denied",not claimed_bellows() and obsidian()==obs0)
	if not await approach(CONSOLE,cls+"_settle"):return
	if cls=="warrior":
		check(cls+"_block_reward_save",DirAccess.make_dir_absolute(tmp)==OK)
		check(cls+"_failed_reward_talk",await read(CONSOLE) and not claimed_bellows() and solved_bellows() and obsidian()==obs0)
		check(cls+"_unblock_reward_save",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_actual_reward_once",await read(CONSOLE) and claimed_bellows() and obsidian()==obs0+2,[obsidian(),obs0])
	await frames(12)
	expect_heat(cls+"_claimed_console_readout",[2,2,2])
	Game.quest_point_interact(FORGE,CONSOLE)
	check(cls+"_no_repeat_reward",obsidian()==obs0+2)
	check(cls+"_original_quest_unchanged",state_before()==story and Game.quest_target()==campaign_target and Game.hp==hp0 and not main.player.dead,[state_before(),story,Game.hp,hp0])
	check(cls+"_disk_load",Game.load_game())
	main.goto_map(FORGE,Vector2(620,800));await freeze_roamers();await frames(45)
	expect_heat(cls+"_reopened_balanced",[2,2,2])
	check(cls+"_durable_claim_no_reward_again",claimed_bellows() and obsidian()==obs0+2)
	Game.quest_point_interact(FORGE,CONSOLE)
	check(cls+"_durable_repeat_denied",obsidian()==obs0+2)

	if cls=="paladin":
		if not await real_roundtrip(cls+"_claimed"):return
		expect_heat(cls+"_claimed_after_physical_return",[2,2,2])
		check(cls+"_physical_return_no_replay",claimed_bellows() and obsidian()==obs0+2)
