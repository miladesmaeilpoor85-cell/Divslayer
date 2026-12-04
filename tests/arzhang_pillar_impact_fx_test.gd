extends Node
## Check the column-local hit cue on the native boss crash path, not combat tuning.
var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func ck(name: String, pass_ok: bool, detail: Variant = "") -> void:
	print(("PASS " if pass_ok else "FAIL ") + name + " " + str(detail))
	if not pass_ok:
		failures += 1

func shot(folder: String, label: String) -> void:
	var spark := main.world.fx.get_node_or_null("ArzhangPillarSpark") as AnimatedSprite2D
	if spark:
		var sz := Vector2(32, 32)
		var xf := spark.get_global_transform_with_canvas()
		var effect_rect := Rect2(xf * (-sz * 0.5), xf * (sz * 0.5) - xf * (-sz * 0.5))
		var boss_bar: Control = main.hud.boss_ui.bar
		var ok := get_viewport().get_visible_rect().encloses(effect_rect)
		ok = ok and not boss_bar.get_global_rect().intersects(effect_rect)
		var pad: Control = main.hud.pad
		var pad_xf := pad.get_global_transform_with_canvas()
		for btn: Dictionary in pad.buttons().values():
			var center: Vector2 = pad_xf * btn["pos"]
			var radius: Vector2 = Vector2.ONE * float(btn["r"]) * pad_xf.get_scale()
			ok = ok and not Rect2(center - radius, radius * 2.0).intersects(effect_rect)
		ck("spark_clear_" + label, ok, [effect_rect, boss_bar.get_global_rect()])
	else:
		ck("spark_present_at_" + label, false)
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	ck("screenshot_" + label, im.get_size() == Vector2i(1280, 576)
		and im.save_png(folder.path_join(label + ".png")) == OK, im.get_size())

func run(m: Node) -> void:
	main = m
	var folder := OS.get_environment("DIVSLAYER_SPARK_SHOTS")
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.Tut.skip()
	var language := "en" if OS.get_environment("DIVSLAYER_TEST_LANGUAGE") == "en" else "fa"
	var left := OS.get_environment("DIVSLAYER_TEST_LEFT") == "1"
	Game.set_lang(language)
	Game.set_setting("left_hand", left)
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "boss_ready")
	Game.v18()["seen"]["boss"] = true
	main.start_world()
	await frames(5)
	main.quiet_until = main.clock + 10.0 # compare settled combat, not the entry banner
	main.goto_map("dungeon", Vector2(640, 748))
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.type != "boss":
			foe.queue_free()
	await frames(5)
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	ck("native_arzhang_loaded", is_instance_valid(b))
	if not is_instance_valid(b):
		get_tree().quit(1)
		return
	var p: Node = main.player
	p.cam.position_smoothing_enabled = false
	b.set_physics_process(false)
	b.engaged = true
	b.gcd = 999.0
	b.ph = 2
	b.bfx.clear()
	b.global_position = Vector2(612, 654)
	p.global_position = Vector2(648, 748)
	var pillar: Node = main.world.spawn_arena("gravepillar", Vector2(672, 654),
		{"hp": 45, "owner": b, "col": Color(0.72, 0.56, 1.0)})
	b.pillars = [pillar]
	b.shield = 1
	await frames(48) # let the pillar creation particles clear before comparison
	if main.hud.intro.on:
		main.hud.intro.finish()
	await frames(24)
	ck("intro_not_occluding_impact", not main.hud.intro.visible and not main.hud.boss_ui.banner_showing())
	var attack: Dictionary = main.hud.pad.buttons().get("attack", {})
	var ax: Vector2 = attack.get("pos", Vector2.ZERO)
	ck("real_locale_and_handedness", Game.lang == language and not attack.is_empty()
		and ((ax.x < main.hud.pad.size.x * 0.5) == left), [Game.lang, left, ax, attack.get("label", "")])
	var hp_before: float = Game.hp
	var x0: float = b.global_position.x
	var pillar_center: Vector2 = pillar.center()
	seed(8127)
	b._dash(0.0, 7.6, 0.9, 1.3)
	var resolved := false
	for i in 12:
		await frames(1)
		resolved = b._motion_step(1.0 / 60.0)
		if resolved:
			break
	b.motion.clear()
	var fx_anchor: Vector2 = b.get_canvas_transform() * b.center()
	ck("native_dash_breaks_only_fixture_pillar", resolved and pillar.dead and b.global_position.x > x0)
	ck("native_stagger_and_no_damage", b.staggered > 0.0 and is_equal_approx(hp_before, Game.hp))
	ck("contact_visible_in_mobile_frame", get_viewport().get_visible_rect().has_point(fx_anchor), fx_anchor)
	print("CORE " + JSON.stringify({"hp": Game.hp, "stagger": b.staggered, "anchor": [fx_anchor.x, fx_anchor.y],
		"pillar": [pillar_center.x, pillar_center.y], "pillar_dead": pillar.dead, "position": [b.position.x, b.position.y]}))
	var effect := main.world.fx.get_node_or_null("ArzhangPillarSpark") as AnimatedSprite2D
	ck("effect_uses_pillar_not_boss_position", effect != null and effect.is_playing()
		and effect.global_position.is_equal_approx(pillar_center)
		and not effect.global_position.is_equal_approx(b.center()))
	ck("matches_previous_impact_duration", effect != null
		and is_equal_approx(float(effect.sprite_frames.get_frame_count("default"))
			/ (effect.sprite_frames.get_animation_speed("default") * effect.get_playing_speed()), 0.5))
	b.set_physics_process(true)
	await shot(folder, "1-impact")
	await frames(4)
	await shot(folder, "2-early")
	await frames(6)
	await shot(folder, "3-fade")
	await frames(45)
	ck("pooled_sprite_inactive_after_impact", effect != null and not effect.is_playing() and not effect.visible)
	b.set_physics_process(false)
	b.global_position = Vector2(float(b.box.x) * 0.5, 654.0)
	b._dash(PI, 7.6, 0.9, 1.3)
	await frames(1)
	var wall_result: bool = b._motion_step(1.0 / 60.0)
	ck("native_wall_crash_still_staggers_without_new_effect",
		wall_result and is_equal_approx(b.staggered, 3.2) and is_equal_approx(Game.hp, hp_before)
		and effect != null and not effect.visible)
	var manual: Node = main.world.spawn_arena("gravepillar", Vector2(672, 654),
		{"hp": 45, "owner": b, "col": Color(0.72, 0.56, 1.0)})
	manual.hurt(manual.hp + 1.0, true, Vector2.ZERO)
	ck("manual_pillar_break_does_not_use_charge_effect", manual.dead and effect != null and not effect.visible)
	var later: Node = main.world.spawn_arena("gravepillar", Vector2(672, 654),
		{"hp": 45, "owner": b, "col": Color(0.72, 0.56, 1.0)})
	b.global_position = Vector2(612, 654)
	b._dash(0.0, 7.6, 0.9, 1.3)
	for i in 12:
		await frames(1)
		if b._motion_step(1.0 / 60.0):
			break
	ck("subsequent_charge_reuses_same_renderer", later.dead and effect != null and effect.visible
		and main.world.fx.get_node_or_null("ArzhangPillarSpark") == effect)
	get_tree().quit(1 if failures else 0)
