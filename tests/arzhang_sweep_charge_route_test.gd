extends "res://tests/crypt_inscription_handoff_test.gd"
## Follow the actual inscription route; isolate the boss from Crypt roamers
## in the parent fixture. Never reposition the hero or set any boss state
## between starting the encounter and the release of its next attack.

func _route(spec: Array) -> void:
	await super._route(spec)
	var loc: String = spec[0]
	var p: Node = main.player
	var boss: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(boss):
		check("arzhang_alive_" + loc, false)
		return
	var pad: Control = main.hud.pad
	check("no_clear_fill_before_the_charge_" + loc, pad._arzhang_charge().is_empty())
	var before: float = Game.hp
	var sweep := {}
	var charge := {}
	var sweep_frame := -1
	var retreat_frames := 0
	for i in 200:
		for cue in boss.bfx.tele:
			if cue.get("en") != boss or cue.get("done", false):
				continue
			if cue.get("src") == "sweep" and sweep.is_empty():
				sweep = cue
				sweep_frame = i
			elif cue.get("src") == "charge":
				charge = cue
		if not charge.is_empty():
			break
		# Retreat from the sweeping edge, then stop once at charge distance.
		if sweep_frame >= 0 and i - sweep_frame >= 10 and p.pc().distance_to(boss.center()) < 158.0:
			p.joy = (p.pc() - boss.center()).normalized()
			retreat_frames += 1
		else:
			p.joy = Vector2.ZERO
		await frames(1)
	p.joy = Vector2.ZERO
	check("sweep_then_native_charge_" + loc, not sweep.is_empty() and not charge.is_empty()
		and sweep.get("done", false) and is_equal_approx(Game.hp, before),
		[retreat_frames, Game.hp, boss.moves, p.global_position, boss.global_position])
	if charge.is_empty():
		return
	var charge_cue: Dictionary = pad._arzhang_charge()
	var focus: PackedVector2Array = pad._arzhang_charge_focus(charge_cue)
	var specs: Dictionary = pad.buttons()
	var cleared: Array[String] = []
	for name: String in specs:
		if pad._charge_clears_fill(name, specs[name], false, "", focus):
			cleared.append(name)
	check("clear_fill_only_under_charge_start_" + loc, charge_cue == charge and focus.size() == 3
		and ("block" in cleared if not bool(spec[1]) else cleared.is_empty()), cleared)
	check("dodge_pressed_and_teaching_styles_are_preserved_" + loc,
		not pad._charge_clears_fill("dodge", specs["dodge"], false, "", focus)
		and not pad._charge_clears_fill("block", specs["block"], true, "", focus)
		and not pad._charge_clears_fill("block", specs["block"], false, "block", focus))
	var hud: Control = main.hud.boss_ui
	var is_control := OS.has_environment("ARZHANG_CHARGE_CONTROL")
	var expected := Game.t("Move sideways out of the charge lane", "به پهلو از مسیر یورش بیرون برو")
	var label_frames := 0
	var left_lane := false
	var requested_roll := false
	var crossed_before_release := false
	var dash_released := false
	var rolls_before: int = p.rolls_n
	var axis: Vector2 = (charge["b"] - charge["pos"]).normalized()
	var side := axis.orthogonal()
	# Prefer the open direction; the other side can face the Crypt wall.
	var left_clear := _clearance(p, side)
	var right_clear := _clearance(p, -side)
	if right_clear > left_clear:
		side = -side
	print("NATIVE_CHARGE ", loc, " ", [p.global_position, charge.get("pos"), charge.get("b"), sweep_frame, retreat_frames, left_clear, right_clear])
	for i in 100:
		var live: bool = not charge.get("done", false)
		if live and hud.action_l.is_visible_in_tree() and hud.action_l.text == expected \
				and get_viewport().get_visible_rect().encloses(hud.action_l.get_global_rect()):
			label_frames += 1
		if live and i == 7:
			await _capture(loc)
		if live and i >= 16 and not requested_roll and not is_control:
			requested_roll = true
			await _touch_side_roll(side, bool(spec[1]))
		if not boss.bfx.in_lane(charge):
			left_lane = true
			if live:
				crossed_before_release = true
		if boss.motion.get("kind") == "dash":
			dash_released = true
		await frames(1)
	check("clear_fill_ends_after_charge_release_" + loc, pad._arzhang_charge().is_empty())
	var damage: float = boss.bfx.dmg_by.get("charge:dash", 0.0)
	check("charge_readable_in_live_hud_" + loc, label_frames >= 10,
		[label_frames, expected])
	check("charge_duration_and_release_unchanged_" + loc, dash_released
		and is_equal_approx(float(charge.get("total", 0.0)), 0.72) and charge.get("w") == 50.0)
	check("charge_reaction_matches_practice_" + loc,
		(damage > 0.0 and p.rolls_n == rolls_before) if is_control else
		(requested_roll and crossed_before_release and left_lane and damage == 0.0 and p.rolls_n == rolls_before + 1),
		[is_control, crossed_before_release, damage, before - Game.hp, p.rolls_n - rolls_before])

func _clearance(p: Node, direction: Vector2) -> float:
	var ob := KinematicCollision2D.new()
	return ob.get_travel().length() if p.test_move(p.global_transform, direction * 92.0, ob) else 92.0

func _touch_side_roll(direction: Vector2, left_hand: bool) -> void:
	var pad: Control = main.hud.pad
	var xf: Transform2D = pad.get_global_transform_with_canvas()
	var button: Dictionary = pad.buttons().get("dodge", {})
	if button.is_empty():
		return
	var home := Vector2(pad.size.x * (0.78 if left_hand else 0.22), pad.size.y * 0.69)
	_touch(6, xf * home, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 6
	drag.position = xf * (home + direction * 60.0)
	get_viewport().push_input(drag, true)
	_touch(7, xf * button["pos"], true)
	await frames(1)
	_touch(7, xf * button["pos"], false)
	_touch(6, xf * (home + direction * 60.0), false)

func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = pos
	t.pressed = pressed
	get_viewport().push_input(t, true)

func _capture(loc: String) -> void:
	var dir := OS.get_environment("ARZHANG_TRANSFER_SHOTS")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(loc + ".png"))
