extends "res://tests/trialtest.gd"
## Open the Trial through Siavash, run real enemy defeat callbacks, and use
## the live authored south gate. --read uses a fresh process and real Continue.

const WITNESS := "user://trial_south_gate_witness.json"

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
	if tr.foes.size() != 4:
		return
	var current: Node = main.world
	var gate_area: Area2D
	for a in get_tree().get_nodes_in_group("exits"):
		if a.get_parent() == current and a.get_meta("to", "") == "village":
			gate_area = a
			break
	check("authored_south_gate_" + loc, is_instance_valid(gate_area) and current.exits_armed)
	if not is_instance_valid(gate_area):
		return
	var region: Rect2 = gate_area.get_meta("rect")
	var starting_feet: Vector2 = p.global_position
	check("real_trial_spawn_outside_exit_" + loc, not gate_area.overlaps_body(p)
		and starting_feet.y < region.position.y, [starting_feet, region])
	for i in range(tr.foes.size() - 1):
		var enemy = tr.foes[i]
		enemy.hp = 1.0
		enemy.hurt(99999.0, false, Vector2.RIGHT)
	var last: Node = tr.foes.back()
	var unfinished := Game.has_arg("--alive")
	var wait_for_poll := Game.has_arg("--wait")
	if not unfinished:
		last.hp = 1.0
		last.hurt(99999.0, false, Vector2.RIGHT)
	var gold0 := int(Game.state["gold"])
	var xp0 := int(Game.state["xp"])
	var level0 := Game.lvl()
	var xp_next0 := int(Game.state.xp_next)
	var runs0 := int(Game.trial().runs)
	check("genuine_foe_defeat_callbacks_" + loc, last.dead != unfinished
		and tr._unconfirmed_foe_ids.size() == (1 if unfinished else 0), [tr.timer, tr._unconfirmed_foe_ids.size()])
	if wait_for_poll:
		for i in 80:
			if tr.cleared == 1:
				break
			await frames(1)
		check("normal_poll_settles_before_walk_" + loc, tr.cleared == 1)
	var departure: Array = []
	var end_run: Array = []
	var natural_poll: Array = []
	current.exit_reached.connect(func(to, spawn):
		departure.append([to, spawn, tr.timer, tr.cleared, main.switching, p.global_position,
			Engine.get_physics_frames(), tr._unconfirmed_foe_ids.size()])
	, CONNECT_ONE_SHOT)
	tr.run_ended.connect(func(cleared):
		end_run.append([cleared, main.world.key, Engine.get_physics_frames(),
			output_trial()])
	, CONNECT_ONE_SHOT)
	tr.wave_cleared.connect(func(wave): natural_poll.append(wave))
	var before_exit := FileAccess.get_file_as_string(Game.SAVE_PATH)
	_stick(Vector2.DOWN, true)
	for i in 75:
		if not departure.is_empty():
			break
		await frames(1)
	_stick(Vector2.DOWN, false)
	check("real_joystick_crosses_south_gate_" + loc, departure.size() == 1 and departure[0][0] == "village"
		and departure[0][4] and departure[0][5].distance_to(starting_feet) > 10.0, departure)
	if departure.is_empty():
		return
	if not wait_for_poll:
		check("gate_contact_precedes_unmodified_wave_poll_" + loc, departure[0][2] > 0.18
			and departure[0][3] == 0 and departure[0][7] == (1 if unfinished else 0), departure)
	for i in 90:
		if main.world.key == "village" and not end_run.is_empty():
			break
		await frames(1)
	check("entered_and_saved_real_village_" + loc, main.world.key == "village" and not main.switching
		and not p.dead and end_run.size() == 1 and end_run[0][1] == "trial",
		[main.world.key, end_run, natural_poll])
	check("no_poll_between_contact_and_teardown_" + loc, natural_poll.is_empty(), natural_poll)
	check("observed_real_fade_and_teardown_" + loc, end_run.size() == 1
		and int(end_run[0][2]) - int(departure[0][6]) >= 9
		and int(end_run[0][2]) - int(departure[0][6]) <= 16,
		int(end_run[0][2]) - int(departure[0][6]) if not end_run.is_empty() else -1)
	if main.world.key != "village":
		return
	check("gate_keeps_previous_primary_as_backup_" + loc, not before_exit.is_empty()
		and FileAccess.get_file_as_string(Game.SAVE_PATH + ".bak") == before_exit)
	var save: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	var expected_gold := gold0 + (0 if unfinished else 28)
	var expected_xp := xp0 + (0 if unfinished else 21)
	var expected_level := level0
	if expected_xp >= xp_next0:
		expected_xp -= xp_next0
		expected_level += 1
	var expected_best := 0 if unfinished else 1
	var expected_runs := runs0 + 1
	check("gate_saves_destination_feet_and_single_run_" + loc, int(save.state.trial.runs) == expected_runs
		and save.state.map == "village" and Vector2(save.state.x, save.state.y).distance_to(departure[0][1]) < 0.1,
		[save.state.map, Vector2(save.state.x, save.state.y), save.state.trial])
	check("gate_keeps_earned_wave_" + loc, int(save.state.gold) == expected_gold and int(save.state.xp) == expected_xp
		and int(save.state.level) == expected_level and int(save.state.trial.best) == expected_best,
		{"gold": [gold0, int(save.state.gold), expected_gold], "xp": [xp0, int(save.state.xp), expected_xp],
			"best": [int(save.state.trial.best), expected_best], "level": [int(save.state.level), expected_level]})
	var witness := FileAccess.open(WITNESS, FileAccess.WRITE)
	witness.store_string(JSON.stringify({"gold": expected_gold, "level": expected_level, "xp": expected_xp,
		"best": expected_best, "runs": expected_runs, "x": save.state.x, "y": save.state.y}))
	witness.close()

func output_trial() -> Array:
	return [Game.trial().best, Game.trial().runs, Game.state["gold"], Game.state["xp"]]

func _read(loc: String) -> void:
	var witness: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	main.show_menu()
	await frames(10)
	var clicked := await _ui_touch(main.menu.find_child("Continue", true, false))
	await frames(8)
	check("fresh_launch_uses_title_continue_" + loc, clicked and main.menu == null and is_instance_valid(main.world))
	if not is_instance_valid(main.world):
		return
	check("fresh_continue_preserves_run_checkpoint_" + loc, int(Game.trial().runs) == int(witness.runs)
		and main.world.key == "village" and not main.player.dead
		and main.player.global_position.distance_to(Vector2(witness.x, witness.y)) < 0.1, _snapshot())
	check("fresh_continue_has_earned_wave_" + loc, int(Game.state.gold) == int(witness.gold) and int(Game.state.xp) == int(witness.xp)
		and Game.lvl() == int(witness.level) and int(Game.trial().best) == int(witness.best),
		{"gold": [Game.state.gold, witness.gold], "xp": [Game.state.xp, witness.xp], "best": [Game.trial().best, witness.best]})

func _stick(dir: Vector2, down: bool) -> void:
	var pad: Control = main.hud.pad
	var origin := Vector2(pad.size.x * (0.78 if Game.settings.get("left_hand", false) else 0.22), pad.size.y * 0.57)
	var pos := pad.get_global_transform_with_canvas() * origin
	var shifted := pad.get_global_transform_with_canvas() * (origin + dir * 65.0)
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.position = pos if down else shifted
	touch.pressed = down
	get_viewport().push_input(touch, true)
	if down:
		var drag := InputEventScreenDrag.new()
		drag.index = 4
		drag.position = shifted
		drag.relative = shifted - pos
		get_viewport().push_input(drag, true)
