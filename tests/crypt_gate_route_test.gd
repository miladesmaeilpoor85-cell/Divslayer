extends "res://tests/questpointtest.gd"
## Forest gate, real map exits, and old save round-trips. Isolated QA saves only.

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.rehearsal = false
	Game.new_game("warrior")
	var saved_settings: Dictionary = Game.settings.duplicate()
	var saved_lang: String = Game.lang
	for setting in ["sound", "music", "shake"]:
		Game.set_setting(setting, false)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(9)
	for locale in ["fa", "en"]:
		Game.set_lang(locale)
		Game.set_setting("left_hand", locale == "en")
		await _fresh_route(locale)
		_check_clue_orders(locale)
	await _legacy_routes()
	for setting in ["sound", "music", "shake", "fx", "left_hand"]:
		Game.set_setting(setting, saved_settings[setting])
	Game.set_lang(saved_lang)
	print("CRYPT_GATE_ROUTE_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _fresh_route(locale: String) -> void:
	Game.new_game("warrior")
	Game.Tut.skip()
	main.player.revive()
	var before_zal := await _go_to_north_gate()
	check("fresh_gate_blocks_before_zal_" + locale, not before_zal.entered and Game.q(1) == "not_started"
		and str(before_zal.message).contains(Game.t("Speak to Zal", "با زال صحبت")), before_zal)
	# Exercise the world-spawn guard independently of the route from the forest.
	main.goto_map("dungeon", Vector2(413, 745))
	await frames(7)
	check("direct_old_arrival_before_zal_does_not_spawn_boss_" + locale,
		live_arzhang_count() == 0 and not is_instance_valid(quest_point("crypt_inscription")))

	main.goto_map("village", Vector2(600, 560))
	await frames(6)
	var observed: Array[String] = []
	var watch := func():
		if Game.q(1) == "active":
			observed.append(str(Game.state.get("quest_progress", {}).get("q1", {}).get("step", "")))
	Game.stats_changed.connect(watch)
	await _interact(npc("elder"))
	Game.stats_changed.disconnect(watch)
	check("zal_never_exposes_unstaged_active_save_" + locale, not observed.is_empty()
		and observed.all(func(step: String): return step == "forest_clues"), observed)
	check("zal_starts_two_clue_stage_" + locale, Game.q(1) == "active" and Game.quest_step("q1") == "forest_clues")
	var zero := await _go_to_north_gate()
	check("active_gate_blocks_with_zero_" + locale, not zero.entered and str(zero.message).contains(Game.t("Find two", "دو نشانه")), zero)

	main.goto_map("forest", Vector2(420, 274))
	await frames(6)
	await _interact(quest_point("forest_banner"))
	check("first_clue_counts_" + locale, Game.quest_collection("q1", "forest_clues") == ["banner"])
	Game.save_game()
	check("partial_file_loads_" + locale, Game.load_game() and Game.quest_collection("q1", "forest_clues") == ["banner"])
	var one := await _go_to_north_gate()
	check("one_saved_clue_still_blocks_north_" + locale, not one.entered and not str(one.message).is_empty()
		and Game.quest_step("q1") == "forest_clues", one)

	main.goto_map("forest", Vector2(760, 584))
	await frames(6)
	await _interact(quest_point("forest_wagon"))
	var count: int = Game.quest_collection("q1", "forest_clues").size()
	var target: Dictionary = Game.quest_target()
	check("wagon_as_second_points_to_north_" + locale, count == 2 and Game.quest_step("q1") == "crypt_entry"
		and target.get("map") == "forest" and target.get("kind") == "exit")
	# Persist the open state and use the actual crossing, not goto_map into the Crypt.
	Game.save_game()
	check("two_clue_file_loads_" + locale, Game.load_game() and Game.q1_crypt_open())
	var two := await _go_to_north_gate()
	check("two_clues_open_real_northern_exit_" + locale, two.entered and str(two.message).is_empty(), two)
	if not two.entered:
		return
	var inscription := quest_point("crypt_inscription")
	check("arrival_requires_inscription_and_has_no_boss_" + locale,
		Game.quest_step("q1") == "crypt_inscription" and is_instance_valid(inscription) and live_arzhang_count() == 0)
	check("echo_puzzle_remains_optional_in_story_" + locale,
		is_instance_valid(main.world.ysort.get_node_or_null("EmberEcho")) and not Game.state.get("ember_echo_solved", false))
	await _interact(inscription)
	check("reading_inscription_spawns_one_boss_" + locale,
		Game.quest_step("q1") == "boss_ready" and live_arzhang_count() == 1, live_arzhang_count())
	main.world._ensure_q1_boss()
	await frames(4)
	check("second_spawn_attempt_is_idempotent_" + locale, live_arzhang_count() == 1)

func _check_clue_orders(locale: String) -> void:
	var points := ["forest_wagon", "forest_banner", "forest_stone"]
	var lessons := {}
	for first in points:
		for second in points:
			if first == second:
				continue
			Game.begin_quest_progress("q1", "forest_clues")
			var one: Dictionary = Game.quest_point_interact("forest", first)
			var loc := Game.quest_point_definition("forest",second)
			var pin := Game.compass_point("forest",Vector2(loc.x,loc.y))
			check("trail_%s_%s_%s" % [locale,first,second], one.pages.size()==2 and pin.get("pos")==Vector2(loc.x,loc.y) and pin.has("alternate"))
			var two: Dictionary = Game.quest_point_interact("forest", second)
			if two.pages.size()==2:
				lessons[two.pages[1]]=true
			check("paired_clues_point_north_%s_%s_%s" % [locale, first, second],
				not one.get("advanced", true) and two.get("advanced", false)
				and Game.q1_crypt_open() and Game.quest_step("q1") == "crypt_entry"
				and str(two.get("text", "")).contains(Game.t("lies north", "در شمال است.")), two)

	check("three_pair_lessons_"+locale, lessons.size()==3, lessons)

func _legacy_routes() -> void:
	for spec in ["active_elsewhere", "active_inside", "unstarted_inside", "reward_pending", "rewarded"]:
		var inside: bool = spec.ends_with("inside")
		var completed: bool = spec in ["reward_pending", "rewarded"]
		Game.new_game("rogue")
		Game.Tut.skip()
		var old := Game.state.duplicate(true)
		old.erase("quest_progress")
		old["map"] = "dungeon" if inside else "forest"
		old["x"] = 460.0 if inside else 560.0
		old["y"] = 694.0 if inside else 127.0
		old["q1"] = "complete" if spec == "reward_pending" else ("done" if spec == "rewarded" else ("active" if spec.begins_with("active") else "not_started"))
		if completed:
			old["defeated"] = {"boss": true}
		old["gold"] = 217
		var written := Game.write_safe(Game.SAVE_PATH, JSON.stringify({"v": 1, "cls": "rogue", "state": old, "hp": 40.0, "mp": 5.0}))
		var loaded := written and Game.load_game()
		check("legacy_disk_load_" + spec, loaded and Game.q(1) == old["q1"] and int(Game.state.get("gold", 0)) == 217)
		if not loaded:
			continue
		main.player.revive()
		if inside:
			main.goto_map(str(Game.state["map"]), Vector2(Game.state["x"], Game.state["y"]))
			await frames(44)
			check("legacy_inside_boss_matches_progress_" + spec, live_arzhang_count() == (1 if spec == "active_inside" else 0))
			main.player.joy = Vector2.DOWN
			await _wait_map("forest", 115)
			main.player.joy = Vector2.ZERO
			check("legacy_inside_can_leave_by_real_exit_" + spec, main.world.key == "forest")
			if spec == "unstarted_inside":
				var rejected := await _go_to_north_gate()
				check("legacy_early_inside_cannot_reenter_before_zal", not rejected.entered and Game.q(1) == "not_started", rejected)
		else:
			var crossed := await _go_to_north_gate()
			var expected := 0 if completed else 1
			check("legacy_preserves_open_return_route_" + spec, crossed.entered and live_arzhang_count() == expected, crossed)
			check("legacy_progress_not_reset_" + spec, int(Game.state.get("gold", 0)) == 217
				and (Game.is_defeated("boss") if completed else Game.quest_step("q1") == "boss_ready"))
			if spec == "active_elsewhere":
				check("legacy_migration_is_written_back", Game.load_game() and Game.quest_step("q1") == "boss_ready")

func _go_to_north_gate() -> Dictionary:
	main.goto_map("forest", Vector2(560, 127))
	var blocked := [""]
	main.world.message.connect(func(line): blocked[0] = line)
	await frames(44)
	var p: Node = main.player
	p.joy = Vector2.UP
	for i in 115:
		if main.world.key != "forest" or not str(blocked[0]).is_empty():
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(45)
	return {"entered": main.world.key == "dungeon", "message": blocked[0], "feet": p.global_position}

func _wait_map(key: String, limit: int) -> void:
	for i in limit:
		if main.world.key == key:
			break
		await frames(1)

func _interact(point: Node) -> void:
	if not is_instance_valid(point):
		return
	main._on_interact(point)
	await frames(2)
	await finish_dialogue()
