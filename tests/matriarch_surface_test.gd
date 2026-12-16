extends Node
## Trigger the story Sorceress's native dive and test its final locked warning.

const Fixture = preload("res://tests/bosstest.gd")
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func tap_roll(main: Node) -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("dodge", {})
	if button.is_empty():
		return false
	var pos: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var evt := InputEventScreenTouch.new()
		evt.index = 3
		evt.position = pos
		evt.pressed = down
		get_viewport().push_input(evt, true)
		await frames(1)
	return true

func shot(label: String) -> void:
	var out := OS.get_environment("MATRIARCH_DIVE_SHOTS")
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("shake", false)
	main.start_world()
	await frames(6)
	var setup := Fixture.new()
	add_child(setup)
	setup.main = main
	var outcomes := {}
	for phase: int in [1, 3]:
		var losses := []
		for probe: int in [76, 84, 90, 0]:
			var b: Node = await setup.arena("matriarch", true, false)
			if not is_instance_valid(b):
				check("story_matriarch_exists", false)
				get_tree().quit(1)
				return
			var p: Node = main.player
			p.cam.position_smoothing_enabled = false
			b.global_position = Vector2(680, 158)
			p.global_position = Vector2(775, 136)
			b.ph = phase
			if phase == 3:
				b.hp = b.max_hp * 0.18
			b.gcd = 0.0
			b.busy = 0.0
			b.motion = {}
			b.cd.clear()
			b.bfx.clear()
			p.invuln = 0.0
			var t: Dictionary = {}
			var motion_started := false
			for i in 145:
				if b.motion.get("kind") == "dive" and b.shadow_on:
					motion_started = true
				for cw in b.bfx.tele:
					if cw.get("en") == b and cw.get("src") == "dive" and cw.get("kind") == "circle":
						t = cw
						break
				if not t.is_empty():
					break
				await frames(1)
			var label := "%d_%d" % [phase, probe]
			check("native_dive_locks_warning_phase_" + label, motion_started and not t.is_empty() and b.cloaked
				and is_equal_approx(t.get("total", 0.0), 0.56 if phase == 3 else 0.68),
				[t.get("r"), t.get("total")])
			if t.is_empty():
				get_tree().quit(1)
				return
			if probe == 84:
				var visible_r := float(b.bfx.call("_circle_warning_radius", t)) if b.bfx.has_method("_circle_warning_radius") else float(t["r"])
				check("visible_surface_warning_covers_the_existing_88_radius_phase_%d" % phase,
					is_equal_approx(visible_r, 88.0) and is_equal_approx(float(t["r"]), 80.0), visible_r)
			var hp := Game.hp
			# Place the player's collision reference at a known point after the shadow locks.
			var center: Vector2 = t["pos"]
			p.global_position = center + Vector2(probe, 12.0)
			await frames(2)
			check("locked_warning_gives_advance_notice_" + label, t["pos"] == center
				and is_equal_approx(Game.hp, hp))
			if probe == 84:
				await shot("annulus_phase_%d" % phase)
			if probe == 0:
				p.joy = Vector2.LEFT
				var rolls: int = p.rolls_n
				check("native_touch_roll_fires_phase_%d" % phase, await tap_roll(main) and p.rolls_n == rolls + 1)
				p.joy = Vector2.ZERO
			for i in 56:
				if not b.cloaked:
					break
				await frames(1)
			var impact: float = float(b.bfx.dmg_by.get("dive", 0.0))
			check("surfacing_still_opens_counter_window_" + label, not b.cloaked and b.dazed > 0.0)
			losses.append(impact)
		outcomes[phase] = losses
		check("live_damage_at_76_84_90_and_touch_roll_phase_%d" % phase, losses[0] > 0.0
			and losses[0] == losses[1] and losses[2] == 0.0 and losses[3] == 0.0, losses)
	var legacy: Dictionary = main.world.bossfx.circle(Vector2.ZERO, 44.0, 1.0, Color.WHITE, func(_t): pass)
	check("other_warnings_keep_their_original_radius",
		is_equal_approx(main.world.bossfx._circle_warning_radius(legacy), 44.0))
	main.world.bossfx.clear()
	print("MATRIARCH_OUTCOMES ", outcomes)
	get_tree().quit(1 if failures else 0)
