extends "res://tests/crypt_inscription_handoff_test.gd"
## Follow the normal inscription interaction. Then isolate the real phase-II
## rules, using fixed test positions for one melee break and one charge break.

func _tap_talk() -> bool:
	var tapped := await super._tap_talk()
	var d: Control = main.hud.dialogue
	var locale: String = Game.lang
	var hint := Game.t("The pillars shield him. Break the first for 4 mana, or lure his charge into it for an extra second of stagger.",
		"ستون‌ها سپرِ اویند. اولی را بشکن تا ۴ مانا بگیری، یا یورشش را به آن بکشان تا یک ثانیه بیشتر گیج بماند.")
	check("inscription_teaches_both_shield_counters_before_the_fight_" + locale,
		tapped and d.lines.size() == 2 and d.lines[1] == hint and Game.fight.is_empty() and not main.hud.intro.on, d.lines)
	if d.lines.size() < 2:
		return tapped
	d.skip_typing()
	d._block_until = 0
	var tap := InputEventScreenTouch.new()
	tap.index = 4
	tap.position = d.panel.get_global_rect().get_center()
	tap.pressed = true
	get_viewport().push_input(tap, true)
	await frames(1)
	tap.pressed = false
	get_viewport().push_input(tap, true)
	await frames(3)
	d.skip_typing()
	await frames(2)
	var screen := get_viewport().get_visible_rect()
	check("touch_turns_to_a_readable_separate_lesson_" + locale, d.visible and d.idx == 1
		and d.text_l.text == hint and d.text_l.get_line_count() <= 3
		and screen.encloses(d.panel.get_global_rect()) and screen.encloses(d.text_l.get_global_rect()),
		[d.idx, d.text_l.get_line_count(), d.panel.get_global_rect()])
	var counter_rect: Rect2 = d.hint_l.get_global_rect()
	var counter_width: float = d.hint_l.get_minimum_size().x
	if locale != "fa":
		counter_rect.position.x = counter_rect.end.x - counter_width
	counter_rect.size.x = counter_width
	check("continue_arrow_does_not_cover_page_number_" + locale, counter_width > 0.0
		and d.arrow.visible and not d.arrow.get_global_rect().intersects(counter_rect),
		[d.arrow.get_global_rect(), counter_rect])
	var dir := OS.get_environment("ARZHANG_SHIELD_SHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(locale + ".png"))
	return tapped

func _route(spec: Array) -> void:
	await super._route(spec)
	var locale: String = spec[0]
	var p: Node = main.player
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(b) or not b.engaged:
		check("phase_two_uses_existing_story_boss_" + locale, false)
		return
	# Seed HP into phase II; the boss AI still has to raise the real pillars.
	b.hp = b.max_hp * (float(b.cfg.phases[0]) + float(b.cfg.phases[1])) * 0.5
	for i in 190:
		if b.pillars.size() == 3:
			break
		await frames(1)
	check("phase_two_raises_real_shield_pillars_" + locale, b.ph == 2 and b.pillars.size() == 3 and b.shield == 3)
	if b.pillars.size() < 3:
		return
	var melee: Node = b.pillars[0]
	var charge: Node = b.pillars[1]
	var remaining: Node = b.pillars[2]
	b.gcd = 999.0
	b.set_physics_process(false)
	melee.global_position = Vector2(525, 605)
	charge.global_position = Vector2(530, 715)
	remaining.global_position = Vector2(680, 600)
	p.global_position = melee.global_position + Vector2(-34, 0)
	p.facing = "right"
	for i in 4:
		if not is_instance_valid(melee) or melee.dead:
			break
		p.global_position = melee.global_position + Vector2(-34, 0)
		p.attack(true)
		await frames(35)
	check("normal_melee_breaks_a_shield_pillar_" + locale, not is_instance_valid(melee) or melee.dead)
	b.global_position = Vector2(410, 708)
	b.busy = 0.0
	b.inv = 0.0
	b.staggered = 0.0
	p.global_position = Vector2(390, 610)
	b.set_physics_process(true)
	b._dash(0.0, 7.6, 2.0, 1.3)
	await frames(30)
	check("real_charge_breaks_a_second_pillar_and_staggers_" + locale,
		(not is_instance_valid(charge) or charge.dead) and b.shield == 1 and b.staggered > 0.0,
		[b.shield, b.staggered, b.global_position])
