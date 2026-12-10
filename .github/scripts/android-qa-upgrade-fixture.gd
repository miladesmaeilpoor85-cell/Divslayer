extends SceneTree
# Generated in the pinned old Godot project; never uploaded.
func _initialize() -> void:
	call_deferred("_seed")

func _seed() -> void:
	var game := root.get_node("/root/Game")
	var out := OS.get_environment("DIVSLAYER_UPGRADE_FIXTURE")
	if out.is_empty() or FileAccess.file_exists(game.SAVE_PATH):
		quit(1)
		return
	game.set_setting("lang", "fa")
	var project_main := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := project_main.instantiate()
	root.add_child(main)
	await process_frame
	main._on_start("rogue", false)
	game.elder_lines() # Old authored first conversation with Zal advances Q1.
	# Author an explicit QA position on the dry approach to the forest gate.
	main.goto_map("village", Vector2(765, 320))
	game.save_game()
	if game.cls != "rogue" or game.state.map != "village" or game.q(1) != "active" or game.quest_step("q1") != "forest_clues":
		quit(1)
		return
	for entry in [game.SAVE_PATH, game.SETTINGS_PATH]:
		var data := FileAccess.get_file_as_bytes(entry)
		var dest := FileAccess.open(out.path_join(entry.get_file()), FileAccess.WRITE)
		if data.is_empty() or dest == null:
			quit(1)
			return
		dest.store_buffer(data)
		dest.close()
	print("DIVSLAYER_ANDROID_UPGRADE_FIXTURE_PASS")
	quit(0)
