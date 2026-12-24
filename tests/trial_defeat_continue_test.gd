extends "res://tests/trialtest.gd"
## Play the real Siavash entry and Wave 1, then lose Wave 2 using the normal
## damage path. Each --read case uses a fresh Godot process and real Continue.

const WITNESS := "user://trial_defeat_continue_witness.json"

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

func _write(loc: String, mode: String) -> void:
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
	kill_all()
	await frames(90)
	var rewards: int = int(Game.state["gold"])
	check("first_wave_pays_and_persists_" + loc, tr.cleared == 1 and Game.trial()["best"] == 1
		and rewards >= 40 + 28 and rewards == int(Game.read_game_save(Game.SAVE_PATH).state.gold), [tr.cleared, rewards])
	for i in 320:
		if tr.wave == 2 and tr.mode == "fighting":
			break
		await frames(1)
	check("reaches_unfinished_second_wave_" + loc, tr.wave == 2 and tr.cleared == 1 and not tr.foes.is_empty())
	var recorded_passes: int = int(Game.trial()["runs"])
	var potions: int = int(Game.state["potions"])
	if mode == "alive":
		Game.hp = 19.0
		var menu := await _ui_touch(main.hud.menu_btn)
		check("alive_menu_reachable_" + loc, menu and main.hud.pause.visible)
		var quit: Button
		for child in main.hud.pause.nav.get_children():
			if child is Button and child.text == Game.t("Save & quit", "ذخیره و خروج"):
				quit = child
				break
		var quit_clicked := await _ui_touch(quit)
		check("alive_save_quit_title_" + loc, quit_clicked and main.menu != null and main.world == null)
	else:
		p.invuln = 0.0
		# No equipment fixture: drop a possible randomly awarded revive charm
		# so the scheduled fatal hit reaches the normal trial defeat handler.
		var worn: Dictionary = Game.Gear.eq()
		for slot in worn.keys():
			if str(worn[slot].get("stat", {}).get("key", "")) == "revive":
				worn.erase(slot)
		Game.hp = 1.0
		p.take_hit(9999.0)
		for _i in 100:
			if main.hud.death.visible:
				break
			await get_tree().process_frame
		check("actual_trial_defeat_one_run_no_loss_" + loc, p.dead and Game.hp == 0.0 and main.hud.death.visible
			and main.hud.death.home_btn.visible and not main.hud.death.re_btn.visible
			and not tr.active and int(Game.trial()["runs"]) == recorded_passes + 1
			and int(Game.state["gold"]) == rewards and main.world.key == "trial", _snapshot())
		if mode == "explicit":
			var respawn := await _ui_touch(main.hud.death.home_btn)
			await frames(4)
			check("real_respawn_button_preserves_reward_once_" + loc, respawn and main.world.key == "village" and not p.dead
				and Game.hp == Game.max_hp() and int(Game.state["gold"]) == rewards
				and Game.trial()["best"] == 1 and Game.trial()["runs"] == recorded_passes + 1, _snapshot())
	var save: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	var area := "trial" if mode == "alive" else "village"
	var disk_hp := 19.0 if mode == "alive" else Game.max_hp()
	check("continue_checkpoint_matches_trial_outcome_" + loc, save.state.map == area and float(save.hp) == disk_hp
		and int(save.state.gold) == rewards and int(save.state.trial.best) == 1
		and int(save.state.trial.runs) == recorded_passes + 1, [save.state.map, save.hp, save.state.gold, save.state.trial])
	var witness := FileAccess.open(WITNESS, FileAccess.WRITE)
	witness.store_string(JSON.stringify({"area": area, "hp": disk_hp, "gold": rewards, "runs": recorded_passes + 1, "potions": potions}))
	witness.close()

func _read(loc: String, mode: String) -> void:
	var witness: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	main.show_menu()
	await frames(10)
	var clicked := await _ui_touch(main.menu.find_child("Continue", true, false))
	await frames(8)
	check("fresh_launch_uses_title_continue_" + loc, clicked and main.menu == null and is_instance_valid(main.world))
	if not is_instance_valid(main.world):
		return
	check("fresh_continue_preserves_reward_wave_and_run_count_" + loc,
		int(Game.state["gold"]) == int(witness.gold) and Game.trial()["best"] == 1
		and int(Game.trial()["runs"]) == int(witness.runs)
		and int(Game.state["potions"]) == int(witness.potions), _snapshot())
	check("fresh_continue_loads_intended_map_and_hp_" + loc, main.world.key == witness.area
		and Game.hp == float(witness.hp) and not main.player.dead and ((mode == "alive") == (main.world.trial != null)), _snapshot())
