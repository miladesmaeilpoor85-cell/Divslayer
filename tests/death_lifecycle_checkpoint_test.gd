extends "res://tests/questpointtest.gd"
## Pause/close after death outside a boss fight must not replace the last
## living checkpoint. The paired --reload invocation is a fresh Godot process.

const WITNESS := "user://death_lifecycle_witness.json"

func _disk_feet(save: Dictionary) -> Vector2:
	return Vector2(float(save.state.x), float(save.state.y))

func _step_right() -> void:
	var pad: Control = main.hud.pad
	var origin := pad.get_global_transform_with_canvas() * Vector2(
		pad.size.x * (0.78 if Game.settings.get("left_hand", false) else 0.22), pad.size.y * 0.57)
	var tip := origin + Vector2(70.0, 0.0)
	var down := InputEventScreenTouch.new()
	down.index = 4
	down.position = origin
	down.pressed = true
	get_viewport().push_input(down, true)
	await frames(1)
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.position = tip
	drag.relative = tip - origin
	get_viewport().push_input(drag, true)
	await frames(31)
	var up := InputEventScreenTouch.new()
	up.index = 4
	up.position = tip
	get_viewport().push_input(up, true)
	await frames(2)

func _continue_click(b: Button) -> bool:
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
		return false
	var at := b.get_global_transform_with_canvas() * (b.size / 2.0)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.pressed = down
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await frames(1)
	return true

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	var loc := "fa" if Game.has_arg("--fa") else "en"
	var living := Game.has_arg("--living")
	var closing := Game.has_arg("--close")
	var label := "%s_%s_%s" % [loc, "close" if closing else "pause", "living" if living else "dead"]
	get_tree().root.size = Vector2i(1280, 576)
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", loc == "en")
	Game.set_lang(loc)
	if Game.has_arg("--reload"):
		await _read(label)
	else:
		await _write(label, closing, living)
	get_tree().quit(0 if fails.is_empty() else 1)

func _read(label: String) -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	check("fresh_process_has_expected_fixture_" + label, typeof(raw) == TYPE_DICTIONARY and raw.get("label") == label)
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var feet := Vector2(float(raw["x"]), float(raw["y"]))
	main.show_menu()
	await frames(9)
	var clicked := await _continue_click(main.menu.find_child("Continue", true, false))
	check("fresh_title_uses_real_continue_" + label, clicked and main.menu == null and is_instance_valid(main.player))
	if not is_instance_valid(main.player):
		return
	check("fresh_continue_preserves_position_hp_gold_" + label,
		main.world.key == "village" and not main.player.dead and Game.fight.is_empty()
		and main.player.global_position.distance_to(feet) < 0.1 and Game.hp == float(raw["hp"])
		and int(Game.state["gold"]) == int(raw["gold"]),
		[feet, main.player.global_position, raw["hp"], Game.hp, raw["gold"], Game.state["gold"]])

func _write(label: String, closing: bool, living: bool) -> void:
	check("isolated_empty_profile_" + label, not Game.has_save())
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(13)
	# Deliberately create a distinct, valid primary and backup while alive.
	# Use the actual settled position, not the initial authored spawn before collision resolution.
	Game.state["x"] = main.player.global_position.x
	Game.state["y"] = main.player.global_position.y
	Game.hp = 24.0
	Game.state["gold"] = 100
	Game.save_game()
	var primary: PackedByteArray = FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	var backup_path := Game.SAVE_PATH + ".bak"
	var backup: PackedByteArray = FileAccess.get_file_as_bytes(backup_path)
	var prior: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	check("two_distinct_valid_saved_generations_" + label,
		not backup.is_empty() and primary != backup and float(prior.hp) == 24.0
		and typeof(Game.read_game_save(backup_path)) == TYPE_DICTIONARY)
	await _step_right()
	var p: Node = main.player
	var here: Vector2 = p.global_position
	check("real_touch_moved_off_checkpoint_" + label,
		here.distance_to(_disk_feet(prior)) > 40.0 and main.world.key == "village" and Game.fight.is_empty(),
		[_disk_feet(prior), here])
	Game.hp = 19.0 if living else 1.0
	Game.state["gold"] = 117
	if not living:
		# The regular status loop, not a manually set dead flag, triggers death.
		p.invuln = 0.0
		p.apply_status("poison", 0.12, 1.0)
		for _i in 90:
			if main.hud.death.visible:
				break
			await get_tree().process_frame
		check("real_death_panel_before_lifecycle_" + label,
			p.dead and Game.hp == 0.0 and main.hud.death.visible and get_tree().paused)
	var expected := here if living else _disk_feet(prior)
	var proof := FileAccess.open(WITNESS, FileAccess.WRITE)
	proof.store_string(JSON.stringify({"label": label, "x": expected.x, "y": expected.y,
		"hp": 19.0 if living else 24.0, "gold": 117 if living else 100}))
	proof.close()
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST if closing else NOTIFICATION_APPLICATION_PAUSED)
	var saved: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	if living:
		check("living_lifecycle_still_snapshots_pose_hp_gold_" + label,
			_disk_feet(saved).distance_to(here) < 0.01 and float(saved.hp) == 19.0 and int(saved.state.gold) == 117,
			[_disk_feet(saved), float(saved.hp), saved.state.gold])
		check("living_lifecycle_rotates_valid_previous_primary_" + label,
			FileAccess.get_file_as_bytes(backup_path) == primary)
	else:
		check("dead_lifecycle_keeps_primary_and_backup_byte_exact_" + label,
			FileAccess.get_file_as_bytes(Game.SAVE_PATH) == primary
			and FileAccess.get_file_as_bytes(backup_path) == backup,
			[_disk_feet(saved), float(saved.hp), saved.state.gold])
		check("dead_lifecycle_is_not_a_respawn_choice_" + label,
			p.dead and Game.hp == 0.0 and int(Game.state["gold"]) == 117 and main.hud.death.visible
			and get_tree().paused and p.global_position.distance_to(here) < 0.01)
