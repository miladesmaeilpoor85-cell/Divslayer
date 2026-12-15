extends Node
## From the actual Peaks exit, follow the native compass and tap Talk.
## Roamers are removed to isolate the White Div; the final hit is controlled
## after a naturally started encounter, not a balance/full-fight test.
var main: Node
var failures := 0
const WITNESS := "user://shard_backup_witness.json"
const BASENAME := "user://shard_original_backup.json"

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func gold() -> int:
	return int(Game.state.get("gold", 0))

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	var guard := 0
	while d.visible and guard < 20:
		d.skip_typing()
		d._block_until = 0
		d.advance()
		guard += 1
	await frames(2)

func tap_npc(expected_id: String) -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	var npc: Node = main.player.near_npc
	if button.is_empty() or not is_instance_valid(npc) or str(npc.get_meta("id", "")) != expected_id:
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	return main.hud.dialogue.visible

func approach_north() -> void:
	main.player.joy = Vector2.UP
	for i in 145:
		if get_tree().paused:
			break
		await frames(1)
	main.player.joy = Vector2.ZERO

func finish_intro() -> bool:
	var shown: bool = main.hud.intro.on
	if shown:
		main.hud.intro.finish()
	await frames(2)
	return shown

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	if Game.has_arg("--consume"):
		await consume()
		return
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("SHARD_LOCALE") if OS.get_environment("SHARD_LOCALE") != "" else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true}
	Game.Ch2.set_step("keeper")
	main.start_world()
	await frames(10)
	main.goto_map("peaks", Vector2(530, 150))
	await frames(48)
	main.player.joy = Vector2.UP
	for i in 140:
		if main.switching:
			break
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(45)
	check("real_exit_reaches_sanctum", main.world.key == "sanctum", [main.world.key, main.player.global_position])
	if main.world.key != "sanctum":
		get_tree().quit(1)
		return
	var boss: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "arbiter":
				boss = en
			else:
				en.queue_free() # isolate the boss from unrelated roamers
	check("white_div_present", is_instance_valid(boss))
	if not is_instance_valid(boss):
		get_tree().quit(1)
		return
	var approach_anchor: Vector2 = boss.global_position
	var engage_count := [0]
	main.world.boss_engaged.connect(func(en: Node):
		if en == boss:
			engage_count[0] += 1)
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	var damage: float = main.player.damage_taken
	var fight_before := false
	for i in 340:
		if get_tree().paused:
			fight_before = true
			if main.hud.intro.on:
				main.hud.intro.finish()
			else:
				break
		if is_instance_valid(main.player.near_npc) or main.player.dead:
			break
		main.player.joy = Vector2.from_angle(compass.rotation)
		await frames(1)
	main.player.joy = Vector2.ZERO
	check("approaching_sorush_does_not_move_or_engage_white_div", not fight_before and not boss.engaged and boss.global_position.distance_to(approach_anchor) < 1 and boss.moves.is_empty() and engage_count[0] == 0,
		[approach_anchor, boss.global_position, boss.engaged, boss.moves, main.player.global_position, main.player.damage_taken - damage])
	var early := OS.get_environment("SHARD_EARLY") == "1"
	if not early:
		check("native_sorush_talk_available_before_boss", await tap_npc("keeper"))
		await finish_dialogue()
		check("white_div_shard_becomes_main_objective", Game.Ch2.step() == "shards" and Game.Ch2.next_shard() == "judgement")
		await frames(60)
		check("white_div_waits_after_sorush_talk_too", not boss.engaged and boss.moves.is_empty())
	var near_sorush: Vector2 = main.player.global_position
	if OS.get_environment("SHARD_PROVOKE") == "1":
		# Represents a ranged hit from outside the passive engagement radius.
		boss.hurt(1.0, false, Vector2.ZERO)
		await frames(2)
		var provoked_intro := await finish_intro()
		check("deliberate_hit_can_draw_the_boss_from_outside_radius",
			boss.engaged and provoked_intro and engage_count[0] == 1 and boss.hp < boss.max_hp)
	else:
		await approach_north()
		var intro_seen := await finish_intro()
		check("deliberate_north_approach_starts_one_boss_intro", boss.engaged and intro_seen and engage_count[0] == 1,
			[boss.engaged, intro_seen, engage_count[0], main.player.global_position])
	var cue_seen := false
	for i in 150:
		for cue in main.world.bossfx.tele:
			if cue.get("en") == boss and not cue.get("done", false):
				cue_seen = true
				break
		if cue_seen:
			break
		await frames(1)
	check("boss_still_telegraphs_in_its_arena", not boss.moves.is_empty() and cue_seen, boss.moves)
	var before := gold()
	var expected_gold := int(round(boss.gold * Game.gold_mul()))
	boss.hurt(boss.max_hp * 2.0, false, Vector2.UP)
	await frames(10)
	check("actual_damage_kills_white_div_and_pays_once", boss.dead and Game.is_defeated("arbiter") and gold() == before + expected_gold,
		[boss.dead, Game.is_defeated("arbiter"), gold() - before, expected_gold])
	if early:
		check("early_victory_still_defers_shard_until_sorush", Game.Ch2.step() == "keeper" and Game.Ch2.shards_have() == 0)
		main.player.global_position = near_sorush
		await frames(4)
		check("native_sorush_talk_after_early_victory", await tap_npc("keeper"))
		await finish_dialogue()
	check("first_shard_awarded_and_next_quest_points_east",
		Game.Ch2.step() == "shards" and Game.Ch2.shards_have() == 1 and Game.Ch2.next_shard() == "frost"
		and Game.quest_target().get("map") == "frostvale" and Game.compass_point("sanctum").get("to") == "frostvale")
	var raw:=FileAccess.get_file_as_string(Game.SAVE_PATH+".bak")
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	var bak:Variant=JSON.parse_string(raw)
	var have:bool=Game._is_usable_hero_save(bak)
	check("real_game_left_usable_backup",have)
	if not have:
		get_tree().quit(2)
		return
	var actual_judgment:bool=bool(bak.state.c2.shards.get("judgement",false))
	var step0:String=str(bak.state.c2.step)
	var defeated:bool=bool(bak.state.defeated.get("arbiter",false))
	print("BACKUP ",JSON.stringify({"step":step0,"required_shard":actual_judgment,"defeated":defeated,"gold":bak.state.gold}))
	var w:=FileAccess.open(WITNESS,FileAccess.WRITE)
	w.store_string(JSON.stringify({"prior":before+expected_gold,"backup_gold":bak.state.gold,"primary_defeated":saved.state.defeated.arbiter,"early":early}))
	w.close()
	var raw_out:=FileAccess.open(BASENAME,FileAccess.WRITE)
	raw_out.store_string(raw)
	raw_out.close()
	check("normal_rotation_never_saves_dead_boss_missing_its_required_shard",not (step0=="shards" and defeated and not actual_judgment),[step0,defeated,actual_judgment])
	get_tree().quit(1 if failures else 0)

func ui(button:Button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	var at:=get_tree().root.get_final_transform()*(button.get_global_transform_with_canvas()*(button.size*.5))
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=at
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func consume()->void:
	Game.set_lang(OS.get_environment("SHARD_LOCALE"))
	Game.set_setting("left_hand",false)
	Game.set_setting("fx",0)
	var fixture:=Game.SAVE_PATH+".bak"
	if OS.has_environment("SHARD_LEGACY_BAK"):
		var f:=FileAccess.open(fixture,FileAccess.WRITE)
		f.store_string(FileAccess.get_file_as_string(OS.get_environment("SHARD_LEGACY_BAK")))
		f.close()
	var bak:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture))
	var without_boss := Game.has_arg("--legacy-no-victory")
	if Game.has_arg("--legacy-shape") or without_boss:
		# Recreate the old two-write intermediate from the natural
		# candidate backup; external exact old bytes are tested separately.
		var valid_origin: bool = bak.state.c2.step == "keeper" and bool(bak.state.defeated.get("arbiter", false)) and not bool(bak.state.c2.shards.judgement)
		check("legacy_shape_uses_real_early_backup",valid_origin)
		if not valid_origin:
			get_tree().quit(2)
			return
		bak.state.c2.step = "shards"
		if without_boss:
			bak.state.defeated.erase("arbiter")
		var fixture_file:=FileAccess.open(fixture,FileAccess.WRITE)
		fixture_file.store_string(JSON.stringify(bak))
		fixture_file.close()
	var prior:=int(bak.state.gold)
	var initial_step:=str(bak.state.c2.step)
	var alternate:=bool(bak.state.c2.shards.get("frost",false))
	var legacy_missing:=initial_step=="shards" and not bool(bak.state.c2.shards.get("judgement",false))
	var fault:=FileAccess.open(Game.SAVE_PATH,FileAccess.WRITE)
	fault.store_string("{\"v\":2,")
	fault.close()
	main.show_menu()
	await frames(9)
	var worked:=await ui(main.menu.find_child("Continue",true,false) as Button)
	check("fresh_actual_continue_recovers_usable_backup",worked and is_instance_valid(main.player) and main.world.key=="sanctum")
	if not is_instance_valid(main.player):
		get_tree().quit(2)
		return
	await frames(4)
	var boss_alive:=get_tree().get_nodes_in_group("enemies").any(func(e):return e.world==main.world and e.type=="arbiter" and not e.dead)
	if without_boss:
		check("no_victory_cannot_award_judgement",not Game.is_defeated("arbiter") and boss_alive and Game.Ch2.next_shard()=="judgement" and gold()==prior)
		get_tree().quit(1 if failures else 0)
		return
	check("continue_does_not_respawn_white_div_and_keeps_paid_purse",Game.is_defeated("arbiter") and not boss_alive and gold()==prior,[boss_alive,gold(),prior])
	if initial_step=="keeper":
		# A coherent older backup may still be before the dialogue.
		# Replay Sorush's real Talk without paying the fight twice.
		var keeper_node:Node
		for n in get_tree().get_nodes_in_group("npcs"):
			if n.get_meta("id")=="keeper": keeper_node=n;break
		check("saved_earlier_stage_allows_retalk",Game.Ch2.step()=="keeper" and is_instance_valid(keeper_node))
		if is_instance_valid(keeper_node):
			main.player.global_position=keeper_node.global_position+Vector2(0,24)
			await frames(5)
			check("real_retalk_from_coherent_backup",await tap_npc("keeper"))
			await finish_dialogue()
	check("dead_white_div_never_leaves_missing_required_shard",
		Game.Ch2.step()=="shards" and Game.Ch2.next_shard()=="frost" and Game.compass_point("sanctum").get("to")=="frostvale"
		and bool(Game.Ch2.st().shards.judgement) and bool(Game.Ch2.st().shards.frost)==alternate and gold()==prior,
		[initial_step,legacy_missing,Game.Ch2.step(),Game.Ch2.next_shard(),Game.quest_target(),gold()])
	var disk=JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	check("repaired_save_has_valid_current_shard_and_same_purse",disk is Dictionary and Game._is_usable_hero_save(disk)
		and bool(disk.state.c2.shards.judgement) and int(disk.state.gold)==prior)
	get_tree().quit(1 if failures else 0)
