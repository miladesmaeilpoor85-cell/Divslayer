extends "res://tests/clue_touch_layout_test.gd"
## Match the authored Frostvale pack and its earlier registered aim conflict.

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	var cls := OS.get_environment("DIVSLAYER_SIGNATURE_CLASS")
	var mode := OS.get_environment("DIVSLAYER_SIGNATURE_MODE")
	if cls not in ["warrior", "rogue"]:
		get_tree().quit(2)
		return
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("en" if cls == "rogue" else "fa")
	Game.set_setting("left_hand", cls == "rogue")
	for key in ["music", "sound", "shake"]:
		Game.set_setting(key, false)
	Game.set_setting("fx", 0)
	Game.set_setting("ui", 1)
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true}
	Game.state["level"] = 10
	Game.state["weapon"] = 3
	Game.state["armor"] = 2
	main.start_world()
	main.player.revive()
	Game.hp = Game.max_hp()
	seed(78)
	main.goto_map("frostvale", Vector2(606, 286))
	await frames(50)
	var p: Node = main.player
	var target := Vector2(619, 219)
	for i in 80:
		if p.dead or p.global_position.distance_to(target) < 11.0:
			break
		p.joy = (target - p.global_position).normalized()
		await frames(1)
	p.joy = Vector2.ZERO
	var mage: Node = null
	var enemies: Array = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.world != main.world or enemy.dead:
			continue
		if enemy.type == "rimewraith" and enemy.global_position.x > 500.0:
			mage = enemy
		if enemy.type in ["rimewraith", "frostwolf"]:
			enemies.append(enemy)
	if not is_instance_valid(mage):
		get_tree().quit(1)
		return
	var before := {}
	for enemy in enemies:
		before[enemy] = enemy.hp
	var origin: Vector2 = p.global_position + Vector2(0, -17)
	var direction: Vector2 = (mage.center() - origin).normalized()
	var reach := 380.0 if cls == "rogue" else 230.0
	var nearest: Node = p.caster.nearest(origin, reach)
	var counter: int = p.sig_uses
	var mana: float = Game.mp
	var starting_stamina: float = p.stamina
	var input := await _press_intent(direction, cls == "rogue", mode)
	var got: Vector2 = input["joy"]
	var paid: float = input["stamina"]
	var expected_cost := 15.0 if cls == "warrior" else 12.0
	var affected := []
	for i in 36:
		for enemy in before.keys():
			if is_instance_valid(enemy) and (enemy.hp < before[enemy] or enemy.has_status("stun")):
				if enemy.type not in affected:
					affected.append(enemy.type)
		await frames(1)
	var dot: float = got.normalized().dot(direction)
	var nearest_kind: String = nearest.type if is_instance_valid(nearest) else ""
	var old_baseline := OS.has_environment("DIVSLAYER_SIGNATURE_BASELINE")
	var expect_mage := not old_baseline and mode == "held"
	print("SIGNATURE_AIM ", cls, " ", mode, " ", JSON.stringify({"stick": got.length(), "dot": dot,
		"idle_nearest": nearest_kind, "effects": affected, "uses": p.sig_uses - counter,
		"stamina_before": starting_stamina, "stamina_paid": paid, "mana_before": mana, "mana_after": Game.mp}))
	check("same_crowd_nearest_is_wolf", nearest_kind == "frostwolf")
	check("native_two_finger_input_reaches_game", p.sig_uses == counter + 1 and
		((mode == "idle" and got == Vector2.ZERO) or (mode != "idle" and dot > 0.99)), mode)
	check("signature_cost_unchanged", is_equal_approx(paid, expected_cost) and is_equal_approx(mana, Game.mp))
	check("intent_override_only_with_strong_held_stick",
		affected.has("rimewraith") and not affected.has("frostwolf") if expect_mage else
		affected.has("frostwolf") and not affected.has("rimewraith"), affected)
	get_tree().quit(1 if failures else 0)

func _press_intent(dir: Vector2, left_hand: bool, mode: String) -> Dictionary:
	var p: Node = main.player
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("shove", {})
	if action.is_empty():
		return {"joy": Vector2.ZERO, "stamina": 0.0}
	var xf: Transform2D = pad.get_global_transform_with_canvas()
	var home := Vector2(pad.size.x * (0.78 if left_hand else 0.22), pad.size.y * 0.69)
	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = xf * (home + dir * (60.0 if mode == "held" else 18.0))
	if mode != "idle":
		_touch(7, xf * home, true)
		get_viewport().push_input(drag, true)
	var got: Vector2 = p.joy
	var button: Vector2 = xf * action["pos"]
	var stamina: float = p.stamina
	_touch(8, button, true)
	var paid: float = stamina - p.stamina
	await frames(1)
	_touch(8, button, false)
	if mode != "idle":
		_touch(7, drag.position, false)
	return {"joy": got, "stamina": paid}

func _touch(idx: int, pos: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = idx
	event.position = pos
	event.pressed = down
	get_viewport().push_input(event, true)
