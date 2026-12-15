extends Node
## Exercise the native Arzhang charge in the real campaign scene, with controlled
## approach geometry. The pose change must not change any observation here.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func lane_for(b: Node) -> Dictionary:
	for item in main.world.bossfx.tele:
		if item.get("en") == b and item.get("src") == "charge" and not item.get("done", false):
			return item
	return {}

func tap_roll() -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("dodge", {})
	if button.is_empty():
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await frames(1)
	return true

func attempt(phase: int, rolling: bool, tutorial: Dictionary = {}) -> Dictionary:
	Game.new_game("warrior")
	if not tutorial.is_empty():
		Game.state["tut"] = tutorial.duplicate(true)
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "boss_ready")
	Game.v18()["seen"]["boss"] = true
	main.player.revive()
	main.goto_map("dungeon", Vector2(415, 700))
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.type != "boss":
			foe.queue_free()
	await frames(5)
	var boss: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(boss):
		return {}
	boss.global_position = Vector2(700, 670)
	boss.ph = phase
	if phase == 2:
		boss.hp = boss.max_hp * 0.60
		boss.cd["pillars"] = 30.0
	boss.inv = 0.0
	boss.gcd = 0.0
	boss.busy = 0.0
	boss.bfx.clear()
	main.player.global_position = Vector2(475, boss.center().y + 17.0)
	main.player.invuln = 0.0
	main.player.dodge_cd = 0.0
	main.player.facing = "up"
	var original_rolls: int = main.player.rolls_n
	var lane := lane_for(boss)
	for i in 12:
		if not lane.is_empty():
			break
		await frames(1)
		lane = lane_for(boss)
	if lane.is_empty():
		return {}
	var duration: float = lane["total"]
	var width: float = lane["w"]
	var length: float = (lane["pos"] as Vector2).distance_to(lane["b"])
	var input_sent := false
	var elapsed := 0
	for i in 60:
		if rolling and not input_sent and float(lane.get("t", 0.0)) < 0.20:
			input_sent = await tap_roll()
			elapsed += 2
		if boss.motion.get("kind") == "dash":
			break
		await frames(1)
		elapsed += 1
	var release: bool = boss.motion.get("kind") == "dash"
	var velocity: Vector2 = boss.motion.get("v", Vector2.ZERO)
	await frames(30)
	var damage: float = float(boss.bfx.dmg_by.get("charge:dash", 0.0))
	return {"phase": phase, "rolling": rolling, "warning_time": duration, "warning_width": width, "warning_length": snappedf(length, 0.1),
		"warning_frames": elapsed, "released": release, "dash_speed": snappedf(velocity.length(), 0.1), "damage": damage,
		"rolls": main.player.rolls_n - original_rolls, "touch_sent": input_sent}

func run(m: Node) -> void:
	main = m
	await frames(2)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	main.start_world()
	await frames(5)
	var evidence := []
	for phase in [1, 2]:
		var stayed := await attempt(phase, false)
		var rolled := await attempt(phase, true)
		evidence.append(stayed)
		evidence.append(rolled)
		check("phase_%d_native_charge_releases" % phase,
			stayed.get("released", false) and rolled.get("released", false), stayed)
		check("phase_%d_warning_still_uses_original_time_and_width" % phase,
			is_equal_approx(float(stayed.get("warning_time", -1.0)), 0.72 if phase == 1 else 0.60)
			and stayed.get("warning_width") == 50.0 and rolled.get("warning_width") == 50.0)
		check("phase_%d_standing_hit_touch_roll_safe" % phase,
			stayed.get("damage", 0.0) > 0.0 and rolled.get("damage", -1.0) == 0.0 and rolled.get("rolls", 0) == 1, rolled)
	print("CHARGE_EVIDENCE " + JSON.stringify(evidence))
	get_tree().quit(0 if failures == 0 else 1)
