extends Node
## Exercise real title input/Continue autosave on an isolated profile, then
## corrupt only the disposable primary again to exercise the retained backup.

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
	var which := "class" if Game.has_arg("--bad-class") else "state"
	if Game.has_arg("--fresh-reload"):
		main.show_menu()
		await frames(9)
		var fresh := await click("Continue")
		check("a_new_process_continues_the_same_hero_after_two_bad_primaries",
			fresh and is_instance_valid(main.world) and Game.cls == "rogue" and main.world.key == "village")
		get_tree().quit(0 if failures == 0 else 1)
		return

	check("isolated_empty_profile", not FileAccess.file_exists(Game.SAVE_PATH))
	if failures > 0:
		get_tree().quit(1)
		return
	main.show_menu()
	await frames(9)
	var begun := await begin("rogue")
	check("real_new_game_starts_rogue", begun)
	if not begun:
		get_tree().quit(1)
		return
	var first := FileAccess.get_file_as_string(Game.SAVE_PATH)
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	var backup := Game.SAVE_PATH + ".bak"
	check("ordinary_autosave_rotates_the_previous_valid_checkpoint",
		not first.is_empty() and FileAccess.get_file_as_string(backup) == first)
	var before: Dictionary = Game.read_game_save(Game.SAVE_PATH)

	var old_bytes := FileAccess.get_file_as_string(backup)
	var bad: Dictionary = before.duplicate(true)
	if which == "class":
		bad["cls"] = "not-a-hero-class"
	else:
		bad["state"] = []
	check("fixture_replaces_only_primary_with_parseable_bad_" + which, overwrite_primary(JSON.stringify(bad)))
	# Build the same real title as a fresh launch, without triggering a save.
	main.world.queue_free()
	main.hud.queue_free()
	main.world = null
	main.player = null
	main.hud = null
	get_tree().paused = false
	main.show_menu()
	await frames(9)
	var recovered := await click("Continue")
	var current: Variant = Game.read_game_save(Game.SAVE_PATH)
	check("real_continue_recovers_same_class_and_purse", recovered and current is Dictionary
		and Game.cls == "rogue" and current.get("cls") == "rogue" and int(current.state.gold) == int(before.state.gold))
	check("continue_autosave_preserves_backup_byte_for_byte", FileAccess.get_file_as_string(backup) == old_bytes)
	check("second_disposable_primary_failure", overwrite_primary("{\"v\":2,"))
	main.world.queue_free()
	main.hud.queue_free()
	main.world = null
	main.player = null
	main.hud = null
	get_tree().paused = false
	main.show_menu()
	await frames(9)
	check("title_still_offers_continue_after_second_bad_primary",
		is_instance_valid(main.menu.find_child("Continue", true, false)))
	get_tree().quit(0 if failures == 0 else 1)
