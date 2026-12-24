extends "res://tests/caravan_relay_test.gd"
## Native optional furnace circuit. Actual touch movement, contextual Talk,
## live meters, explicit console choice and durable one-time payout.
const FORGE := "emberforge"
const POINTS := [Vector2(480,800),Vector2(620,800),Vector2(760,800)]
const CONSOLE := Vector2(660,690)
const IDS := ["bellows_a","bellows_b","bellows_c"]

func heat_is(expected: Array) -> bool:
	return Game.bellows_heat()==expected

func walk_bellows(points: Array, tag: String) -> bool:
	for p in points:
		if not await touch_move(p):
			check("route_blocked_"+tag,false,[p,main.player.global_position])
			return false
	return true

func tap_valve(i: int) -> bool:
	var n: Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("point_id","")!=IDS[i]:
		return false
	var pad: Control=main.hud.pad
	if not pad.buttons().has("talk"):
		return false
	var pos: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8
		ev.position=pos
		ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	return not main.hud.dialogue.visible and not get_tree().paused

func turn(i: int, expected: Array, tag: String) -> bool:
	if not await walk_bellows([POINTS[i]],tag):
		return false
	var meter: Label=main.world.bellows._labels[i]
	var actual_label:=meter.is_visible_in_tree()
	var ok:=await tap_valve(i) and heat_is(expected) and actual_label
	check("actual_turn_"+tag,ok,Game.bellows_heat())
	return ok

func pure_matrix() -> void:
	var total:=0
	for a in 5:
		for b in 5:
			for c in 5:
				if a+b+c!=6:continue
				total+=1
				var raw: Array=[a,b,c]
				for i in 3:
					var expected:=raw.duplicate()
					var j: int=(i+1)%3
					if raw[i]>0 and raw[j]<4:
						expected[i]-=1
						expected[j]+=1
					var actual:=Game.bellows_step(raw,i)
					check("pure_"+str(a)+str(b)+str(c)+"_"+str(i),actual==expected and Game.bellows_valid_heat(actual) and raw==[a,b,c])
	check("nineteen_legal_states",total==19)
	check("invalid_heat_formats",not Game.bellows_valid_heat(null) and not Game.bellows_valid_heat([1.5,2.5,2]) and not Game.bellows_valid_heat([5,1,0]) and not Game.bellows_valid_heat([true,3,2]) and not Game.bellows_valid_heat([4,2]))
	check("json_numeric_heat_valid",Game.bellows_valid_heat([4.0,2.0,0.0]))

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(1280,576)
	pure_matrix()
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	await gate_cases()
	for cls in ["warrior","mage","rogue","paladin"]:
		await native_case(cls)
	check("last_profile_claimed",Game.bellows_claimed())
	Game.start_ng()
	check("ng_retains_one_time_claim_and_closes_gate",Game.bellows_claimed() and not Game.bellows_open())
	Game.new_game("warrior")
	check("new_hero_no_old_heat_or_claim",not Game.bellows_claimed() and heat_is([4,2,0]) and not Game.state.has("bellows_heat"))
	print("BELLOWS_RESULT "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func gate_cases() -> void:
	Game.state["brann"]="anvil"
	Game.state["defeated"]={}
	main.goto_map(FORGE,Vector2(43,534))
	await frames(6)
	check("actual_forge_locked_before_bosses",not Game.bellows_open() and not main.world.bellows.visible and not Game.quest_point_available(FORGE,"bellows_a"))
	Game.state["brann"]="done"
	Game.state["defeated"]={"anvilward":true}
	Game.stats_changed.emit()
	check("only_one_boss_not_enough",not Game.bellows_open() and not main.world.bellows.visible)
	Game.state["defeated"]["ignarok"]=true
	Game.state["brann"]="ignarok_done"
	Game.stats_changed.emit()
	check("both_bosses_but_unsettled_not_enough",not Game.bellows_open() and not main.world.bellows.visible)
	Game.state["brann"]="done"
	Game.fight={"type":"ignarok"}
	Game.stats_changed.emit()
	check("active_fight_blocks",not Game.bellows_open() and not main.world.bellows.visible)
	Game.fight={}
	Game.rehearsal=true
	check("rehearsal_blocks",not Game.bellows_open())
	Game.rehearsal=false
	Game.rush={"i":0}
	check("rush_blocks",not Game.bellows_open())
	Game.rush={}
	# Source old quest states, not fabricated puzzle completion.
	Game.stats_changed.emit()
	check("gate_opens_when_all_conditions_true",Game.bellows_open() and main.world.bellows.visible and Game.quest_point_available(FORGE,"bellows_a"))

func native_case(cls: String) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	Game.state["brann"]="done"
	Game.state["defeated"]={"anvilward":true,"ignarok":true}
	Game.state["obsidian"]=8
	Game.state["map"]=FORGE
	Game.state["x"]=43.0
	Game.state["y"]=534.0
	check("legacy_missing_heat_"+cls,Game.try_save_game() and Game.load_game() and not Game.state.has("bellows_heat"))
	main._on_start("",true)
	await frames(12)
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and foe.world==main.world and not foe.is_in_group("bosses"):
			foe.queue_free() # isolate optional puzzle, not old roaming combat
	await frames(4)
	var target:=Game.quest_target().duplicate(true)
	var objective:=Game.objective()
	var hp0:=Game.hp
	var mana0:=Game.mp
	check("actual_scene_floor_and_heat_"+cls,main.world.key==FORGE and main.world.bellows.visible and main.world.bellows.get_node("Floor").is_visible_in_tree() and heat_is([4,2,0]))
	check("distant_direct_valve_denied_"+cls,Game.quest_point_interact(FORGE,"bellows_a").is_empty() and not Game.state.has("bellows_heat"))
	var geometry_ok:=true
	var geometry: Array=[]
	for i in 3:
		var meter: Label=main.world.bellows._labels[i]
		var point: Node=main.world.ysort.get_node_or_null("QuestPoint_"+IDS[i])
		var title: Label=point.get_node("NamePlate")
		geometry.append([meter.text,meter.get_global_rect(),title.get_global_rect(),title.visible,Game.num(Game.bellows_heat()[i])+"/"+Game.num(4)])
		geometry_ok=geometry_ok and (not meter.visible or not title.visible or not meter.get_global_rect().intersects(title.get_global_rect())) and not meter.get_global_rect().intersects(Rect2(POINTS[i]+Vector2(-31,9),Vector2(61,10))) and meter.text.ends_with(Game.num(Game.bellows_heat()[i])+"/"+Game.num(4))
	check("native_meter_nameplate_separation_"+cls,geometry_ok,geometry)
	if not await walk_bellows([Vector2(300,535),Vector2(400,610),Vector2(520,630),Vector2(520,780),POINTS[0]],cls):return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		var before:=Vector2(float(Game.state["x"]),float(Game.state["y"]))
		check("block_transfer_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_move_rollback",await tap_valve(0) and heat_is([4,2,0]) and not Game.state.has("bellows_heat") and before==Vector2(float(Game.state["x"]),float(Game.state["y"])))
		check("restore_transfer_save",DirAccess.remove_absolute(tmp)==OK)
	if not await turn(2,[4,2,0],cls+"_empty"):return
	if not await turn(0,[3,3,0],cls+"_first"):return
	if cls=="warrior":
		if not await walk_bellows([CONSOLE],cls):return
		check("console_keep_choice",await open_talk("bellows_console") and main.hud.dialogue.choosing() and await press_choice(0) and heat_is([3,3,0]))
		await frames(4)
		check("console_backup_readout_visible",main.world.bellows._console.is_visible_in_tree() and main.world.bellows._console.text.contains("A3 B3 C0"))
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_reset_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_reset_rollback",await open_talk("bellows_console") and await press_choice(1) and heat_is([3,3,0]))
		check("restore_reset_save",DirAccess.remove_absolute(tmp)==OK)
		check("explicit_reset",await open_talk("bellows_console") and await press_choice(1) and heat_is([4,2,0]))
		if not await turn(0,[3,3,0],cls+"_after_reset"):return
		# Save-and-continue must retain the actual moved heat and feet.
		main._quit_to_title()
		await frames(8)
		main._on_start("",true)
		await frames(15)
		for foe in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(foe) and foe.world==main.world:foe.queue_free()
		await frames(3)
		check("unsolved_continue_exact",main.world.key==FORGE and heat_is([3,3,0]) and main.player.global_position.distance_to(POINTS[0])<8.0)
	if cls=="mage":
		if not await walk_bellows([CONSOLE],cls):return
		check("console_keep_choice_fa",await open_talk("bellows_console") and await press_choice(0) and heat_is([3,3,0]))
		await frames(4)
		check("console_backup_readout_visible_fa",main.world.bellows._console.is_visible_in_tree() and main.world.bellows._console.text.contains("الف ۳ ب ۳ پ ۰"))
	if cls in ["warrior","rogue"]:
		if not await turn(0,[2,4,0],cls+"_second"):return
		if not await turn(0,[2,4,0],cls+"_full"):return
		if not await turn(1,[2,3,1],cls+"_third"):return
	else:
		if not await turn(1,[3,2,1],cls+"_second"):return
		if not await turn(0,[2,3,1],cls+"_third"):return
	if not await turn(1,[2,2,2],cls+"_balanced"):return
	check("valves_locked_and_console_available_"+cls,Game.bellows_solved() and not Game.bellows_claimed() and not Game.quest_point_available(FORGE,"bellows_a") and Game.quest_point_available(FORGE,"bellows_console") and int(Game.state["obsidian"])==8)
	if not await walk_bellows([CONSOLE],cls):return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_claim_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_claim_rollback",await read("bellows_console") and heat_is([2,2,2]) and not Game.bellows_claimed() and int(Game.state["obsidian"])==8)
		check("restore_claim_save",DirAccess.remove_absolute(tmp)==OK)
	check("actual_claim_once_"+cls,await read("bellows_console") and Game.bellows_claimed() and int(Game.state["obsidian"])==10 and Game.quest_point_interact(FORGE,"bellows_console").is_empty())
	check("puzzle_no_hp_mana_or_campaign_change_"+cls,Game.hp==hp0 and Game.mp>=mana0 and Game.quest_target()==target and Game.objective()==objective)
	main._quit_to_title()
	await frames(8)
	main._on_start("",true)
	await frames(14)
	check("claimed_continue_and_floor_visible_"+cls,main.world.key==FORGE and main.world.bellows.visible and heat_is([2,2,2]) and Game.bellows_claimed() and int(Game.state["obsidian"])==10 and not Game.quest_point_available(FORGE,"bellows_console"))
	var labels: Array=main.world.bellows._labels.duplicate()
	labels.append(main.world.bellows._console)
	var visible_safe:=true
	var visible_count:=0
	var blockers: Array[Rect2]=main.hud.pad.clue_label_blockers()
	var safe:=get_viewport().get_visible_rect().grow(-4.0)
	for l: Label in labels:
		if l.is_visible_in_tree():
			visible_count+=1
			var screen_rect: Rect2=l.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,l.size)
			visible_safe=visible_safe and safe.encloses(screen_rect) and blockers.all(func(blocker):return not blocker.intersects(screen_rect))
	check("claimed_no_questpoints_gauges_hud_safe_"+cls,main.world.stats["quest_points"]==0 and visible_safe and visible_count>0,[visible_count,main.world.stats["quest_points"]])
