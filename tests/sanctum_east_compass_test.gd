extends Node
## From the actual Peaks exit, follow the native compass and tap Talk.
## Roamers are removed to isolate the White Div; the final hit is controlled
## after a naturally started encounter, not a balance/full-fight test.
var main: Node
var failures := 0
const WITNESS := "user://sanctum_pass_witness.json"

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
	Game.set_setting("left_hand", false)
	Game.Tut.skip()
	Game.state["level"] = 12
	Game.state["armor"] = 3
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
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
	if Game.has_arg("--north"):
		# Keep the already started fight live; move the warrior to a
		# different real victory position before the controlled final hit.
		var probe:=Vector2(703,184)
		for i in 160:
			if main.player.global_position.distance_to(probe)<4.0 or main.player.dead:
				break
			main.player.joy=main.player.global_position.direction_to(probe)
			await frames(1)
		main.player.joy=Vector2.ZERO
		check("standard_walk_after_warning_changes_victory_side",main.player.global_position.y<241 and not main.player.dead,main.player.global_position)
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

	var saved: Vector2 = main.player.global_position
	var witness:=FileAccess.open(WITNESS,FileAccess.WRITE)
	witness.store_string(JSON.stringify({"feet":[saved.x,saved.y],"gold":gold(),"hp":Game.hp}))
	witness.close()
	var success := await ui(main.hud.menu_btn)
	check("real_pause_after_white_div",success and main.hud.pause.visible)
	var quit: Button
	if main.hud.pause.visible:
		for option in main.hud.pause.nav.get_children():
			if option is Button and option.text == Game.t("Save & quit","ذخیره و خروج"):
				quit=option
				break
	check("real_save_and_quit_after_award",await ui(quit) and main.menu != null,[saved,gold()])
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

func drag(pos:Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=7
	e.position=pos
	get_viewport().push_input(e,true)

func stick(pos:Vector2,down:bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=7
	e.position=pos
	e.pressed=down
	get_viewport().push_input(e,true)

func consume()->void:
	Game.set_lang(OS.get_environment("SHARD_LOCALE"))
	Game.set_setting("left_hand",false)
	Game.set_setting("fx",0)
	main.show_menu()
	await frames(9)
	var shot:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	var pos0:=Vector2(shot.feet[0],shot.feet[1])
	var expected_gold:=int(shot.gold)
	var worked:=await ui(main.menu.find_child("Continue",true,false) as Button)
	check("fresh_actual_continue_preserves_awarded_shard_and_feet",worked and is_instance_valid(main.player) and main.world.key=="sanctum"
		and main.player.global_position.distance_to(pos0)<.1 and Game.Ch2.shards_have()==1 and Game.Ch2.next_shard()=="frost"
		and gold()==expected_gold and Game.hp==float(shot.hp),[pos0,gold(),Game.hp])
	if failures:
		get_tree().quit(2)
		return
	await frames(8)
	if Game.has_arg("--geometry"):
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.world==main.world and not e.boss:
				e.queue_free()
		await frames(2)
	var w:Node=main.world
	var p:Node=main.player
	var compass:Node2D=w.fx.overlay.get_node("Compass")
	var pad:Control=main.hud.pad
	var tr:=pad.get_global_transform_with_canvas()
	var origin:=pad.size*Vector2(.20,.64)
	var ice:=0
	var stalled:=0
	var visible:=0
	var path:Array[Vector2]=[]
	stick(tr*origin,true)
	await frames(1)
	for i in 1220:
		if p.dead or main.switching or main.world!=w:
			break
		if i%80==0:
			path.push_back(p.global_position)
		var prev:Vector2=p.global_position
		var vec:=Vector2.from_angle(compass.rotation)
		drag(tr*(origin+vec*55.0))
		if w.on_ice(p.body_rect()):
			ice+=1
		if compass.visible:
			visible+=1
		await frames(1)
		if p.global_position.distance_to(prev)<.2:
			stalled+=1
		else:
			stalled=0
		if stalled>=100:
			break
	stick(tr*origin,false)
	var last:Vector2=p.global_position
	await frames(48)
	check("actual_quest_compass_reaches_frostvale_without_damage_or_ice",
		main.world.key=="frostvale" and not p.dead and ice==0 and (not Game.has_arg("--geometry") or Game.hp==float(shot.hp)),
		[main.world.key,last,Game.hp,ice,stalled,visible,path])
	check("frostvale_next_target_and_award_remain_intact",
		main.world.key=="frostvale" and Game.quest_target().get("map")=="frostvale"
		and Game.quest_target().get("kind")=="boss" and Game.Ch2.shards_have()==1 and gold()==expected_gold,
		[Game.quest_target(),Game.Ch2.shards_have(),gold(),expected_gold])
	get_tree().quit(1 if failures else 0)
