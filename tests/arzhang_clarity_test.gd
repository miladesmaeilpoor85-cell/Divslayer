extends Node
## Localized boss HUD regression on the same build as the story and rehearsal fixes.
## The final assertions execute the native dash and pillar collision, not a synthetic shield assignment.

const BossTest = preload("res://tests/bosstest.gd")

func check(key: String, ok: bool, detail := "") -> int:
	print(("PASS " if ok else "FAIL ") + key + " " + detail)
	return 0 if ok else 1

func run(main: Node) -> void:
	await get_tree().process_frame
	var bt := BossTest.new()
	add_child(bt)
	bt.main = main
	Game.new_game("warrior")
	main.start_world()
	await bt.frames(5)
	Game.rehearsal = true
	Game.practice_stage = "DuelQuickStart"
	var b: Node = await bt.arena("boss")
	bt.hold(b)
	b.set_physics_process(false)
	b.engaged = true
	var ward: Node = b.get_node("WardDuel")
	ward.set_physics_process(false)
	var ui: Control = main.hud.boss_ui
	ui.track(b)
	var failures := 0
	for lng in ["fa", "en"]:
		Game.set_lang(lng)
		var bait := Game.t("Bait into pillar", "یورش را به ستون بکشان")
		var strike := Game.t("Strike now", "اکنون ضربه بزن")
		b.shield = 2
		b.staggered = 1.0
		await bt.frames(3)
		failures += check(lng + "_shield_has_bait_instruction", bait in ui.name_l.text and Game.num(2) in ui.name_l.text and strike not in ui.name_l.text, ui.name_l.text)
		failures += check(lng + "_quest_strip_hidden", not main.hud.quest.visible)
		var text_width: float = ui.name_l.get_theme_font("font").get_string_size(ui.name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ui.name_l.get_theme_font_size("font_size")).x
		failures += check(lng + "_shield_text_fits_320px_bar", text_width <= 280.0, str(text_width))
		b.shield = 0
		await bt.frames(3)
		failures += check(lng + "_unshielded_stagger_prompts_strike", strike in ui.name_l.text and bait not in ui.name_l.text, ui.name_l.text)
		b.staggered = 0.0
		await bt.frames(3)
		failures += check(lng + "_expired_stagger_removes_prompt", strike not in ui.name_l.text, ui.name_l.text)
	Game.rehearsal = false
	b.shield = 2
	await bt.frames(3)
	failures += check("non_story_keeps_generic_pillar_instruction", "shielded: break the pillars" in ui.name_l.text, ui.name_l.text)
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "boss_ready")
	await bt.frames(3)
	failures += check("story_shows_both_counters_and_shield_count", "shielded (2)" in ui.name_l.text
		and ui.action_l.text == "Break pillars or lure a charge into one", ui.action_l.text)
	Game.rehearsal = true
	b.shield = 2
	b.last_move = "charge"
	var start: Vector2 = b.center()
	var pillar: Node = main.world.spawn_arena("gravepillar", start + Vector2(90, 0), {"hp": 60.0, "owner": b})
	b.pillars = [pillar]
	var dest: Vector2 = start + Vector2(300, 0)
	var warning: Dictionary = b.bfx.lane(start, dest, 50.0, 0.88, Color.RED, func(_t): pass, b)
	ward._process(0.0)
	failures += check("direction_arrows_follow_live_lane", ward.lane_visible and ward.lane_start.is_equal_approx(start) and ward.lane_end.is_equal_approx(dest))
	failures += check("in_path_pillar_is_marked", ward.marked_pillar == pillar)
	warning["done"] = true
	ward._process(0.0)
	failures += check("expired_warning_clears_lane_and_marker", not ward.lane_visible and ward.marked_pillar == null)
	pillar.queue_free()
	await bt.frames(2)

	# Reuse the native boss charge path used by the boss mechanics suite.
	b.global_position = Vector2(400, 400)
	var first: Node = main.world.spawn_arena("gravepillar", Vector2(520, 420), {"hp": 60.0, "owner": b})
	var last: Node = main.world.spawn_arena("gravepillar", Vector2(600, 500), {"hp": 60.0, "owner": b})
	b.pillars = [first, last]
	b.gcd = 999.0
	# Start the collision fixture after the rehearsal's initial phase-transition grace.
	b.inv = 0.0
	b.set_physics_process(true)
	bt.hold(b)
	b.busy = 0.0
	b._dash(0.0, 7.6, 2.0, 1.3)
	await bt.frames(30)
	failures += check("native_first_charge_leaves_one_shield_and_no_strike_prompt",
		b.shield == 1 and b.staggered > 0.0 and "Bait into pillar (1)" in ui.name_l.text
		and not "Strike now" in ui.name_l.text, ui.name_l.text)
	b.staggered = 0.0
	b.global_position = Vector2(400, 400)
	last.global_position = Vector2(520, 420)
	last.home = last.position
	bt.hold(b)
	b.busy = 0.0
	b._dash(0.0, 7.6, 2.0, 1.3)
	await bt.frames(30)
	failures += check("native_final_pillar_crash_opens_single_strike_prompt",
		b.shield == 0 and b.staggered > 0.0 and "Strike now" in ui.name_l.text
		and not "Bait into pillar" in ui.name_l.text, ui.name_l.text)
	await bt.frames(205)
	failures += check("native_stagger_expiry_clears_strike_prompt", b.staggered <= 0.0 and not "Strike now" in ui.name_l.text, ui.name_l.text)
	print("ARZHANG_CLARITY_FAILURES ", failures)
	get_tree().quit(0 if failures == 0 else 1)
