extends "res://tests/shrinetest.gd"
## Run with --en for mirrored controls. Stage the far bank and freeze AI.
var hints: Array[String] = []

func collect(node: Node) -> void:
	if node.get_child_count() and node.get_child(0) is Label:
		var msg: String = node.get_child(0).text
		if "Toads" in msg or "وزغ" in msg:
			hints.append(msg)

func step_onto_plate() -> void:
	var pad: Control = main.hud.pad
	var xf := pad.get_global_transform_with_canvas()
	var stick := Vector2(pad.size.x * (.78 if Game.lang == "en" else .22), pad.size.y * .67)
	var down := InputEventScreenTouch.new()
	down.index = 7
	down.position = xf * stick
	down.pressed = true
	get_viewport().push_input(down, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = xf * (stick + Vector2(38, 0))
	get_viewport().push_input(drag, true)
	await frames(14)
	var up := InputEventScreenTouch.new()
	up.index = 7
	up.position = drag.position
	up.pressed = false
	get_viewport().push_input(up, true)
	await frames(65)

func run(m: Node) -> void:
	main = m
	var en := Game.has_arg("--en")
	get_tree().root.size = Vector2i(1280, 576) if en else Vector2i(854, 400)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("en" if en else "fa")
	Game.set_setting("left_hand", en)
	Game.set_setting("music", false)
	Game.set_setting("sound", false)
	main.start_world()
	await frames(36)
	var sh := await enter("shrine_tides")
	still_foes()
	main.world.fx.texts.child_entered_tree.connect(collect)
	var plate: Dictionary = sh.by_id["p0"]
	var edge: Vector2 = plate.rect.get_center() + Vector2(-36, 4)
	for left in [3, 2, 0]:
		var count := hints.size()
		await stand(edge, 8)
		if left == 2:
			get_tree().get_first_node_in_group("enemies").hurt(99999.0, false, Vector2.ZERO)
			await frames(24)
		elif left == 0:
			await kill_foes()
		check("off_plate_%d" % left, not sh.pressed(plate) and not sh.door_open and sh.alive_foes() == left and hints.size() == count)
		await step_onto_plate()
		check("gate_%d" % left, sh.pressed(plate) and sh.door_open == (left == 0), main.player.global_position - edge)
		if left:
			var prefix := ("Toads left: " if en else "وزغ‌های باقی‌مانده: ") + Game.num(left)
			check("one_hint_%d" % left, hints.size() == count + 1 and hints.back().begins_with(prefix), hints.duplicate())
		else:
			check("no_hint_on_open", hints.size() == count)
	var altar = obj(sh, "altar")
	await stand(altar.rect.end + Vector2(-18, 30))
	var before := int(Game.state.gold)
	main._on_interact(altar.node)
	await frames(3)
	check("altar_reward", Game.state.gold >= before + 260 and main.hud.dialogue.choosing())
	if main.hud.dialogue.choosing():
		main.hud.dialogue._block_until = 0
		main.hud.dialogue._pick(0)
		await frames(6)
		var paid := int(Game.state.gold)
		main._on_interact(altar.node)
		await frames(3)
		check("no_second_reward", Game.shrine_done("shrine_tides") and Game.state.gold == paid and not main.hud.dialogue.choosing())
	print("TIDES_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
