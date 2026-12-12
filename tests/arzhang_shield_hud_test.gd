extends "res://tests/crypt_inscription_handoff_test.gd"
## Verify the shield choices in gameplay for players who skip the text and
## for a pre-staging save loaded through the real Continue handler.

func _route(spec: Array) -> void:
	var locale: String = spec[0]
	if locale == "fa":
		await super._route(spec)  # advance without waiting to read the lesson
	else:
		await _continue_v1(spec)
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(b) or not b.engaged:
		check("arzhang_currently_engaged_" + locale, false)
		return
	var ui: Control = main.hud.boss_ui
	var p: Node = main.player
	var hint := Game.t("Break for mana or lure a charge for +1s", "شکستن برای مانا یا یورش برای گیجی بیشتر")
	check("shield_advice_only_when_needed_" + locale, b.shield == 0 and not ui.action_l.visible)
	# Let the current boss choose its genuine phase-II pillar move.
	b.hp = b.max_hp * (float(b.cfg.phases[0]) + float(b.cfg.phases[1])) * 0.5
	for i in 190:
		if b.pillars.size() == 3:
			break
		await frames(1)
	await frames(3)
	check("story_shield_offers_both_counters_without_inscription_" + locale,
		b.ph == 2 and b.shield == 3 and hint == ui.action_l.text and ui.action_l.visible
		and Game.num(3) in ui.name_l.text,
		[ui.name_l.text, ui.action_l.text])
	var screen := get_viewport().get_visible_rect()
	check("shield_caption_fits_mobile_frame_" + locale,
		ui.action_l.get_line_count() == 1 and screen.encloses(ui.action_l.get_global_rect()))
	await _shot(locale)
	# Only exercise priority here; combat geometry is covered by the native
	# warning and pillar suites. The warning uses the real BossFX lane.
	b.gcd = 999.0
	b.set_physics_process(false)
	var before: Vector2 = p.pc()
	var lane: Dictionary = b.bfx.lane(before - Vector2(70, 0), before + Vector2(70, 0), 50.0, 0.72,
		Color.RED, func(_t): pass, b)
	lane["src"] = "charge"
	await frames(3)
	check("active_charge_warning_overrides_shield_help_" + locale,
		ui.action_l.text == Game.t("Move sideways out of the charge lane", "به پهلو از مسیر یورش بیرون برو")
		and Game.num(3) in ui.name_l.text)
	lane["done"] = true
	await frames(3)
	check("shield_help_returns_after_charge_warning_" + locale, ui.action_l.text == hint)
	var bar_before: Rect2 = ui.bar.get_global_rect()
	var health_before: Rect2 = ui.hp.get_global_rect()
	# Suppress only the guidance row between mark release and pillar response.
	# Movement/hit testing uses the native encounter in the visual fixture.
	b._dash(0.0, 7.6, 0.9, 1.3)
	await frames(4)
	check("shield_row_collapses_without_moving_hp_during_dash_" + locale,
		not ui.action_l.visible and ui.bar.get_global_rect().size.y < bar_before.size.y
		and health_before.is_equal_approx(ui.hp.get_global_rect()) and Game.num(3) in ui.name_l.text)
	b.motion.clear()
	b.pillar_impact_cue_until = b.fight_t + 0.45
	await frames(4)
	check("shield_row_does_not_cover_pillar_impact_" + locale, not ui.action_l.visible and ui.hp.is_visible_in_tree())
	b.pillar_impact_cue_until = b.fight_t
	await frames(4)
	check("shield_help_returns_after_impact_" + locale, ui.action_l.visible and ui.action_l.text == hint
		and health_before.is_equal_approx(ui.hp.get_global_rect()))
	b.pillars[0].hurt(9999.0, false, Vector2.ZERO)
	b.shield = b._alive_pillars()
	await frames(3)
	check("spent_choice_not_advertised_" + locale, b.first_pillar_spent and b.shield == 2
		and ui.action_l.text == Game.t("Break pillars or lure a charge into one", "ستون‌ها را بشکن یا یورش را به یکی بکشان"))
	b.staggered = 1.0
	await frames(3)
	check("stagger_with_two_shields_targets_next_pillar_" + locale, ui.action_l.visible
		and ui.action_l.text == Game.t("Staggered · Break the next pillar", "گیج است، ستون بعدی را بشکن")
		and ui.action_l.get_line_count() == 1 and Game.num(2) in ui.name_l.text)
	for pillar in b.pillars:
		if is_instance_valid(pillar):
			pillar.hurt(9999.0, false, Vector2.ZERO)
	b.staggered = 1.0
	b.set_physics_process(true)
	await frames(3)
	check("last_pillar_clears_shield_help_during_stagger_" + locale,
		b.shield == 0 and not ui.action_l.visible and Game.t("Strike now", "اکنون ضربه بزن") in ui.name_l.text)

func _continue_v1(spec: Array) -> void:
	Game.set_lang(spec[0])
	Game.set_setting("left_hand", spec[1])
	main._quit_to_title()
	await frames(5)
	Game.new_game(spec[2])
	Game.Tut.skip()
	var old: Dictionary = Game.state.duplicate(true)
	old.erase("quest_progress")
	old["q1"] = "active"
	old["map"] = "dungeon"
	old["x"] = 700.0
	old["y"] = 668.0
	old["gold"] = 217
	var written := Game.write_safe(Game.SAVE_PATH, JSON.stringify({"v": 1, "cls": spec[2], "state": old, "hp": 28.0, "mp": 10.0}))
	main._on_start("", true)
	await frames(8)
	if main.hud.intro.on:
		main.hud.intro.finish()
	await frames(4)
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world and foe.type != "boss":
			foe.queue_free()
	await frames(3)
	check("real_continue_migrates_v1_without_requiring_new_inscription",
		written and main.world.key == "dungeon" and Game.quest_step("q1") == "boss_ready"
		and not main.hud.dialogue.visible and quest_point("crypt_inscription") == null
		and int(Game.state["gold"]) == 217 and live_arzhang_count() == 1)

func _shot(locale: String) -> void:
	var dir := OS.get_environment("ARZHANG_SHIELD_HUD_SHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(locale + ".png"))
