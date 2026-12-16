extends "res://tests/crypt_inscription_handoff_test.gd"
## Walk the existing route and use Talk at the inscription, then route all test input
## through the real viewport. Non-primary buttons must not reveal, page or finish.

var ignored_button: MouseButton

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	for setting in ["sound", "music", "shake"]:
		Game.set_setting(setting, false)
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	Game.set_setting("compass", 1)
	main.start_world()
	await frames(9)
	for button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		ignored_button = button
		for spec in [["fa", false, "warrior"], ["en", true, "rogue"]]:
			await _route(spec)
	get_tree().quit(0 if fails.is_empty() else 1)

func _mouse(button: MouseButton, point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = point
		event.global_position = point
		event.pressed = down
		get_viewport().push_input(event, true)

func _let_debounce_expire(dialogue: Control) -> void:
	# Production uses wall-clock milliseconds, even under the fixed-fps test runner.
	var remaining := int(dialogue._block_until) - Time.get_ticks_msec()
	if remaining >= 0:
		OS.delay_msec(remaining + 1)

func finish_dialogue() -> void:
	var dialogue: Control = main.hud.dialogue
	var suffix := "_%s_button_%d" % [Game.lang, ignored_button]
	var p: Vector2 = dialogue.panel.get_global_rect().get_center()
	_let_debounce_expire(dialogue)
	var deadline: int = dialogue._block_until
	check("opens_with_text_still_typing" + suffix,
		dialogue.visible and dialogue.idx == 0 and not dialogue.typing_done())
	_mouse(ignored_button, p)
	check("nonprimary_does_not_reveal" + suffix,
		dialogue.visible and dialogue.idx == 0 and not dialogue.typing_done()
		and dialogue._block_until == deadline)
	# Valid left click must reveal text on the same page. Its release and an
	# immediate second click must not skip the freshly revealed page.
	if not dialogue.typing_done():
		_let_debounce_expire(dialogue)
		_mouse(MOUSE_BUTTON_LEFT, p)
		_mouse(MOUSE_BUTTON_LEFT, p)
	var primary_revealed: bool = dialogue.visible and dialogue.idx == 0 and dialogue.typing_done()
	check("text_revealed_without_double_advance" + suffix, primary_revealed)
	if not primary_revealed:
		await super.finish_dialogue()
		return
	_let_debounce_expire(dialogue)
	deadline = dialogue._block_until
	_mouse(ignored_button, p)
	check("nonprimary_does_not_page" + suffix,
		dialogue.visible and dialogue.idx == 0 and dialogue.typing_done()
		and dialogue._block_until == deadline)
	_let_debounce_expire(dialogue)
	if dialogue.visible and dialogue.idx == 0:
		_mouse(MOUSE_BUTTON_LEFT, p)
	check("primary_moves_to_second_page" + suffix, dialogue.visible and dialogue.idx == 1)
	if not dialogue.visible or dialogue.idx != 1:
		await super.finish_dialogue()
		return
	# Wait for the second page via a normal reveal action, not an internal page skip.
	_let_debounce_expire(dialogue)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.keycode = KEY_E
	key.pressed = true
	get_viewport().push_input(key, true)
	check("interact_key_reveals_second_page" + suffix, dialogue.visible and dialogue.idx == 1 and dialogue.typing_done())
	_let_debounce_expire(dialogue)
	deadline = dialogue._block_until
	_mouse(ignored_button, p)
	check("nonprimary_does_not_finish_or_clear_resume" + suffix,
		dialogue.visible and get_tree().paused and dialogue.idx == 1
		and dialogue._block_until == deadline and Game.quest_progress("q1").has("inscription_page"))
	_let_debounce_expire(dialogue)
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.position = p
	touch.pressed = true
	get_viewport().push_input(touch, true)
	touch = touch.duplicate()
	touch.pressed = false
	get_viewport().push_input(touch, true)
	check("explicit_touch_finishes_and_clears_resume" + suffix,
		not dialogue.visible and not get_tree().paused
		and not Game.quest_progress("q1").has("inscription_page"))
