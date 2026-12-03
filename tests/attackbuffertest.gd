extends "res://tests/blocktest.gd"
## Exercise both input paths against the actual player and its attack animations.

func _attack_key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _key_tap() -> void:
	await frames(1)
	_attack_key(true)
	await frames(1)
	_attack_key(false)
	await frames(1)

func _touch_attack() -> void:
	var pad: Control = main.hud.pad
	var buttons: Dictionary = pad.buttons()
	var position: Vector2 = pad.get_global_transform_with_canvas() * buttons["attack"]["pos"]
	touch(7, position, true)
	touch(7, position, false)

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	await _keyboard_combo()
	await _touch_combo()
	await _interrupted_inputs()
	print("ATTACKBUFFERTEST_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _keyboard_combo() -> void:
	var player := await hero("mage")
	var prior_swings: int = player.swings
	await _key_tap()
	check("keyboard_light_attack_starts_immediately", player.swings == prior_swings + 1)
	for tick in 25:
		if player.atk_cd <= 0.09:
			break
		await frames(1)
	await _key_tap()
	check("early_keyboard_press_waits_for_recovery", player.swings == prior_swings + 1 and player.atk_cd > 0.0)
	await frames(10)
	check("released_keyboard_press_chains_the_combo", player.swings == prior_swings + 2 and player.combo == 1)
	await frames(30)
	check("buffered_keyboard_press_fires_once", player.swings == prior_swings + 2)

	_attack_key(true)
	await frames(34)
	_attack_key(false)
	await frames(2)
	check("held_keyboard_attack_still_releases_heavy", player.swings == prior_swings + 4
		and player.combo == 0 and not player.charging)

func _touch_combo() -> void:
	var player := await hero("warrior")
	player.refresh_look()
	player.atk_cd = 0.0
	player.combo_t = 0.0
	var prior_swings: int = player.swings
	_touch_attack()
	check("warrior_touch_keeps_the_authored_windup", player.swings == prior_swings and not player._pending_attack.is_empty())
	player.atk_cd = 0.0
	_touch_attack()
	_touch_attack()
	check("early_touch_taps_wait_for_the_pending_impact", player.swings == prior_swings
		and player._light_attack_remaining > 0.0 and not player.charging)
	await frames(33)
	check("extra_touch_taps_queue_only_one_followup", player.swings == prior_swings + 2 and player.combo == 1,
		[player.swings - prior_swings, player.combo])

func _interrupted_inputs() -> void:
	var player := await hero("mage")
	player.refresh_look()
	var prior_swings: int = player.swings
	player.atk_cd = 0.20
	await _key_tap()
	await frames(21)
	check("too_early_attack_expires", player.swings == prior_swings and player._light_attack_remaining == 0.0)

	var interruptions := {
		"dodge": player.dodge,
		"guard": player.block_start,
		"pause": func():
			get_tree().paused = true
			get_tree().paused = false,
		"focus_loss": player.notification.bind(NOTIFICATION_APPLICATION_FOCUS_OUT),
		"map_change": main.goto_map.bind("village", Vector2(433, 524)),
	}
	for name in interruptions:
		player.atk_cd = 0.08
		await _key_tap()
		var was_buffered: bool = player._light_attack_remaining > 0.0
		interruptions[name].call()
		await frames(17)
		check("buffer_clears_on_" + name, was_buffered and player.swings == prior_swings
			and player._light_attack_remaining == 0.0)
