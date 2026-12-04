extends Node
## Simulate a touch at the visible attack control, including HUD scale and mirroring.

var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func tap(main: Node, pos: Vector2, down: bool) -> void:
	var evt := InputEventScreenTouch.new()
	evt.index = 3
	evt.pressed = down
	evt.position = pos
	main.get_viewport().push_input(evt, true)

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	main.start_world()
	await frames(8)
	main.goto_map("village", Vector2(420, 525))
	await frames(15)
	var pad: Control = main.hud.pad
	var previous_scale: int = int(Game.settings.get("ui", 1))
	var previous_hand: bool = bool(Game.settings.get("left_hand", false))
	for spec in [[0, false], [1, false], [2, false], [0, true], [1, true], [2, true]]:
		var label := "%s_%s" % spec
		Game.set_setting("ui", spec[0])
		Game.set_setting("left_hand", spec[1])
		await frames(32)
		var center: Vector2 = pad.buttons()["attack"]["pos"]
		var shown: Vector2 = pad.get_global_transform_with_canvas() * center
		var swings: int = main.player.swings
		tap(main, shown, true)
		check("touch_reaches_the_visible_attack_button_" + label,
			pad.held.get(3, "") == "attack" and main.player.hold_attack, [center, shown])
		tap(main, shown, false)
		await frames(15)
		check("touch_releases_and_commits_one_swing_" + label,
			main.player.swings == swings + 1 and not main.player.hold_attack and not pad.held.has(3))
	Game.set_setting("ui", previous_scale)
	Game.set_setting("left_hand", previous_hand)
	get_tree().quit(1 if failures else 0)
