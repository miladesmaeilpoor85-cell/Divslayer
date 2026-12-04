extends "res://tests/arzhang_charge_equivalence_test.gd"
## Real yard warnings and touch dodge; stage only which drill is active.
## Follow the existing controlled native charge in the real campaign scene.

const FEET := Vector2(448, 263)

func run(m: Node) -> void:
	main = m
	await frames(2)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(10)
	for loc in ["fa", "en"]:
		await _yard(loc)
	# Keep the trained save flag in one staged campaign case, and the
	# skipped flag in the other. The difference in damage measures the
	# response, not the effect of training on a human.
	var learned: Dictionary = Game.Tut.st().duplicate(true)
	var stayed := await attempt(1, false, {"step": "skipped", "hits": 0, "rolls": 0})
	var rolled := await attempt(1, true, learned)
	check("rostam_warning_transfers_to_the_native_arzhang_shape",
		stayed.get("released", false) and stayed.get("warning_width") == 50.0
		and is_equal_approx(float(stayed.get("warning_time", -1.0)), 0.72), stayed)
	check("rostam_trained_response_handles_native_charge_without_damage",
		stayed.get("damage", 0.0) > 0.0 and rolled.get("damage", -1.0) == 0.0 and rolled.get("rolls", 0) == 1, rolled)
	check("rostam_native_fight_does_not_replace_story_with_old_practice",
		Game.Tut.step() == "block" and not Game.Tut.drilling() and Game.quest_target().get("map") == "dungeon")
	get_tree().quit(0 if failures == 0 else 1)

func _yard(loc: String) -> void:
	if main.world.key != "village":
		return
	if loc == "en":
		main._quit_to_title()
		await frames(8)
		main._on_start("warrior", false)
		await frames(12)
	Game.new_game("warrior")
	Game.set_lang(loc)
	Game.set_setting("left_hand", loc == "en")
	Game.Tut.start()
	Game.Tut.set_step("roll")
	main.player.revive()
	var p: Node = main.player
	p.global_position = FEET
	await frames(8)
	var hp: float = Game.hp
	var circles := await _mark()
	check("rostam_first_roll_still_uses_a_circle_" + loc, circles.get("kind") == "circle")
	if circles.is_empty():
		return
	p.joy = Vector2.UP
	var tapped := await tap_roll()
	p.joy = Vector2.ZERO
	await _resolve(circles)
	check("rostam_touch_roll_earns_first_credit_without_damage_" + loc, tapped
		and Game.Tut.st()["rolls"] == 1 and Game.Tut.step() == "roll" and is_equal_approx(Game.hp, hp))
	if Game.Tut.st()["rolls"] != 1:
		return
	check("rostam_saved_first_roll_and_next_instruction_" + loc, Game.load_game()
		and Game.Tut.st()["rolls"] == 1 and Game.objective() == Game.Tut.fmt("o_roll_lane", [1, 2]))
	# Continue tears down the old scene: half-completed training should
	# still put the lane next, not require replaying the circle.
	if loc == "en":
		main._quit_to_title()
		await frames(8)
		main._on_start("warrior", true)
		await frames(12)
		check("rostam_title_continue_keeps_the_halfway_drill", Game.Tut.roll_lane_next() and Game.Tut.step() == "roll")
		p = main.player
	p.global_position = FEET
	var line := await _mark()
	check("rostam_next_live_cue_is_the_lane_" + loc, line.get("kind") == "lane" and line.get("w") == 50.0
		and main.world.bossfx.in_lane(line) and is_equal_approx(float(line.get("total", 0.0)), 1.15), line.get("kind"))
	if line.get("kind") != "lane":
		return
	await _shot(loc + "_lane")
	if loc == "fa":
		# A roll and a pending mark cannot complete the drill after the
		# hero leaves the yard. Re-entering offers the same practiced cue.
		main.player.joy = Vector2.UP
		await tap_roll()
		main.player.joy = Vector2.ZERO
		main.player.global_position = Vector2(790, 585)
		await _resolve(line)
		check("rostam_leaving_the_yard_drops_the_pending_credit",
			Game.Tut.step() == "roll" and Game.Tut.st()["rolls"] == 1 and not Game.Tut.drilling())
		main.player.global_position = FEET
		line = await _mark()
		check("rostam_returning_reoffers_the_same_lane", line.get("kind") == "lane")
		if line.get("kind") != "lane":
			return
	var axis: Vector2 = (line["b"] - line["pos"]).normalized()
	var side := axis.orthogonal()
	p.joy = side
	await frames(26)
	p.joy = Vector2.ZERO
	var walked_out: bool = not main.world.bossfx.in_lane(line)
	await _resolve(line)
	check("rostam_walking_out_does_not_credit_the_roll_button_" + loc, walked_out
		and Game.Tut.st()["rolls"] == 1 and is_equal_approx(Game.hp, hp))
	p.global_position = FEET
	line = await _mark()
	if line.get("kind") != "lane":
		check("rostam_repeats_lane_after_walk_" + loc, false)
		return
	while not line.get("done", false) and float(line.get("t", 0.0)) > 0.20:
		await frames(1)
	var before: int = p.rolls_n
	axis = (line["b"] - line["pos"]).normalized()
	p.joy = axis
	tapped = await tap_roll()
	p.joy = Vector2.ZERO
	await _resolve(line)
	check("rostam_rolling_along_the_stripe_is_not_credit_" + loc, tapped and p.rolls_n == before + 1
		and Game.Tut.st()["rolls"] == 1 and Game.Tut.step() == "roll" and is_equal_approx(Game.hp, hp))
	p.global_position = FEET
	line = await _mark()
	if line.get("kind") != "lane":
		check("rostam_repeats_lane_after_parallel_roll_" + loc, false)
		return
	axis = (line["b"] - line["pos"]).normalized()
	p.joy = axis.orthogonal()
	before = p.rolls_n
	tapped = await tap_roll()
	p.joy = Vector2.ZERO
	await _resolve(line)
	check("rostam_side_roll_passes_and_keeps_shield_drill_" + loc, tapped and p.rolls_n == before + 1
		and Game.Tut.st()["rolls"] == 2 and Game.Tut.step() == "block" and is_equal_approx(Game.hp, hp))
	check("rostam_success_is_persistent_" + loc, Game.load_game() and Game.Tut.step() == "block")

func _mark() -> Dictionary:
	for i in 420:
		for cue in main.world.bossfx.tele:
			if cue.get("en") == null and not cue.get("done", false):
				return cue
		await frames(1)
	return {}

func _resolve(cue: Dictionary) -> void:
	for i in 115:
		if cue.get("done", false):
			break
		await frames(1)
	await frames(2)

func _shot(key: String) -> void:
	var dir := OS.get_environment("ROSTAM_SHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(key + ".png"))
