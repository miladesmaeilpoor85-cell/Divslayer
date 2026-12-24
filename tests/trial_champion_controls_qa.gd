extends "res://tests/trialtest.gd"
## Finish a wave through real enemy damage, then fall before the wave poll.
## Fresh Godot process --read checks the actual title Continue.

const WITNESS := "user://trial_final_foe_defeat_witness.json"

func _point(p: Vector2) -> void:
	for down in [true, false]:
		touch(4, p, down)
		await frames(2)

func _ui_touch(button: Button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	var p := get_tree().root.get_final_transform() * (button.get_global_transform_with_canvas() * (button.size / 2.0))
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = p
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func _snapshot() -> Array:
	return [main.world.key, Game.hp, Game.mp, Game.state["gold"],
		Game.trial()["best"], Game.trial()["runs"], Game.state["potions"]]

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size = Vector2i(1280, 576)
	var locale := "fa" if Game.has_arg("--fa") else "en"
	var mode := "alive" if Game.has_arg("--alive") else ("explicit" if Game.has_arg("--explicit") else "defeat")
	Game.set_lang(locale)
	Game.set_setting("left_hand", locale == "en")
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	for name in ["sound", "music", "shake"]:
		Game.set_setting(name, false)
	if Game.has_arg("--read"):
		await _read(locale, mode)
	else:
		await _write(locale, mode)
	get_tree().quit(0 if fails.is_empty() else 1)

func _write(loc: String, _mode: String) -> void:
	seed(90)
	check("isolated_empty_" + loc, not Game.has_save())
	Game.new_game("warrior")
	Game.Tut.skip()
	# Fixture starts after the Chapter I arena entry milestone.
	Game.set_q(1, "done")
	main.start_world()
	await frames(8)
	var gate: Node2D
	for node in get_tree().get_nodes_in_group("npcs"):
		if str(node.get_meta("id", "")) == "arena":
			gate = node
			break
	check("real_trial_gate_" + loc, is_instance_valid(gate))
	if not is_instance_valid(gate):
		return
	main.player.global_position = gate.global_position + Vector2(0, 36)
	await frames(8)
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("talk", {})
	check("trial_entry_talk_is_contextual_" + loc, main.player.near_npc == gate and not action.is_empty())
	if action.is_empty():
		return
	await _point(pad.get_global_transform_with_canvas() * action["pos"])
	var dialogue: Control = main.hud.dialogue
	check("opens_real_Siavash_choice_" + loc, dialogue.visible and dialogue.choosing() and main._arena_opts[0]["id"] == "enter")
	if not dialogue.visible or not dialogue.choosing():
		return
	OS.delay_msec(maxi(0, int(dialogue._block_until) - Time.get_ticks_msec() + 1))
	var entered := await _ui_touch(dialogue._choice_box.get_child(0))
	await frames(100)
	check("enters_real_trial_" + loc, entered and main.world.key == "trial" and main.world.trial.active)
	if main.world.key != "trial":
		return
	var tr: Node = main.world.trial
	var p: Node = main.player
	p.invuln = 99999.0
	for i in 240:
		if tr.wave == 1 and tr.mode == "fighting":
			break
		await frames(1)
	check("first_wave_has_real_foes_" + loc, tr.wave == 1 and tr.foes.size() == 4)
	if tr.foes.is_empty():
		return
	Game.state["xp_next"] = 100000
	var wave5 := Game.has_arg("--champion")
	var untracked := Game.has_arg("--untracked")
	var removed := Game.has_arg("--removed")
	var expected_wave := 5 if wave5 else 1
	var prior := 4 if wave5 else 0
	if wave5:
		for w in range(1,5):
			for e in tr.foes.duplicate():
				e.hp = 1.0
				e.hurt(99999.0,false,Vector2.RIGHT)
			tr.timer = .02
			for i in 12:
				if tr.mode == "rest" and tr.cleared == w:
					break
				await frames(1)
			check("actual_earlier_wave_settled_"+str(w), tr.mode == "rest" and tr.cleared == w)
			tr.timer = .02
			for i in 12:
				if tr.mode == "fighting" and tr.wave == w+1:
					break
				await frames(1)
			check("normal_next_wave_spawned_"+str(w), tr.mode == "fighting" and tr.wave == w+1)
	var plan: Dictionary = preload("res://scripts/trial.gd").plan(expected_wave)
	check("actual_expected_wave_and_spawn_count",tr.wave == expected_wave and tr.foes.size() == int(plan.count) + int(wave5))
	var list: Array = tr.foes.duplicate()
	if list.is_empty():
		return
	var last: Node = list.pop_back()
	for e in list:
		e.hp = 1.0
		e.hurt(99999.0,false,Vector2.RIGHT)
	tr.timer = .35
	check("tracked_final_foe_still_live", not last.dead and tr.foes.has(last) and tr.cleared == prior)
	var before_item := _gear_count(Game.state)
	if wave5:
		check("last_is_actual_champion", not str(last.elite).is_empty() and bool(plan.champion))
		last.hp=1.0
		last.hurt(99999.0,false,Vector2.RIGHT)
		check("ordinary_champion_items_already_awarded", last.dead and _gear_count(Game.state) >= before_item+1)
	elif untracked:
		var nontrial: Node = main.world.spawn_enemy(str(last.type), last.global_position+Vector2(45,0))
		check("extra_spawn_is_not_tracked", nontrial != last and not tr.foes.has(nontrial))
		nontrial.hp=1.0
		nontrial.hurt(99999.0,false,Vector2.RIGHT)
		check("untracked_dead_does_not_finish_tracked_wave", nontrial.dead and not last.dead and tr.cleared == 0)
	elif removed:
		last.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		check("silently_removed_is_not_a_defeat", not is_instance_valid(last) and tr.mode == "fighting" and tr.cleared == 0)
	var worn: Dictionary=Game.Gear.eq()
	for slot in worn.keys():
		if str(worn[slot].get("stat",{}).get("key","")) in ["revive","thorns"] or str(worn[slot].get("uniq","")) == "thorns":
			Game.Gear.bag().append(worn[slot])
			worn.erase(slot)
	Game.save_game()
	var primary := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	var wave_gold := int(round(float(plan.gold) * Game.gold_mul())) if wave5 else 0
	var wave_xp := int(round(float(plan.xp) * Game.xp_mul())) if wave5 else 0
	if wave5:
		check("wave_five_formula",wave_gold==60 and wave_xp==45,[wave_gold,wave_xp])
	var expected := {"gold":int(Game.state.gold)+wave_gold,"xp":int(Game.state.xp)+wave_xp,"best":5 if wave5 else 0,
		"runs":int(Game.trial().runs)+1,"gear":_gear_count(Game.state)+int(wave5)}
	check("defeat_precedes_poll", tr.timer > 0.0 and tr.active and tr.cleared == prior)
	var tick := Engine.get_physics_frames()
	p.invuln=0.0
	Game.hp=1.0
	p.take_hit(9999.0)
	check("actual_player_dies_before_poll", p.dead and Game.hp == 0.0 and Engine.get_physics_frames()==tick and not tr.active)
	check("only_confirmed_completion_is_settled_live", _matches(Game.state,expected) and tr.cleared==int(expected.best),[Game.state.gold,Game.trial(),_gear_count(Game.state)])
	var saved: Dictionary=Game.read_game_save(Game.SAVE_PATH)
	check("settlement_saved_as_village_once", str(saved.state.map)=="village" and _matches(saved.state,expected) and float(saved.hp)==Game.max_hp(),[saved.state.gold,saved.state.trial,_gear_count(saved.state)])
	check("exact_primary_rotated_into_backup", not primary.is_empty() and FileAccess.get_file_as_bytes(Game.SAVE_PATH+".bak")==primary)
	var after := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	tr.end_run(true)
	check("duplicate_end_has_no_separate_save", FileAccess.get_file_as_bytes(Game.SAVE_PATH)==after and FileAccess.get_file_as_bytes(Game.SAVE_PATH+".bak")==primary)
	var witness := FileAccess.open(WITNESS,FileAccess.WRITE)
	witness.store_string(JSON.stringify(expected))
	witness.close()

func _gear_count(s: Dictionary) -> int:
	var gear: Dictionary = s.get("gear",{})
	var count := (gear.get("bag",[]) as Array).size()
	for it in (gear.get("eq",{}) as Dictionary).values():
		count += int(it is Dictionary)
	return count

func _matches(s: Dictionary,w: Dictionary) -> bool:
	var steps: Dictionary = s.get("trial",{})
	return int(s.gold)==int(w.gold) and int(s.xp)==int(w.xp) and int(steps.get("best",0))==int(w.best) and int(steps.get("runs",0))==int(w.runs) and _gear_count(s)==int(w.gear)

func _read(loc: String, _mode: String) -> void:
	var witness: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	main.show_menu()
	await frames(10)
	var clicked := await _ui_touch(main.menu.find_child("Continue", true, false))
	await frames(8)
	check("fresh_actual_title_continue_"+loc, clicked and main.menu == null and is_instance_valid(main.world))
	if is_instance_valid(main.world):
		check("fresh_continue_preserves_exact_reward_and_item_"+loc, main.world.key=="village" and _matches(Game.state,witness) and not main.player.dead and Game.hp==Game.max_hp(),[Game.state.gold,Game.trial(),_gear_count(Game.state)])
