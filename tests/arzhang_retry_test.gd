extends Node
## Broken-a-fight regression using the real Arzhang rehearsal and a simulated touchscreen tap.
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail = null) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + name + " " + str(detail))

func tap(button: Button) -> void:
	var canvas_point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	var position := get_tree().root.get_final_transform() * canvas_point
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = position
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1600, 720)
	await frames(5)
	var entry := Button.new()
	add_child(entry)
	Game.practice_stage = "DuelQuickStart"
	await VisualPlaytest._duel(entry, "warrior")
	Game.v18()["seen"]["boss"] = true
	if main.hud.intro.on:
		main.hud.intro.finish()
	await frames(5)
	var boss: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	check("initial_rehearsal_uses_training_health",
		is_instance_valid(boss) and is_equal_approx(boss.max_hp, 480.0) and is_equal_approx(boss.hp, 288.0))
	if not is_instance_valid(boss):
		get_tree().quit(1)
		return
	Game.state["gold"] = 83
	Game.state["potions"] = 3
	Game.state["mana_potions"] = 2
	main._on_engage(boss)
	Game.state["potions"] = 0
	Game.state["mana_potions"] = 0
	var pad: Control = main.hud.pad
	var held_attack := InputEventScreenTouch.new()
	held_attack.index = 3
	held_attack.position = pad.get_global_transform_with_canvas() * pad.buttons()["attack"]["pos"]
	held_attack.pressed = true
	get_viewport().push_input(held_attack, true)
	check("attack_was_held_on_death", main.player.hold_attack and pad.held.has(3))
	main.player.invuln = 0.0
	main.player.take_hit(99999.0)
	await get_tree().create_timer(1.4, true, false, true).timeout
	var panel: Control = main.hud.death
	check("real_death_offers_free_rematch", panel.visible and panel.re_btn.visible and get_tree().paused
		and int(Game.state["gold"]) == 83)
	check("death_leaves_no_held_touch_or_joystick", pad.held.is_empty() and pad.joy_id == -1
		and not main.player.hold_attack and main.player.joy == Vector2.ZERO)
	if panel.visible:
		await tap(panel.re_btn)
	await frames(6)
	check("touch_button_starts_rematch", not panel.visible and not get_tree().paused and not main.player.dead,
		[panel.visible, get_tree().paused, main.player.dead])
	held_attack.pressed = false
	get_viewport().push_input(held_attack, true)
	await frames(2)
	check("releasing_old_finger_does_not_attack_after_rematch",
		not main.player.hold_attack and main.player._pending_attack.is_empty())
	boss = main.world.ysort.get_node_or_null("Enemy_boss")
	check("rematch_keeps_training_health_instead_of_story_health", is_instance_valid(boss)
		and is_equal_approx(boss.max_hp, 480.0) and is_equal_approx(boss.hp, 288.0),
		[boss.max_hp, boss.hp] if is_instance_valid(boss) else null)
	check("rematch_restores_health_and_both_potion_types_without_charging_gold", not main.player.dead
		and is_equal_approx(Game.hp, Game.max_hp()) and int(Game.state["gold"]) == 83
		and int(Game.state["potions"]) == 3 and int(Game.state["mana_potions"]) == 2,
		[Game.state["gold"], Game.state["potions"], Game.state["mana_potions"]])
	print("ARZHANG_RETRY_FAILURES ", failures)
	get_tree().quit(0 if failures == 0 else 1)
