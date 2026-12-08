extends "res://tests/rushtest.gd"
## Exercise the Boss Rush return and Save & quit via the actual game UI.
## Staged endgame character and a synthetic lethal hurt per boss, not human combat.

const WITNESS := "user://rush_reward_probe.txt"
var pre_award_purse := -1
var completed := true
var repeat := false
var final_delay := false
var lifecycle := 0
var resume_after_pause := false
var prior_all_badges := false

func tap(b: Button) -> bool:
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
		return false
	var canvas_point := b.get_global_transform_with_canvas() * (b.size / 2.0)
	var pos := get_tree().root.get_final_transform() * canvas_point
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = pos
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(2)
	return true

func run(m: Node) -> void:
	main = m
	R = Game.Rush
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size = Vector2i(1280, 576)
	var loc := "fa" if Game.has_arg("--fa") else "en"
	var quit_early := Game.has_arg("--early-quit")
	completed = not Game.has_arg("--pre-final")
	repeat = Game.has_arg("--repeat")
	prior_all_badges = Game.has_arg("--prior-all-badges")
	final_delay = Game.has_arg("--final-delay")
	if Game.has_arg("--application-pause"):
		lifecycle = NOTIFICATION_APPLICATION_PAUSED
	elif Game.has_arg("--window-close"):
		lifecycle = NOTIFICATION_WM_CLOSE_REQUEST
	resume_after_pause = lifecycle == NOTIFICATION_APPLICATION_PAUSED and Game.has_arg("--finish-after-pause")
	var reload := Game.has_arg("--reload")
	var label := "%s_%s_%s" % [loc, "repeat" if repeat else "first", "pre_final" if not completed else ("final_delay" if final_delay else ("early_quit" if quit_early else "wait"))]
	if lifecycle != 0:
		label += "_lifecycle_%s" % ("pause" if lifecycle == NOTIFICATION_APPLICATION_PAUSED else "close")
	Game.set_lang(loc)
	Game.set_setting("left_hand", loc == "en")
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	for name in ["sound", "music", "shake"]:
		Game.set_setting(name, false)
	if reload:
		await _continue_case(label)
	else:
		await _rush_case(label, quit_early)
	get_tree().quit(0 if fails.is_empty() else 1)

func _continue_case(label: String) -> void:
	pre_award_purse = int(FileAccess.get_file_as_string(WITNESS))
	check("fresh_profile_has_preaward_purse_" + label, pre_award_purse >= 1000, pre_award_purse)
	main.show_menu()
	await frames(10)
	var clicked := await tap(main.menu.find_child("Continue", true, false))
	await frames(9)
	check("fresh_title_used_continue_" + label, clicked and main.menu == null and is_instance_valid(main.world))
	if not is_instance_valid(main.world):
		return
	check("returned_sorush_with_inventory_" + label, _restored())
	check("award_persisted_after_continue_" + label, _result_awarded(), _summary())

func _summary() -> Array:
	return [Game.state["gold"], Game.Ach.stat("rush_clears"), Game.Ach.stat("rush_best_ms"),
		Game.Ach.has("rush"), Game.Ach.has("rush_clean"), Game.Ach.has("rush_fast"), Game.Looks.unlocked("pahlavan")]

func _result_awarded() -> bool:
	var expected_gain: int = (R.GOLD if repeat else R.FIRST_GOLD) if completed else 0
	var expected_clears := (1 if repeat else 0) + (1 if completed else 0)
	var best_ms := Game.Ach.stat("rush_best_ms")
	var best_ok := (best_ms > 0) == completed
	if repeat:
		var expected_repeat_best := int((R.FAST_SEC + 1.0) * 1000.0) if prior_all_badges else 1
		best_ok = best_ms == expected_repeat_best
	return (int(Game.state["gold"]) == pre_award_purse + expected_gain
		and Game.Ach.stat("rush_clears") == expected_clears
		and best_ok
		and Game.Ach.has("rush") == (completed or repeat)
		and Game.Ach.has("rush_clean") == (prior_all_badges or (completed and not repeat))
		and Game.Ach.has("rush_fast") == (prior_all_badges or (completed and not repeat))
		and Game.Looks.unlocked("pahlavan") == (completed or repeat))

func _restored() -> bool:
	return (main.world.key == "sanctum" and main.player.global_position.distance_to(R.WAKE) < 3.0
		and Game.rush.is_empty() and not Game.state.has("rush_keep")
		and int(Game.state["potions"]) == 9 and int(Game.state["mana_potions"]) == 3
		and int(Game.state["greater"]) == 2)

func _rush_case(label: String, quit_early: bool) -> void:
	check("isolated_profile_" + label, not Game.has_save())
	Game.Ach.reset()
	if repeat:
		# Isolated prior-clear profile, with a much faster best to preserve and no clean/fast badges.
		Game.Ach.unlock("rush")
		Game.Ach.add("rush_clears")
		if prior_all_badges:
			Game.Ach.unlock("rush_clean")
			Game.Ach.unlock("rush_fast")
		Game.Ach.p()["stats"]["rush_best_ms"] = int((R.FAST_SEC + 2.0) * 1000.0) if prior_all_badges else 1
		Game.Ach.save()
	endgame_hero()
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	main.player.invuln = 99999.0
	main.goto_map("sanctum", R.WAKE)
	await frames(5)
	var keeper := npc("keeper")
	check("sorush_present_" + label, is_instance_valid(keeper) and R.available())
	if not is_instance_valid(keeper):
		return
	main._on_interact(keeper)
	await frames(5)
	var dialog: Control = main.hud.dialogue
	if not dialog.choosing():
		check("rush_option_visible_" + label, false)
		return
	OS.delay_msec(maxi(0, int(dialog._block_until) - Time.get_ticks_msec() + 1))
	var button: Button = dialog._choice_box.get_child(0)
	var picked := await tap(button)
	check("picked_real_sorush_rush_option_" + label, picked and main.rush_run != null)
	if main.rush_run == null:
		return
	for entry in R.ORDER.slice(0, R.ORDER.size() if completed else R.ORDER.size() - 1):
		var ok := await until(func():
			return main.world.key == str(entry[1]) and boss() != null and boss().type == str(entry[0]) and not main.rush_run.busy)
		check("actual_rush_stage_%s_%s" % [entry[0], label], ok)
		if not ok:
			return
		main.player.invuln = 99999.0
		var b := boss()
		# Damage is fixture-assisted; normal on-death signals, timers, banner and award code run.
		var vulnerable := await until(func(): return is_instance_valid(b) and b.inv <= 0.0 and not b.cloaked, 240)
		if not vulnerable:
			check("fixture_assisted_vulnerability_" + label, false)
			return
		if repeat and entry == R.ORDER.back():
			Game.rush["elapsed"] = R.FAST_SEC + 1.0
			var before := int(Game.state["potions"])
			Game.hp = Game.max_hp() - 8.0
			main.player.drink()
			check("real_drink_counts_before_final_death_" + label,
				int(Game.rush["drank"]) == 1 and int(Game.state["potions"]) == before - 1)
		b.hurt(b.hp * 4.0, false, Vector2.ZERO)
		check("boss_death_path_%s_%s" % [entry[0], label], b.dead and main.rush_run.busy)
		await frames(2)
	var expected := Game.t("THE BATTLES REMEMBERED", "نبردها به یاد ماندند")
	if completed and not final_delay:
		var seen := await until(func():
			return main.hud.boss_ui.banner_a.text == expected and main.hud.boss_ui.banner_box.modulate.a > 0.6)
		check("rush_victory_banner_visible_" + label, seen and main.rush_run.over and main.world.key == "wyrmhollow",
			[main.hud.boss_ui.banner_a.text, main.hud.boss_ui.banner_b.text, main.hud.boss_ui.banner_box.modulate.a, _summary()])
		if not seen:
			return
	else:
		check("quit_before_final_banner_" + label, main.hud.boss_ui.banner_a.text != expected
			and ((main.world.key == "wyrmhollow") == completed))
	pre_award_purse = int(Game.state["gold"])
	var witness := FileAccess.open(WITNESS, FileAccess.WRITE)
	check("isolated_witness_file_open_" + label, witness != null)
	if witness == null:
		return
	witness.store_string(str(pre_award_purse))
	witness.close()
	if lifecycle != 0:
		var live_run: Node = main.rush_run
		var live_world: Node = main.world
		var live_rush: Dictionary = Game.rush.duplicate(true)
		var live_pouch: Array = [Game.state["potions"], Game.state["mana_potions"], Game.state["greater"]]
		# Deliver the Godot notifications directly. Quitting the test process
		# immediately afterwards models a background termination, not a UI abort.
		if Game.has_arg("--fault-first"):
			var prior_save := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
			var prior_outcome := _summary()
			var temp := Game.SAVE_PATH + ".tmp"
			check("blocked_checkpoint_temp_in_isolated_profile_" + label, DirAccess.make_dir_absolute(temp) == OK)
			main.notification(lifecycle)
			check("failed_checkpoint_keeps_save_and_clear_retryable_" + label,
				FileAccess.get_file_as_bytes(Game.SAVE_PATH) == prior_save and _summary() == prior_outcome
				and main.rush_run == live_run and not Game.rush.is_empty(), _summary())
			var saved_profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.Ach.path()))
			# Ordinary dirty kill counters may be saved by the existing API;
			# the completed run and highscore must not appear without the purse.
			check("failed_checkpoint_does_not_publish_rush_achievement_" + label,
				not saved_profile.get("ach", {}).has("rush")
				and int(saved_profile.get("stats", {}).get("rush_clears", 0)) == 0
				and int(saved_profile.get("stats", {}).get("rush_best_ms", 0)) == 0)
			check("unblocks_isolated_checkpoint_temp_" + label, DirAccess.remove_absolute(temp) == OK)
		main.notification(lifecycle)
		if not Game.has_arg("--single-notification"):
			main.notification(lifecycle)
		check("lifecycle_leaves_live_result_and_pouch_" + label,
			main.rush_run == live_run and main.world == live_world and Game.rush == live_rush
			and [Game.state["potions"], Game.state["mana_potions"], Game.state["greater"]] == live_pouch)
		check("lifecycle_awards_exactly_once_" + label, _result_awarded(), _summary())
		var saved: Dictionary = Game.read_game_save(Game.SAVE_PATH)
		check("lifecycle_persists_purse_with_restorable_inventory_" + label,
			int(saved.state.gold) == pre_award_purse + ((R.GOLD if repeat else R.FIRST_GOLD) if completed else 0)
			and int(saved.state.rush_keep.potions) == 9 and int(saved.state.rush_keep.mana_potions) == 3
			and int(saved.state.rush_keep.greater) == 2 and saved.state.rush_keep.map == "sanctum",
			[saved.state.gold, saved.state.get("rush_keep")])
		if not resume_after_pause:
			return
	if quit_early:
		var opened := await tap(main.hud.menu_btn)
		await frames(4)
		check("actual_hud_menu_pauses_during_win_" + label, opened and main.hud.pause.visible and get_tree().paused
			and ((main.hud.boss_ui.banner_a.text == expected) == (completed and not final_delay)) and main.rush_run != null)
		if not main.hud.pause.visible:
			return
		var quit: Button = null
		for child in main.hud.pause.nav.get_children():
			if child is Button and child.text == Game.t("Save & quit", "ذخیره و خروج"):
				quit = child
				break
		var quit_pressed := await tap(quit)
		await frames(10)
		check("actual_save_quit_reaches_title_" + label, quit_pressed and main.menu != null and main.world == null
			and main.rush_run == null and not get_tree().paused and Game.rush.is_empty())
	else:
		var returned := await until(func(): return Game.rush.is_empty() and main.world.key == "sanctum")
		check("natural_award_returns_sorush_" + label, returned and _restored())
		await frames(10)
	check("gold_and_achievements_after_clear_" + label, _result_awarded(), _summary())
