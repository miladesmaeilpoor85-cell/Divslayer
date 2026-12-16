extends Node
## Real title clicks with disposable saves; control the first write failure only.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func check(label: String, ok: bool) -> void:
	failures += 0 if ok else 1
	print(("PASS " if ok else "FAIL ") + label)

func click(target: String) -> bool:
	if not is_instance_valid(main.menu):
		return false
	var button := main.menu.find_child(target, true, false) as Button
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev, true)
		await frames(2)
	return true

func begin(cls: String) -> bool:
	var opened := await click("NewGame")
	await frames(4)
	var selected := await click("Card_" + cls)
	await frames(4)
	var begun := await click("Begin")
	await frames(5)
	return opened and selected and begun and is_instance_valid(main.world) and Game.cls == cls

func overwrite_primary(text: String) -> bool:
	var file := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 720)
	Game.set_lang("en" if Game.has_arg("--en") else "fa")
	var which := "fault" if Game.has_arg("--fault") else ("retry" if Game.has_arg("--retry") else "fresh")
	var backup := Game.SAVE_PATH + ".bak"
	main.show_menu()
	await frames(9)
	if Game.has_arg("--reload"):
		if which == "fresh":
			check("fresh_title_does_not_offer_deleted_hero_after_corruption",
				not is_instance_valid(main.menu.find_child("Continue", true, false)))
			get_tree().quit(0 if failures == 0 else 1)
			return
		var expect_cls := "rogue" if which == "fault" else "mage"
		var reloaded := await click("Continue")
		check("fresh_title_recovery_returns_correct_hero",
			reloaded and is_instance_valid(main.world) and Game.cls == expect_cls and main.world.key == "village")
		get_tree().quit(0 if failures == 0 else 1)
		return

	check("isolated_empty_profile", not FileAccess.file_exists(Game.SAVE_PATH) and not FileAccess.file_exists(backup))
	if failures > 0:
		get_tree().quit(1)
		return
	var started := await begin("rogue")
	check("title_starts_original_rogue", started)
	if not started:
		get_tree().quit(1)
		return
	main._quit_to_title()
	await frames(9)
	var original := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var original_bak := FileAccess.get_file_as_string(backup)
	var old_save: Variant = Game.read_game_save(Game.SAVE_PATH)
	check("original_primary_and_backup_are_both_available",
		old_save is Dictionary and old_save.get("cls") == "rogue" and not original.is_empty() and not original_bak.is_empty())

	var temp := Game.SAVE_PATH + ".tmp"
	if which != "fresh":
		# FileAccess cannot open a directory for write, including as root.
		check("blocked_first_write_with_temp_directory", DirAccess.make_dir_absolute(temp) == OK)
	var replaced := await begin("mage")
	check("actual_title_confirms_replacement", replaced)
	if which != "fresh":
		check("failed_first_write_preserves_old_primary_exactly", FileAccess.get_file_as_string(Game.SAVE_PATH) == original)
		check("failed_first_write_preserves_old_backup_exactly", FileAccess.get_file_as_string(backup) == original_bak)
		check("fixture_unblocks_writes", DirAccess.remove_absolute(temp) == OK)
	if which == "fault":
		check("fault_recovery_uses_the_retained_backup", overwrite_primary("{\"v\":"))
		get_tree().quit(0 if failures == 0 else 1)
		return
	if which == "retry":
		main.notification(NOTIFICATION_APPLICATION_PAUSED)
	var latest: Variant = Game.read_game_save(Game.SAVE_PATH)
	check("first_successful_write_commits_new_mage", latest is Dictionary and latest.get("cls") == "mage")
	check("first_successful_write_never_retains_previous_hero_as_backup", not FileAccess.file_exists(backup))
	if which == "retry":
		main.notification(NOTIFICATION_APPLICATION_PAUSED)
		var fresh_backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(backup))
		check("next_ordinary_save_rotates_only_the_new_mage", fresh_backup is Dictionary and fresh_backup.get("cls") == "mage")
	check("second_fixture_corrupts_only_primary", overwrite_primary("{\"v\":"))
	get_tree().quit(0 if failures == 0 else 1)
