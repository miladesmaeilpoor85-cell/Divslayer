extends "res://tests/trialtest.gd"
## Open the Trial through Siavash, run real enemy defeat callbacks, and use
## the live Pause → Save & quit UI. --read uses a fresh process and real Continue.

const WITNESS := "user://trial_voluntary_exit_witness.json"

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
	Game.set_lang(locale)
	Game.set_setting("left_hand", locale == "en")
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	for name in ["sound", "music", "shake"]:
		Game.set_setting(name, false)
	if Game.has_arg("--read"):
		await _read(locale)
	else:
		await _write(locale)
	get_tree().quit(0 if fails.is_empty() else 1)

func _write(loc: String) -> void:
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
	var champion := Game.has_arg("--champion")
	if champion:
		Game.state["xp_next"] = 100000
		for w in range(1, 5):
			kill_all()
			tr.timer = .02
			for i in 12:
				if tr.mode == "rest" and tr.cleared == w:
					break
				await frames(1)
			check("actual_earlier_wave_settled_" + str(w), tr.mode == "rest" and tr.cleared == w)
			tr.timer = .02
			for i in 12:
				if tr.mode == "fighting" and tr.wave == w + 1:
					break
				await frames(1)
			check("actual_next_wave_spawned_" + str(w + 1), tr.mode == "fighting" and tr.wave == w + 1)
	var wave := 5 if champion else 1
	var prior := wave - 1
	var pl := Trial.plan(wave)
	check("actual_expected_wave_and_spawn_count_" + loc, tr.wave == wave and tr.foes.size() == int(pl.count) + int(champion))
	for i in range(tr.foes.size() - 1):
		var enemy = tr.foes[i]
		enemy.hp = 1.0
		enemy.hurt(99999.0, false, Vector2.RIGHT)
	var last = tr.foes.back()
	var unfinished := Game.has_arg("--alive")
	var wait_for_poll := Game.has_arg("--explicit")
	tr.timer = 0.4
	if not unfinished:
		if champion:
			check("actual_final_champion_" + loc, not str(last.elite).is_empty() and bool(pl.champion))
		last.hp = 1.0
		last.hurt(99999.0, false, Vector2.RIGHT)
	var gear0 := _gear_count(Game.state)
	Game.hp = 19.0
	Game.mp = 2.0
	var gold0 := int(Game.state.gold)
	var xp0 := int(Game.state.xp)
	var level0 := Game.lvl()
	var xp_next0 := int(Game.state.xp_next)
	var wave0 := int(Game.trial().best)
	var runs0 := int(Game.trial().runs)
	check("true_last_foe_and_pending_poll_" + loc, last.dead != unfinished and tr.active and tr.cleared == prior and tr.timer > 0.0
		and tr._unconfirmed_foe_ids.size() == (1 if unfinished else 0), [last.dead, tr.timer, tr._unconfirmed_foe_ids.size()])
	if wait_for_poll:
		await frames(32)
		check("normal_poll_settles_before_menu_" + loc, tr.cleared == wave, [tr.cleared, tr.timer])
	var menu := await _ui_touch(main.hud.menu_btn)
	check("real_pause_stops_poll_" + loc, menu and main.hud.pause.visible and get_tree().paused
		and tr.cleared == (wave if wait_for_poll else prior) and tr.timer > 0.0, [tr.cleared, tr.timer])
	var quit: Button
	for child in main.hud.pause.nav.get_children():
		if child is Button and child.text == Game.t("Save & quit", "ذخیره و خروج"):
			quit = child
			break
	var paused_hp := Game.hp
	var paused_mp := Game.mp
	var previous_primary := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var clicked := await _ui_touch(quit)
	await get_tree().process_frame
	check("real_save_quit_title_" + loc, clicked and main.menu != null and main.world == null)
	check("exit_rotates_exactly_previous_primary_" + loc, not previous_primary.is_empty()
		and FileAccess.get_file_as_string(Game.SAVE_PATH + ".bak") == previous_primary)
	var save: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	var expected_gold := gold0 + (0 if unfinished else int(pl.gold))
	var expected_xp := xp0 + (0 if unfinished else int(pl.xp))
	var expected_level := level0
	if expected_xp >= xp_next0:
		expected_xp -= xp_next0
		expected_level += 1
	var expected_best := wave0 if unfinished else wave
	var expected_runs := runs0 + 1
	var expected_hp := Game.max_hp() if expected_level > level0 else paused_hp
	var expected_mp := Game.max_mp() if expected_level > level0 else paused_mp
	check("exit_vitals_match_live_levelup_policy_" + loc, is_equal_approx(float(save.hp), expected_hp)
		and is_equal_approx(float(save.mp), expected_mp), [save.hp, expected_hp, save.mp, expected_mp])
	check("exit_checkpoint_saves_run_once_" + loc, int(save.state.trial.runs) == expected_runs and save.state.map == "trial", [save.state.map, save.state.trial])
	check("exit_checkpoint_settles_earned_wave_" + loc, int(save.state.gold) == expected_gold and int(save.state.xp) == expected_xp
		and int(save.state.level) == expected_level and int(save.state.trial.best) == expected_best, {"gold": [gold0, int(save.state.gold), expected_gold], "xp": [xp0, int(save.state.xp), expected_xp], "best": [wave0, int(save.state.trial.best), expected_best]})
	var expected_gear := gear0 + int(champion and not unfinished)
	check("exit_persists_exactly_one_champion_gear_" + loc, _gear_count(save.state) == expected_gear,
		[gear0, _gear_count(save.state), expected_gear])
	var witness := FileAccess.open(WITNESS, FileAccess.WRITE)
	witness.store_string(JSON.stringify({"gold": expected_gold, "level": expected_level, "xp": expected_xp, "best": expected_best, "runs": expected_runs, "gear": expected_gear, "hp": expected_hp, "mp": expected_mp}))
	witness.close()

func _gear_count(s: Dictionary) -> int:
	var gear: Dictionary = s.get("gear", {})
	var count := (gear.get("bag", []) as Array).size()
	for it in (gear.get("eq", {}) as Dictionary).values():
		count += int(it is Dictionary)
	return count

func _read(loc: String) -> void:
	var witness: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	main.show_menu()
	await frames(10)
	# The real Continue handler loads the save synchronously before attaching the new
	# player. Grab the restored values at attachment, before equipped regen can tick.
	var restored_vitals: Array[float] = []
	var capture_on_attach := func(node: Node) -> void:
		if node == main.player and main.menu == null and restored_vitals.is_empty():
			restored_vitals.assign([Game.hp, Game.mp])
	get_tree().node_added.connect(capture_on_attach)
	var clicked := await _ui_touch(main.menu.find_child("Continue", true, false))
	get_tree().node_added.disconnect(capture_on_attach)
	await frames(8)
	check("fresh_launch_uses_title_continue_" + loc, clicked and main.menu == null and is_instance_valid(main.world))
	if not is_instance_valid(main.world):
		return
	check("fresh_continue_preserves_run_checkpoint_" + loc,
		int(Game.trial().runs) == int(witness.runs) and main.world.key == "trial" and not main.player.dead, _snapshot())
	check("fresh_continue_keeps_exact_vitals_" + loc,
		restored_vitals.size() == 2 and restored_vitals[0] == float(witness.hp) and restored_vitals[1] == float(witness.mp),
		{"restored": restored_vitals, "saved": [witness.hp, witness.mp], "after_ticks": [Game.hp, Game.mp]})
	check("fresh_continue_has_exact_gear_" + loc, _gear_count(Game.state) == int(witness.gear))
	check("fresh_continue_has_earned_wave_" + loc, int(Game.state.gold) == int(witness.gold) and int(Game.state.xp) == int(witness.xp)
		and Game.lvl() == int(witness.level) and int(Game.trial().best) == int(witness.best), {"gold": [Game.state.gold, witness.gold], "xp": [Game.state.xp, witness.xp], "best": [Game.trial().best, witness.best]})
