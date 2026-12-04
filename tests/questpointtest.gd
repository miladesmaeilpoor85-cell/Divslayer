extends Node
## Regression coverage for the staged Arzhang quest:
## Zal -> 2 of 3 forest clues -> Sunken Crypt inscription -> Arzhang -> Zal.
## Also checks save persistence and migration of legacy active q1 saves.
## Run: godot --headless --fixed-fps 60 --path . -- --test res://tests/questpointtest.gd

var main: Node
var results: Dictionary = {}
var fails: Array[String] = []

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))

func npc(id: String) -> Node:
	for node in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(node) and str(node.get_meta("id", "")) == id:
			return node
	return null

func quest_point(id: String) -> Node:
	for node in get_tree().get_nodes_in_group("quest_points"):
		if is_instance_valid(node) and str(node.get_meta("point_id", "")) == id:
			return node
	return null

func live_arzhangs() -> Array[Node]:
	var bosses: Array[Node] = []
	for enemy in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(enemy) and enemy.world == main.world and enemy.type == "boss" and not enemy.dead:
			bosses.append(enemy)
	return bosses

func approach_crypt_exit(to: String, wait_until_armed := true) -> bool:
	var source: Node = main.world
	var gate: Area2D = null
	for node in get_tree().get_nodes_in_group("exits"):
		if node.get_parent() == source and node.get_meta("to") == to:
			gate = node
			break
	if gate == null:
		return false
	if wait_until_armed:
		for i in 60:
			if source.exits_armed:
				break
			await frames(1)
	var entered := [false]
	gate.body_entered.connect(func(body: Node2D): entered[0] = body == main.player, CONNECT_ONE_SHOT)
	var bounds: Rect2 = gate.get_meta("rect")
	var feet := bounds.get_center()
	if to == "dungeon":
		# The hero overlaps the northern Area at the closest legal feet position.
		feet.y = maxf(feet.y, main.player.body_rect().size.y)
	main.player.global_position = feet + (Vector2.DOWN if to == "dungeon" else Vector2.UP) * 70.0
	await frames(3)
	main.player.global_position = feet
	for i in 75:
		await frames(1)
		if main.world.key == to:
			break
	await frames(3)
	return entered[0]

func finish_dialogue() -> void:
	var dialogue = main.hud.dialogue
	var guard := 0
	while dialogue.visible and not dialogue.choosing() and guard < 40:
		if not dialogue.typing_done():
			dialogue._block_until = 0
			dialogue.advance()
		dialogue._block_until = 0
		dialogue.advance()
		guard += 1
		await frames(1)
	await frames(2)

func read_inscription(inscription: Node, locale: String, cues: Array[String]) -> void:
	Game.lang = locale
	if not is_instance_valid(inscription):
		check("arzhang_counter_visible_before_engagement_" + locale, false, "Inscription is missing")
		return
	main.player.global_position = inscription.global_position + Vector2(0, 24)
	main._on_interact(inscription)
	var dialogue = main.hud.dialogue
	dialogue.skip_typing()
	await frames(2)
	var displayed: String = dialogue.text_l.text.to_lower()
	var shows_counter := true
	for cue in cues:
		shows_counter = shows_counter and displayed.contains(cue)
	var bosses := live_arzhangs()
	check("arzhang_counter_visible_before_engagement_" + locale,
		dialogue.text_l.is_visible_in_tree() and dialogue.typing_done() and dialogue.lines.size() == 1
		and get_tree().paused and shows_counter and bosses.size() == 1 and not bosses[0].engaged,
		{"text": displayed, "bosses": bosses.size()})
	await finish_dialogue()

func run(m: Node) -> void:
	main = m
	await frames(1)
	Game.lang = "en"
	Game.new_game("warrior")
	# The tutorial remains optional, but this regression suite focuses on Zal's quest.
	Game.state["tut"] = {"step": "skipped", "hits": 0, "rolls": 0}
	# Resume a historical save made inside the Crypt before Zal's quest was available.
	Game.state["map"] = "dungeon"
	Game.state["x"] = 470.0
	Game.state["y"] = 700.0
	Game.save_game()
	main._on_start("", true)
	await frames(5)
	main.player.invuln = 99999.0
	check("prequest_crypt_save_loads_without_arzhang_or_inscription", main.world.key == "dungeon"
		and Game.q(1) == "not_started" and live_arzhangs().is_empty() and quest_point("crypt_inscription") == null)
	var crossed := await approach_crypt_exit("forest")
	check("prequest_crypt_save_can_return_through_the_real_exit", crossed and main.world.key == "forest"
		and Game.q(1) == "not_started")
	if main.world.key != "forest":
		main.goto_map("forest", Vector2(560, 130))
		await frames(5)
	var gate_messages: Array[String] = []
	var record_gate_message := func(message: String): gate_messages.append(message)
	main.world.message.connect(record_gate_message, CONNECT_ONE_SHOT)
	crossed = await approach_crypt_exit("dungeon")
	check("crypt_area_blocks_entry_before_zal", crossed and main.world.key == "forest" and not main.switching
		and Game.q(1) == "not_started")
	check("crypt_gate_directs_the_player_to_zal", gate_messages.size() == 1 and gate_messages[0].contains("Speak with Zal"))
	main.goto_map("village", Vector2(600, 560))
	await frames(5)

	# Accept the quest through the real Zal interaction.
	var zal := npc("elder")
	check("zal_npc_exists", zal != null)
	if zal == null:
		get_tree().quit(1)
		return
	main._on_interact(zal)
	await frames(2)
	await finish_dialogue()
	check("zal_starts_forest_clue_stage",
		Game.q(1) == "active" and Game.quest_step("q1") == "forest_clues"
		and Game.quest_collection("q1", "forest_clues").is_empty(),
		{"q1": Game.q(1), "step": Game.quest_step("q1")})

	# All three clue points appear in the forest.
	main.goto_map("forest", Vector2(560, 470))
	await frames(5)
	crossed = await approach_crypt_exit("dungeon")
	check("crypt_area_blocks_entry_with_zero_clues", crossed and main.world.key == "forest" and not main.switching
		and Game.quest_step("q1") == "forest_clues" and Game.quest_collection("q1", "forest_clues").is_empty())
	if main.world.key != "forest":
		main.goto_map("forest", Vector2(560, 470))
		await frames(5)
	var wagon := quest_point("forest_wagon")
	var banner := quest_point("forest_banner")
	var stone := quest_point("forest_stone")
	check("three_clue_points_spawn",
		wagon != null and banner != null and stone != null
		and wagon.visible and banner.visible and stone.visible)

	# Collect the first clue through the same interaction path used by the game.
	if wagon != null:
		main.player.global_position = wagon.global_position + Vector2(0, 24)
		main._on_interact(wagon)
		await frames(2)
		await finish_dialogue()
	check("first_clue_counts_once",
		Game.quest_collection("q1", "forest_clues").size() == 1
		and Game.quest_step("q1") == "forest_clues",
		Game.quest_collection("q1", "forest_clues"))
	check("duplicate_clue_is_rejected",
		Game.quest_point_interact("forest", "forest_wagon").is_empty())

	# A save/load round trip must keep the partial collection.
	Game.save_game()
	var loaded := Game.load_game()
	check("one_clue_survives_save_load",
		loaded and Game.quest_step("q1") == "forest_clues"
		and Game.quest_collection("q1", "forest_clues").size() == 1)
	Game.lang = "fa"
	gate_messages.clear()
	main.world.message.connect(record_gate_message, CONNECT_ONE_SHOT)
	crossed = await approach_crypt_exit("dungeon")
	check("crypt_area_blocks_entry_with_one_clue_after_reload", crossed and main.world.key == "forest" and not main.switching
		and Game.quest_step("q1") == "forest_clues" and Game.quest_collection("q1", "forest_clues").size() == 1)
	check("crypt_gate_shows_remaining_progress_in_persian", gate_messages.size() == 1
		and gate_messages[0].contains("۱/۲") and gate_messages[0].contains("پژواک"), gate_messages)
	Game.lang = "en"
	if main.world.key != "forest":
		main.goto_map("forest", Vector2(560, 470))
		await frames(5)
		banner = quest_point("forest_banner")
		stone = quest_point("forest_stone")

	# The second clue is sufficient; the third must remain optional.
	if banner != null:
		main.player.global_position = banner.global_position + Vector2(0, 24)
		main._on_interact(banner)
		await frames(2)
		await finish_dialogue()
	check("two_of_three_unlocks_crypt_route",
		Game.quest_collection("q1", "forest_clues").size() == 2
		and Game.quest_step("q1") == "crypt_entry",
		{"clues": Game.quest_collection("q1", "forest_clues"), "step": Game.quest_step("q1")})
	var forest_target := Game.quest_target()
	check("compass_targets_northern_crypt_exit",
		forest_target.get("map", "") == "forest" and forest_target.get("kind", "") == "exit",
		forest_target)
	check("third_clue_is_not_required",
		not Game.quest_point_available("forest", "forest_stone")
		and (stone == null or not stone.visible))

	# Enter before the Area is armed and remain there to exercise its normal watcher.
	main.goto_map("forest", Vector2(560, 130))
	crossed = await approach_crypt_exit("dungeon", false)
	check("crypt_area_allows_entry_after_the_second_clue", crossed and main.world.key == "dungeon")
	if main.world.key != "dungeon":
		main.goto_map("dungeon", Vector2(470, 700))
		await frames(5)
	var inscription := quest_point("crypt_inscription")
	check("crypt_entry_advances_to_inscription",
		Game.quest_step("q1") == "crypt_inscription"
		and inscription != null and inscription.visible,
		{"step": Game.quest_step("q1"), "inscription": inscription != null})
	check("arzhang_is_locked_before_inscription", live_arzhangs().is_empty())

	# Replay the inscription from a fresh crypt scene for the other locale.
	await read_inscription(inscription, "fa", ["دیوار را پشت", "به پهلو جاخالی", "گیج است ضربه"])
	Game.set_quest_step("q1", "crypt_inscription")
	main.goto_map("dungeon", Vector2(470, 700))
	await frames(5)
	await read_inscription(quest_point("crypt_inscription"), "en", ["wall behind you", "dodge sideways", "strike while he reels"])
	await frames(3)
	check("inscription_unlocks_single_arzhang",
		Game.quest_step("q1") == "boss_ready" and live_arzhangs().size() == 1,
		{"step": Game.quest_step("q1"), "bosses": live_arzhangs().size()})

	# Defeating the existing boss completes q1 and points back to Zal.
	var bosses := live_arzhangs()
	var arzhang: Node = bosses.front() if not bosses.is_empty() else null
	var found_arzhang := is_instance_valid(arzhang)
	if found_arzhang:
		main.player.global_position = Vector2(350, 725)
		main.player.invuln = 3.0
		await frames(60)
		check("arzhang_stays_at_his_spawn_before_the_encounter", not arzhang.engaged
			and arzhang.global_position.is_equal_approx(arzhang.home), [arzhang.global_position, arzhang.home])
		Game.v18()["seen"]["boss"] = true
		main.player.global_position = arzhang.home - Vector2(120, 0)
		await frames(12)
		check("arzhang_engages_when_the_hero_reaches_the_hall", arzhang.engaged and main.hud.boss_ui.showing())
		arzhang.hurt(1e9, false, Vector2.RIGHT)
	await frames(35)
	check("arzhang_defeat_completes_q1",
		found_arzhang and Game.is_defeated("boss")
		and Game.q(1) == "complete" and Game.quest_step("q1") == "complete",
		{"defeated": Game.is_defeated("boss"), "q1": Game.q(1), "step": Game.quest_step("q1")})
	check("completed_quest_points_back_to_zal",
		Game.objective() == Game.t("Return to Zal", "Return to Zal"),
		Game.objective())
	crossed = await approach_crypt_exit("forest")
	check("victory_leaves_the_return_to_forest_open", crossed and main.world.key == "forest")
	if main.world.key == "forest":
		crossed = await approach_crypt_exit("dungeon")
		check("victory_leaves_the_crypt_open_for_revisits", crossed and main.world.key == "dungeon"
			and Game.q(1) == "complete" and live_arzhangs().is_empty())

	# A previous save with active q1 but no new progress must skip the new clue route.
	Game.new_game("rogue")
	Game.state["tut"] = {"step": "skipped", "hits": 0, "rolls": 0}
	Game.set_q(1, "active")
	Game.state.erase("quest_progress")
	Game.state["map"] = "forest"
	Game.state["x"] = 560.0
	Game.state["y"] = 130.0
	Game.save_game()
	var legacy_loaded := Game.load_game()
	main.goto_map("forest", Vector2(560, 130))
	await frames(5)
	crossed = await approach_crypt_exit("dungeon")
	check("legacy_active_save_migrates_to_boss_ready",
		legacy_loaded and Game.quest_step("q1") == "boss_ready", Game.quest_step("q1"))
	check("legacy_save_uses_the_real_crypt_exit", crossed and main.world.key == "dungeon")
	check("legacy_save_spawns_exactly_one_arzhang",
		live_arzhangs().size() == 1, live_arzhangs().size())

	printerr("QUESTPOINTTEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(1 if not fails.is_empty() else 0)
