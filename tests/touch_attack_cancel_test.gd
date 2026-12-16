extends Node
## Exercise the 2D tutorial post via actual viewport touch events.
## godot --headless --fixed-fps 60 --path . -- --test res://tests/touch_attack_cancel_test.gd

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
	var mirror := OS.has_environment("TOUCH_EN")
	var mode := OS.get_environment("TOUCH_RELEASE")
	if mode.is_empty():
		mode = "cancel"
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
	if mode=="paused_cancel":
		get_tree().paused=true
	var release := attack if mode!="outside" else (attack+Vector2(0,-95))
	var confirm := mode not in ["cancel","paused_cancel"]
	touch(4,release,false,not confirm)
	if mode=="paused_cancel":
		get_tree().paused=false
	check("owned_release_clears_ring_and_not_stick",not p.charge_fx.visible and not p.charging and not p.hold_attack and not pad.held.has(4) and pad.joy_id==7 and p.joy.x>.25)
	check("only_confirmed_release_can_queue_heavy",bool(p._pending_attack.get("heavy",false))==confirm,[mode,p._pending_attack.get("heavy",false)])
	await frames(3)
	check("movement_actually_continues_after_attack_release",p.global_position.x>start.x+.2,p.global_position)
	touch(7,drag.position,false,true)
	touch(4,release,false)
	await frames(27)
	check("canceled_joystick_releases_and_duplicate_attack_does_not_fire",pad.joy_id==-1 and p.joy==Vector2.ZERO and p.swings==swings+(2 if confirm else 1),p.swings)
	check("only_confirmed_heavy_advances_tutorial",Game.Tut.step()==("roll" if confirm else "heavy"),Game.Tut.step())
	touch(6,block,true)
	await frames(1)
	check("guard_was_held",p.hold_block and p.blocking and pad.held.get(6)=="block")
	touch(6,block,false,true)
	check("canceled_guard_still_releases",not p.hold_block and not p.blocking and not pad.held.has(6))
	print("RESULT ",passed," PASS ",failed," FAIL")
	get_tree().quit(1 if failed>0 else 0)
