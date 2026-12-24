extends "res://tests/wyrm_door_route_test.gd"
## Seed and reload a completed Chapter IV save, then use the real Sorush choice UI.

func run(m: Node) -> void:
	main = m
	var locale := "fa" if Game.has_arg("--fa") else "en"
	get_tree().root.size = Vector2i(1280,576)
	Game.new_game("warrior")
	Game.set_lang(locale)
	Game.Tut.skip()
	for k in ["music","sound","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	Game.state["level"] = 20
	Game.state["gold"] = 1095
	Game.state["weapon"] = 4
	Game.state["armor"] = 3
	Game.state["sigils"] = {"vit": 2}
	Game.state["forge"] = {"w": 3, "a": 2}
	Game.state["slots"] = ["icelance", "mend"]
	Game.state["talents"] = {"power_atk": 1}
	Game.state["potions"] = 7
	Game.state["mana_potions"] = 4
	Game.state["quest_progress"] = {"q1":{"step":"boss_ready","collections":{"forest_clues":["wagon","banner"]}}}
	Game.state["map"] = "sanctum"
	Game.state["x"] = 600.0
	Game.state["y"] = 535.0
	for q in [1,2,3]:
		Game.set_q(q,"done")
	Game.state["defeated"] = {"boss":true,"boss2":true,"matriarch":true,"ancientwyrm":true,"kondrow":true,"zahhak":true,"alborzwarden":true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.st()["scout_rescued"] = true
	Game.Ch4.set_step("done")
	check("old_completed_save_loads_with_chapter_and_gear_before_explicit_ngplus_" + locale, Game.load_game() and Game.Ch4.step() == "done"
		and Game.Ch4.st().get("scout_rescued") == true and Game.sigil("vit") == 2 and Game.forge_level("w") == 3)
	main.start_world()
	await frames(32)
	check("actual_keeper_is_nearby_" + locale, is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id") == "keeper", main.player.global_position)
	var talk: Dictionary = main.hud.pad.buttons().get("talk",{})
	if talk.is_empty():
		done()
		return
	var xf: Transform2D = main.hud.pad.get_global_transform_with_canvas()
	await at(xf * talk["pos"])
	var dialogue: Control = main.hud.dialogue
	# The offer and explicit confirmation are chosen by primary mouse through the viewport.
	check("real_keeper_offer_shows_new_game_plus_" + locale, dialogue.visible and dialogue.choosing() and dialogue._choice_box.get_child_count() == 3)
	if not dialogue.visible or not dialogue.choosing():
		done()
		return
	await slot(dialogue,1)
	check("real_irreversible_confirmation_is_visible_" + locale, dialogue.visible and dialogue.choosing()
		and dialogue._choice_box.get_child_count() == 2 and Game.ng() == 0)
	# Actual cancel must not alter either on-disk generation or the living hero.
	var before := _disk_pair()
	await slot(dialogue,1)
	await frames(8)
	check("actual_ng_cancel_retains_completed_checkpoint_"+locale,Game.ng()==0 and Game.Ch4.step()=="done" and main.world.key=="sanctum" and before==_disk_pair())
	if not await _reopen_ng():
		check("ngplus_reopen_after_cancel_"+locale,false)
		done()
		return
	# Simulate a full/unwritable temporary-save target without corrupting
	# either pre-existing generation. This is a private staged fixture only.
	var block_path:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	check("ngplus_fixture_blocks_checkpoint_tmp_"+locale,DirAccess.make_dir_absolute(block_path)==OK)
	var hp_before: float=Game.hp
	var mp_before: float=Game.mp
	var pos_before: Vector2=main.player.global_position
	var state_before: Dictionary=Game.state.duplicate(true)
	await slot(dialogue,0)
	await frames(65)
	check("ngplus_failed_save_keeps_live_old_campaign_"+locale,Game.ng()==0 and Game.Ch4.step()=="done" and main.world.key=="sanctum" and main.player.global_position.distance_to(pos_before)<1.0 and is_equal_approx(Game.hp,hp_before) and Game.mp>=mp_before and Game.mp<=mp_before+5.0,[Game.ng(),Game.Ch4.step(),main.world.key,hp_before,Game.hp,mp_before,Game.mp,pos_before,main.player.global_position])
	# Time/mana regenerate while the fade and toast run; retained data must
	# remain exact, including completed bosses and all nested progress.
	check("ngplus_failed_write_preserves_nested_old_progress_"+locale,["q1","q2","q3","c2","c3","c4","defeated","quest_progress","slots","talents","sigils","forge","gold"].all(func(k):return Game.state.get(k)==state_before.get(k)))
	check("ngplus_failed_write_keeps_both_old_disk_generations_"+locale,before==_disk_pair())
	check("ngplus_failed_write_no_achievement_"+locale,not Game.Ach.has("ng_start"))
	DirAccess.remove_absolute(block_path)
	if Game.ng()!=0 or main.world.key!="sanctum":
		done()
		return
	if not await _reopen_ng():
		check("ngplus_reopen_after_failed_write_"+locale,false)
		done()
		return
	await slot(dialogue,0)
	await frames(65)
	check("real_confirm_restarts_in_zabol_retaining_equipment_" + locale, Game.ng() == 1 and main.world.key == "village" and Game.q(1) == "not_started"
		and Game.state["gold"] == 1095 and Game.state["weapon"] == 4 and Game.state["armor"] == 3
		and Game.sigil("vit") == 2 and Game.forge_level("w") == 3 and Game.lvl() == 20 and Game.slots()==["icelance","mend"] and Game.talent("power_atk")==1 and Game.state["potions"]==7 and Game.state["mana_potions"]==4)
	var saved = Game.read_game_save(Game.SAVE_PATH)
	var previous_c4: Dictionary = saved["state"].get("c4",{}) if typeof(saved) == TYPE_DICTIONARY else {}
	check("new_game_plus_save_does_not_keep_completed_chapter_four_" + locale,
		not bool(previous_c4.get("scout_rescued",false)) and str(previous_c4.get("step","")) == "", previous_c4)
	check("fresh_new_campaign_save_reloads_without_any_lost_gear_" + locale, Game.load_game() and Game.ng() == 1 and Game.sigil("vit") == 2
		and Game.state["armor"] == 3 and Game.state["weapon"] == 4 and Game.state["gold"] == 1095 and Game.forge_level("w") == 3 and Game.slots()==["icelance","mend"] and Game.talent("power_atk")==1)
	check("fresh_replay_keeps_new_chapter_closed_before_chapter_three_" + locale, not Game.Ch4.path_open() and not Game.Ch4.open())
	check("ngplus_success_achievement_"+locale,Game.Ach.has("ng_start"))
	await first_replay_quest(locale)
	# Scope: fixture simulates re-clearing Chapter III to inspect the specific persisted late-game effect.
	Game.Ch3.set_step("done")
	check("replay_chapter_four_starts_with_zal_not_old_eyrie_" + locale,
		Game.Ch4.step() == "" and Game.Ch4.target().get("map","") == "village" and not Game.Ch4.eyrie_open(),
		[Game.Ch4.step(),Game.Ch4.target(),Game.Ch4.exit_block("alborz"),Game.Ch4.exit_block("alborz_eyrie")])
	# Place the hero near the known pass entrance, then walk through actual exits without any Zal/scout interactions.
	# Legacy control: a correct campaign re-entry must reject the first door before the new Zal briefing.
	main.player.invuln = 99999.0
	main.goto_map("peaks", Vector2(990,85))
	await clear_roamers()
	var blocked := await walk_to_exit(Vector2.UP)
	check("new_campaign_does_not_pass_real_peaks_gate_before_zal_" + locale, main.world.key == "peaks" and blocked > 0,
		[main.world.key, Game.Ch4.step(), Game.Ch4.st().get("scout_rescued"), blocked])
	# Second independent closed gate, even if a fixture places the hero inside the pass.
	main.goto_map("alborz", Vector2(1343,532))
	await frames(45)
	blocked = await walk_to_exit(Vector2.RIGHT)
	check("new_campaign_has_no_access_to_real_eyrie_gate_before_scout_" + locale, main.world.key == "alborz" and blocked > 0,
		[main.world.key, Game.Ch4.step(), Game.Ch4.st().get("scout_rescued"), blocked])
	done()

func walk_to_exit(direction: Vector2) -> int:
	var blocked := [0]
	var key: String = main.world.key
	main.world.message.connect(func(_copy: String): blocked[0] += 1)
	for i in 200:
		if blocked[0] > 0 or main.world.key != key or main.switching:
			break
		main.player.joy = direction
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(44)
	return blocked[0]

func slot(d: Control, i: int) -> void:
	if not d.visible or not d.choosing() or d._choice_box.get_child_count() <= i:
		return
	var b: Button = d._choice_box.get_child(i)
	d._choice_scroll.ensure_control_visible(b)
	await frames(3)
	OS.delay_msec(maxi(0, int(d._block_until) - Time.get_ticks_msec() + 1))
	var p: Vector2 = b.get_global_transform_with_canvas() * (b.size * .5)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = p
		click.global_position = p
		click.pressed = down
		get_viewport().push_input(click,true)
		await frames(3)

func at(pos: Vector2) -> void:
	for down in [true,false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 9
		ev.position = pos
		ev.pressed = down
		get_viewport().push_input(ev,true)
		await frames(3)


func _disk_pair()->Array:
	return [FileAccess.get_file_as_string(Game.SAVE_PATH),FileAccess.get_file_as_string(Game.SAVE_PATH+".bak")]

func _reopen_ng()->bool:
	var t: Dictionary=main.hud.pad.buttons().get("talk",{})
	if t.is_empty():return false
	await at(main.hud.pad.get_global_transform_with_canvas()*t["pos"])
	var d: Control=main.hud.dialogue
	if not d.choosing() or d._choice_box.get_child_count()!=3:return false
	await slot(d,1)
	return d.choosing() and d._choice_box.get_child_count()==2

func _walk(target: Vector2, key: String, cap:=450)->bool:
	for i in cap:
		if main.player.dead or main.world.key!=key or main.switching:break
		var offset:Vector2=target-main.player.global_position
		if offset.length()<9.0:
			main.player.joy=Vector2.ZERO
			await frames(3)
			return true
		main.player.joy=offset.normalized()
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func first_replay_quest(locale: String)->void:
	# No test travel or invulnerability: leave Zabol by its actual exit,
	# with the persisted NG+ hero. The previous completed state is staged.
	var p:Node=main.player
	for pos in [Vector2(540,490),Vector2(540,350),Vector2(459,358)]:
		await _walk(pos,"village")
	var n:Node=p.near_npc
	check("ngplus_physically_reaches_zal_"+locale,is_instance_valid(n) and n.get_meta("id","")=="elder",p.global_position)
	if not is_instance_valid(n) or n.get_meta("id","")!="elder":return
	var t:Dictionary=main.hud.pad.buttons().get("talk",{})
	if t.is_empty():return
	await at(main.hud.pad.get_global_transform_with_canvas()*t["pos"])
	await finish_dialogue()
	check("ngplus_native_zal_starts_fresh_two_clues_"+locale,Game.q(1)=="active" and Game.quest_step("q1")=="forest_clues" and Game.quest_collection("q1","forest_clues").is_empty() and not Game.q1_crypt_open())
	await _walk(Vector2(540,350),"village")
	await _walk(Vector2(680,320),"village")
	await _walk(Vector2(890,320),"village")
	await frames(65)
	check("ngplus_actual_forest_exit_reached_"+locale,main.world.key=="forest" and not p.dead,p.global_position)
	if main.world.key!="forest":return
	var enemy:Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world==main.world and en.type=="slime":enemy=en;break
	check("ngplus_real_spawns_use_scaled_health_"+locale,is_instance_valid(enemy) and Game.area_scale("forest")["hp"]>=8.64 and enemy.max_hp>100.0,[Game.area_scale("forest"),enemy.max_hp if is_instance_valid(enemy) else 0])
	check("ngplus_first_forest_checkpoint_persisted_"+locale,Game.load_game() and Game.ng()==1 and Game.state["map"]=="forest" and Game.quest_collection("q1","forest_clues").is_empty())
	# Follow the real compass toward the caravan landmark and fight nearby
	# roaming foes using live movement/attack controls. No enemy removals.
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	var found:=false
	var swings_before:int=p.swings
	for i in 560:
		if p.dead or main.world.key!="forest":break
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("point_id","")=="forest_wagon":
			found=true
			break
		var nearest:Node
		var nearest_d:=75.0
		for en in get_tree().get_nodes_in_group("enemies"):
			if en.world!=main.world or en.dead or not en.targetable():continue
			var d:float=p.pc().distance_to(en.center())
			if d<nearest_d:nearest=en;nearest_d=d
		if is_instance_valid(nearest):
			p.joy=Vector2.ZERO
			if p.atk_cd<=0.0:
				var attack:Dictionary=main.hud.pad.buttons().get("attack",{})
				if not attack.is_empty():await at(main.hud.pad.get_global_transform_with_canvas()*attack["pos"])
		else:p.joy=Vector2.from_angle(compass.rotation)
		await frames(2)
	p.joy=Vector2.ZERO
	check("ngplus_live_forest_route_reaches_first_clue_"+locale,found and not p.dead,[p.global_position,p.swings-swings_before,Game.hp])
	if not found:return
	var clue_talk:Dictionary=main.hud.pad.buttons().get("talk",{})
	if clue_talk.is_empty():return
	await at(main.hud.pad.get_global_transform_with_canvas()*clue_talk["pos"])
	await finish_dialogue()
	check("ngplus_first_actual_clue_is_fresh_and_persists_"+locale,Game.quest_collection("q1","forest_clues")==["wagon"] and not Game.q1_crypt_open() and Game.load_game() and Game.quest_collection("q1","forest_clues")==["wagon"])
