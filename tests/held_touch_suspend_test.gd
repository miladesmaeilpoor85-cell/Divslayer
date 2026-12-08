extends Node
## Use actual viewport touches, with the lifecycle notification injected instead of OS suspension.

var passed := 0
var failed := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(label: String, ok: bool, detail: Variant = "") -> void:
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))
	passed += int(ok)
	failed += int(not ok)

func touch(id: int, p: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = p
	event.pressed = down
	event.canceled = canceled
	get_viewport().push_input(event, true)

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	var selected_lang := OS.get_environment("SUSPEND_TOUCH_LANG")
	var mirror := selected_lang == "en" or (selected_lang.is_empty() and OS.has_environment("TOUCH_EN"))
	Game.new_game("warrior")
	Game.set_lang("en" if mirror else "fa")
	Game.set_setting("left_hand", mirror)
	Game.set_setting("music", false)
	Game.set_setting("sound", false)
	Game.set_setting("ui", 1)
	Game.Tut.start()
	main.start_world()
	await frames(14)
	var p: Node = main.player
	var pad: Control = main.hud.pad
	var training: Node = main.world.training
	p.global_position = Vector2(498, 236)
	p.facing = "right"
	await frames(7)
	var xf: Transform2D = pad.get_global_transform_with_canvas()
	var attack: Vector2 = xf * pad.buttons()["attack"]["pos"]
	var block: Vector2 = xf * pad.buttons()["block"]["pos"]
	var stick := Vector2(pad.size.x * (.78 if mirror else .22), pad.size.y * .67)
	check("actual_village_training_with_mirrored_pad",training != null and Game.Tut.step()=="strike" and (pad.buttons()["attack"]["pos"].x<pad.size.x*.5)==mirror)
	var swings: int = p.swings
	for i in 3:
		touch(4, attack, true)
		touch(4, attack, false)
		await frames(36)
		check("native_light_strike_" + str(i+1),p.swings==swings+i+1 and int(Game.Tut.st()["hits"])==i+1,Game.Tut.st())
	check("actual_tutorial_step_is_heavy",Game.Tut.step()=="heavy",Game.Tut.step())
	swings=p.swings
	touch(4, attack, true)
	await frames(34)
	check("real_hold_has_visible_ready_charge",p.charging and p.hold_attack and p.charge>=p.HEAVY_AT and p.charge_fx.visible and p.swings==swings+1,[p.charge,p.swings])
	touch(7, xf*stick, true)
	var drag := InputEventScreenDrag.new()
	drag.index=7
	drag.position=xf*(stick+Vector2(18,0))
	get_viewport().push_input(drag,true)
	touch(8, attack, false, true)
	check("unrelated_cancel_preserves_charge_and_other_finger",p.charge_fx.visible and p.hold_attack and pad.held.get(4)=="attack" and pad.joy_id==7 and p.joy.x>.25)
	var start: Vector2 = p.global_position
	var before: int = p.swings
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	check("suspend_releases_all_gestures", pad.joy_id == -1 and pad.held.is_empty() and p.joy == Vector2.ZERO
		and not p.charging and not p.hold_attack and not p.charge_fx.visible, [pad.joy_id, p.joy, p.charge])
	var data: Variant = Game.read_game_save(Game.SAVE_PATH)
	check("suspend_checkpoint_keeps_feet", data is Dictionary
		and Vector2(float(data.state.x), float(data.state.y)).distance_to(start) < .015, [start, data.state.x, data.state.y])
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	await frames(14)
	check("no_unattended_movement_or_attack", p.global_position.distance_to(start) < .015 and p.swings == before,
		[start, p.global_position, p.swings])
	touch(7, drag.position, false)
	touch(4, attack, false)
	await frames(27)
	check("old_releases_do_not_fire_heavy", p.swings == before and Game.Tut.step() == "heavy", [p.swings, Game.Tut.step()])
	var moved_from: Vector2 = p.global_position
	touch(9, xf * stick, true)
	var new_drag := InputEventScreenDrag.new()
	new_drag.index = 9
	new_drag.position = drag.position
	get_viewport().push_input(new_drag, true)
	await frames(4)
	check("fresh_stick_still_moves", p.global_position.x > moved_from.x + .2)
	touch(9, new_drag.position, false)
	touch(6, block, true)
	await frames(1)
	check("fresh_guard_was_held", p.hold_block and p.blocking and pad.held.get(6) == "block")
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check("suspend_releases_held_guard", not p.hold_block and not p.blocking and pad.held.is_empty())
	touch(6, block, false)
	await frames(15)
	swings = p.swings
	touch(5, attack, true)
	touch(5, attack, false)
	await frames(18)
	check("fresh_attack_still_fires", p.swings == swings + 1 and not p.hold_attack)
	print("RESULT ", passed, " PASS ", failed, " FAIL")
	get_tree().quit(1 if failed > 0 else 0)
