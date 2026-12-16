extends Node
## Exercise the King's actual eruption and the HUD in phone-shaped viewports with audio off.
var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail = null) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + name + " " + str(detail))

func snapshot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("KING_SHOTS")
	if out != "":
		get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))

func run(m: Node) -> void:
	main = m
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("ui", 2)
	Game.new_game("warrior")
	main.start_world()
	await frames(5)
	var setup: Node = load("res://tests/bosstest.gd").new()
	setup.main = main
	add_child(setup)
	for locale in ["en", "fa"]:
		get_tree().root.size = Vector2i(1024, 576) if locale == "en" else Vector2i(1280, 576)
		Game.lang = locale
		var b: Node = await setup.arena("boss2")
		b.global_position = main.player.global_position + Vector2(210, 0)
		b.hp = b.max_hp * (0.25 if locale == "fa" else 0.9)
		b.ph = 3 if locale == "fa" else 1
		b.vent_t = 9999.0
		b.gcd = 0.0
		b.busy = 0.0
		b.cd["erupt"] = 0.0
		main.player.invuln = 9999.0
		await frames(6)
		var bar: Control = main.hud.boss_ui
		var fx: Node = main.world.bossfx
		check("muted_eruption_warning_" + locale, bar.showing()
			and bar.action_l.visible and bar.action_l.text == Game.t("Eruption incoming", "فوران نزدیک است")
			and fx.tele.size() == 1 and fx.waves.is_empty(), bar.name_l.text)
		await snapshot("warning_" + locale)
		var n := 0
		while fx.waves.is_empty() and n < 110:
			await frames(1)
			n += 1
		await get_tree().process_frame
		check("active_shockwave_dodge_prompt_" + locale, not fx.waves.is_empty() and b.vent > 0.0
			and bar.action_l.visible and bar.action_l.text == Game.t("Dodge the shockwaves", "از موج‌ها جاخالی بده"), bar.name_l.text)
		await snapshot("wave_" + locale)
		if locale == "fa":
			await frames(37)
			await get_tree().process_frame
			check("phase_three_waits_for_second_wave", not fx.waves.is_empty()
				and bar.action_l.visible and bar.action_l.text == "از موج‌ها جاخالی بده", bar.name_l.text)
		n = 0
		while not fx.waves.is_empty() and n < 140:
			await frames(1)
			n += 1
		await get_tree().process_frame
		check("exposed_core_prompt_after_waves_" + locale, b.vent > 0.0 and b.armor == false
			and bar.action_l.visible and bar.action_l.text == Game.t("Strike the core", "هسته را بزن"), bar.name_l.text)
		var screen_rect := get_viewport().get_visible_rect()
		var label: Label = bar.action_l
		var line: Rect2 = label.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, label.size)
		check("large_text_inside_narrow_hud_" + locale, screen_rect.encloses(line), line)
		var toast: Control = main.hud.notify.panel
		check("toast_does_not_cover_strike_instruction_" + locale, toast.modulate.a > 0.01
			and not line.intersects(toast.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, toast.size)))
		await snapshot("strike_" + locale)
		# No unrelated attacks while letting the real vent and heat recovery elapse.
		b.busy = 9999.0
		n = 0
		while (b.vent > 0.0 or not b.armor) and n < 650:
			await frames(1)
			n += 1
		await get_tree().process_frame
		check("strike_prompt_expires_with_exposed_core_" + locale, b.vent <= 0.0 and b.armor and not bar.action_l.visible
			and bar.name_l.text.ends_with(Game.t("magma armour", "زرهِ مذاب")), bar.name_l.text)
		if locale == "fa":
			# The final-phase ground vents have an independent timer and can be
			# spawned while the last full attack is still recorded as an eruption.
			fx.clear()
			b.last_move = "erupt"
			b.vent = 4.0
			b.vent_t = 0.0
			b.busy = 0.0
			b.gcd = 2.0
			await frames(6)
			await get_tree().process_frame
			var tags: Array = []
			for t in fx.tele:
				if t["kind"] == "circle" and t["r"] == 52.0:
					tags.append(t["src"])
			check("phase_three_ground_vents_keep_their_own_source", tags == ["vent", "vent"], tags)
			check("phase_three_ground_vents_do_not_fake_an_eruption", fx.waves.is_empty()
				and fx.move_cue(b, "erupt") == "" and bar.action_l.visible and bar.action_l.text == "هسته را بزن",
				[fx.move_cue(b, "erupt"), bar.action_l.text])
	print("KING_ERUPTION_FAILURES ", failures)
	get_tree().quit(0 if failures == 0 else 1)
