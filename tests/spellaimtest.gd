extends "res://tests/blocktest.gd"
## Send touch and key events through the real HUD and inspect the resulting projectiles.

const AIM_FINGER := 5

var pad: Control
var player: Node

func spell_button(button := "skill1") -> Vector2:
	return pad.get_global_transform_with_canvas() * (pad.buttons()[button]["pos"] as Vector2)

func drag(finger: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = finger
	ev.position = pos
	get_viewport().push_input(ev, true)

func cancel_touch(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = AIM_FINGER
	ev.position = pos
	ev.canceled = true
	get_viewport().push_input(ev, true)

func direction_of(index := 0) -> Vector2:
	var shots: Array = main.world.spells.shots
	return (shots[index]["v"] as Vector2).normalized() if shots.size() > index else Vector2.ZERO

func reset_casting() -> void:
	main.world.spells.shots.clear()
	player.caster.cds.clear()
	Game.mp = Game.max_mp()

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	player = await hero("mage", 10)
	pad = main.hud.pad
	var foe := dummy(player.global_position + Vector2(90, 0))
	var auto: Vector2 = (foe.center() - (player.global_position + Vector2(0, -17))).normalized()
	var start := spell_button()
	var end := start + Vector2.UP * 65.0
	var mana := Game.mp
	var casts: int = player.caster.casts
	touch(AIM_FINGER, start, true)
	check("touch_down_does_not_spend_mana", Game.mp == mana and player.caster.casts == casts)
	touch(AIM_FINGER, start + Vector2(3, -4), false)
	check("small_touch_uses_existing_auto_aim", direction_of().is_equal_approx(auto) and player.caster.casts == casts + 1)

	reset_casting()
	mana = Game.mp
	touch(AIM_FINGER, start, true)
	drag(AIM_FINGER, end)
	check("drag_sets_preview_without_spending_mana", pad._aim_dir == Vector2.UP and Game.mp == mana
		and main.world.spells.shots.is_empty())
	touch(6, spell_button(), true)
	touch(6, spell_button(), false)
	check("extra_touch_cannot_steal_the_aim", pad._aim_finger == AIM_FINGER and main.world.spells.shots.is_empty())
	touch(AIM_FINGER, end, false)
	check("drag_shoots_in_chosen_direction_despite_nearby_foe", direction_of() == Vector2.UP and pad._aim_finger == -1)
	check("release_spends_once_and_starts_existing_cooldown", player.caster.casts == casts + 2
		and is_equal_approx(Game.mp, mana - Skills.cost("bolt")) and player.caster.cd_left("bolt") > 0.0)
	touch(AIM_FINGER, start, true)
	touch(AIM_FINGER, end, false)
	check("gesture_respects_spell_cooldown", player.caster.casts == casts + 2)

	reset_casting()
	touch(AIM_FINGER, start, true)
	drag(AIM_FINGER, end)
	drag(AIM_FINGER, start)
	touch(AIM_FINGER, start, false)
	check("returning_to_the_deadzone_cancels_the_drag", main.world.spells.shots.is_empty() and pad._aim_finger == -1)

	for interruption in ["system_cancel", "pause", "focus_loss", "rebind", "map_change"]:
		reset_casting()
		casts = player.caster.casts
		touch(AIM_FINGER, start, true)
		drag(AIM_FINGER, end)
		match interruption:
			"system_cancel":
				cancel_touch(end)
			"pause":
				get_tree().paused = true
				await get_tree().process_frame
				await get_tree().process_frame
				get_tree().paused = false
			"focus_loss":
				pad.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"rebind":
				Game.bind_slot(0, "icelance")
			"map_change":
				main.goto_map("trial", Vector2(450, 520))
		touch(AIM_FINGER, end, false)
		check("interruption_discards_aim_" + interruption, player.caster.casts == casts
			and pad._aim_finger == -1 and main.world.spells.shots.is_empty())
		Game.bind_slot(0, "bolt")
	await frames(2)

	Game.state["gift_firewall"] = true
	Game.bind_slot(0, "firewall")
	Game.set_setting("left_hand", true)
	Game.set_setting("ui", 2)
	await get_tree().process_frame
	start = spell_button()
	var stick := pad.get_global_transform_with_canvas() * Vector2(pad.size.x - 105.0, pad.size.y - 100.0)
	touch(0, stick, true)
	drag(0, stick + Vector2.RIGHT * 45.0)
	touch(AIM_FINGER, start, true)
	drag(AIM_FINGER, start + Vector2.UP * 55.0)
	check("mirrored_large_hud_can_move_and_aim", player.joy.x > 0.4 and pad._aim_dir == Vector2.UP)
	touch(AIM_FINGER, start + Vector2.UP * 55.0, false)
	var middle := floori(float(Skills.SPELL["firewall"]["n"]) * 0.5)
	check("fire_fan_is_centered_on_the_selected_angle", main.world.spells.shots.size() == int(Skills.SPELL["firewall"]["n"])
		and direction_of(middle).is_equal_approx(Vector2.UP) and player.joy.x > 0.4)
	touch(0, stick, false)

	reset_casting()
	casts = player.caster.casts
	touch(AIM_FINGER, spell_button("skill2"), true)
	check("non_projectile_spells_still_cast_on_press", player.caster.casts == casts + 1 and pad._aim_finger == -1)
	touch(AIM_FINGER, spell_button("skill2"), false)
	check("non_projectile_release_does_not_repeat_the_cast", player.caster.casts == casts + 1)
	Game.bind_slot(0, "bolt")
	player.facing = "left"
	var key := InputEventKey.new()
	key.physical_keycode = KEY_1
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await frames(2)
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	check("keyboard_spell_needs_no_touch_gesture", direction_of() == Vector2.LEFT and player.caster.casts == casts + 2)

	print("SPELL_AIM_TEST_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
