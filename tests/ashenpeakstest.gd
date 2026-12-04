extends "res://tests/questpointtest.gd"
## Follow Zal's second mission through real interactions, Areas, and vent physics.

const WAYSTONE := Vector2(486, 800)
const SHELTER := Vector2(486, 684)
const STONE_GATE := Vector2(528, 289)
const VENT_RECTS := [Rect2(467, 712, 76, 42), Rect2(445, 551, 80, 40), Rect2(430, 455, 80, 45)]
const VENT_PERIODS := [4800, 4400, 4400]
const VENT_OFFSETS := [0, 0, 2200]

var player: Node

func _kings() -> Array[Node]:
	var bosses: Array[Node] = []
	for enemy in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(enemy) and enemy.world == main.world and enemy.type == "boss2" and not enemy.dead:
			bosses.append(enemy)
	return bosses

func _remove_regular_foes() -> void:
	# Isolate damage and movement from incidental enemy attacks.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.world == main.world and enemy.type != "boss2":
			enemy.queue_free()
	await frames(2)

func _walk(action: String, reached: Callable, limit: int) -> void:
	Input.action_press(action)
	for tick in limit:
		await frames(1)
		if reached.call():
			break
	Input.action_release(action)
	await frames(2)

func _interact_with(point: Node, language: String) -> Dictionary:
	if not is_instance_valid(point):
		return {}
	Game.lang = language
	player.global_position = point.global_position + Vector2(0, 24)
	await frames(3)
	var nearest: bool = player.near_npc == point
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	var dialogue = main.hud.dialogue
	if dialogue.is_visible_in_tree():
		dialogue.skip_typing()
	var response := {"shown": nearest and dialogue.text_l.is_visible_in_tree() and dialogue.typing_done(),
		"title": str(dialogue.name_l.text), "text": str(dialogue.text_l.text)}
	await finish_dialogue()
	return response

func _point_dialogue_is_localized(response: Dictionary, point_id: String, language: String) -> bool:
	var point := Game.quest_point_definition("peaks", point_id)
	var title := str(point.get("title_" + language, ""))
	var text := str(point.get("text_" + language, ""))
	return (
		response.get("shown", false) and not title.is_empty() and not text.is_empty()
		and response.get("title") == title and str(response.get("text", "")).contains(text)
		and title != point.get("title_en" if language == "fa" else "title_fa")
	)

func _targets(position: Vector2, kind := "quest_point") -> bool:
	var target := Game.quest_target()
	return target.get("map") == "peaks" and target.get("kind") == kind and target.get("pos") == position

func _enter_from_the_forest() -> void:
	main.goto_map("forest", Vector2(1030, 440))
	await _remove_regular_foes()
	var area: Area2D
	for node in get_tree().get_nodes_in_group("exits"):
		if node.get_parent() == main.world and node.get_meta("to") == "peaks":
			area = node
			break
	var entered := [false]
	if area != null:
		area.body_entered.connect(func(body: Node2D): entered[0] = body == player, CONNECT_ONE_SHOT)
	for tick in 60:
		if main.world.exits_armed:
			break
		await frames(1)
	await _walk("move_right", func(): return main.world.key == "peaks", 65)
	check("eastern_forest_area_leads_to_the_peaks", entered[0] and main.world.key == "peaks")
	if main.world.key != "peaks":
		main.goto_map("peaks", Vector2(573, 890))
	await _remove_regular_foes()

func _reload_peaks() -> bool:
	var loaded := Game.load_game()
	if loaded and Game.state.get("map") == "peaks":
		var feet := Vector2(float(Game.state["x"]), float(Game.state["y"]))
		main.goto_map("peaks", feet)
		await _remove_regular_foes()
		return true
	return false

func _test_hot_and_cold_vents() -> void:
	var layer: Node = main.world.hazard_layer
	var entries: Array = main.world.data.get("chLava", [])
	var matches: bool = layer.vents.size() == VENT_RECTS.size() and entries.size() >= VENT_RECTS.size()
	var gated_count := 0
	var seen: Array[Rect2] = []
	for raw in entries:
		var bounds := Rect2(float(raw["x"]), float(raw["y"]), float(raw["w"]), float(raw["h"]))
		var index := VENT_RECTS.find(bounds)
		if raw.get("until_defeated") == "boss2":
			gated_count += 1
		if index >= 0:
			matches = (matches and raw.get("period") == VENT_PERIODS[index] and raw.get("offset", 0) == VENT_OFFSETS[index]
				and raw.get("until_defeated") == "boss2")
			if not seen.has(bounds):
				seen.append(bounds)
	check("three_authored_fissures_have_their_own_timing_and_defeat_gate", matches and gated_count == 3 and seen.size() == 3)
	if layer.vents.size() != 3:
		return
	var vent: Dictionary = layer.vents[0]
	var mark: Rect2 = vent["rect"]
	player.global_position = mark.get_center()
	player.invuln = 0.0
	player.clear_statuses()
	var hp := Game.hp
	layer.lava_t = 2.65
	await frames(34)
	check("fissure_warning_does_not_hurt_the_hero", vent["warn"] and not vent["hot"] and Game.hp == hp)
	layer.lava_t = 3.55
	await frames(35)
	check("hot_fissure_damages_and_burns_the_hero", vent["hot"] and not vent["warn"] and Game.hp < hp
		and player.statuses.has("burn"), {"hp_lost": hp - Game.hp})
	check("ridge_fissures_alternate_instead_of_erupting_together", layer.vents[1]["hot"] and not layer.vents[2]["hot"])
	player.clear_statuses()
	player.invuln = 0.0
	Game.hp = Game.max_hp()

func _shelter_is_safe_after_a_cold_crossing() -> void:
	var layer: Node = main.world.hazard_layer
	layer.lava_t = 0.0
	player.global_position = WAYSTONE + Vector2(0, 24)
	player.invuln = 0.0
	player.clear_statuses()
	await frames(3)
	var area := main.world.find_child("PeaksShelter", true, false) as Area2D
	var entered := [false]
	if area != null:
		area.body_entered.connect(func(body: Node2D): entered[0] = body == player, CONNECT_ONE_SHOT)
	var hp := Game.hp
	await _walk("move_up", func(): return player.global_position.y <= SHELTER.y, 65)
	check("walking_from_the_south_crosses_the_cool_fissure_and_reaches_the_real_shelter",
		entered[0] and player.global_position.y <= SHELTER.y
		and Game.quest_step("q2") == "peaks_ridge" and Game.hp == hp and not player.statuses.has("burn"),
		{"entered": entered[0], "step": Game.quest_step("q2"), "hp_lost": hp - Game.hp})
	check("shelter_advances_the_compass_to_the_stone_gate", _targets(STONE_GATE) and _kings().is_empty())

func _verify_quenched_fissures(label: String) -> void:
	var layer: Node = main.world.hazard_layer
	layer.lava_t = 3.55
	player.global_position = VENT_RECTS[0].get_center()
	player.invuln = 0.0
	player.clear_statuses()
	var hp := Game.hp
	await frames(38)
	var cold: bool = layer.vents.size() == VENT_RECTS.size()
	for vent in layer.vents:
		cold = cold and VENT_RECTS.has(vent["rect"]) and vent.get("quenched", false) and not vent["hot"] and not vent["warn"]
	check(label, cold and Game.hp == hp and not player.statuses.has("burn"), {"hp_lost": hp - Game.hp})

func run(m: Node) -> void:
	main = m
	await frames(1)
	Game.new_game("warrior")
	Game.state["tut"] = {"step": "skipped", "hits": 0, "rolls": 0}
	Game.state["defeated"] = {"boss": true}
	Game.set_q(1, "complete")
	Game.v18()["seen"]["boss2"] = true
	main.start_world()
	player = main.player
	await frames(5)
	var zal := npc("elder")
	await _interact_with(zal, "en")
	check("first_return_to_zal_pays_q1_before_starting_q2", Game.q(1) == "done" and Game.q(2) == "not_started")
	await _interact_with(zal, "fa")
	check("second_zal_dialogue_starts_the_ashen_peaks_approach", Game.q(2) == "active"
		and Game.quest_step("q2") == "peaks_approach" and _targets(WAYSTONE)
		and Game.objective().contains("سنگِ کاروان"), Game.objective())

	await _enter_from_the_forest()
	var waystone := quest_point("peaks_waystone")
	var stone_gate := quest_point("peaks_stone_gate")
	check("first_entry_spawns_the_waystone_without_a_live_king_or_stone_gate",
		waystone != null and waystone.visible and waystone.global_position.is_equal_approx(WAYSTONE)
		and (stone_gate == null or not stone_gate.visible) and _kings().is_empty())
	player.global_position = SHELTER + Vector2.LEFT * 100.0
	await frames(3)
	await _walk("move_right", func(): return player.global_position.x >= SHELTER.x, 55)
	check("approaching_the_shelter_from_the_west_cannot_skip_the_waystone",
		player.global_position.x >= SHELTER.x and Game.quest_step("q2") == "peaks_approach" and _kings().is_empty())
	var response := await _interact_with(waystone, "fa")
	check("persian_waystone_dialogue_activates_crossing_and_targets_the_shelter",
		_point_dialogue_is_localized(response, "peaks_waystone", "fa") and Game.quest_step("q2") == "peaks_crossing"
		and _targets(SHELTER) and _kings().is_empty(), response)
	check("waystone_has_no_extra_completion_text", response.get("text") == Game.quest_point_definition("peaks", "peaks_waystone")["text_fa"])

	var loaded := await _reload_peaks()
	check("waystone_progress_survives_reload_without_spawning_the_king",
		loaded and Game.quest_step("q2") == "peaks_crossing" and _targets(SHELTER) and _kings().is_empty())
	await _test_hot_and_cold_vents()
	await _shelter_is_safe_after_a_cold_crossing()
	loaded = await _reload_peaks()
	stone_gate = quest_point("peaks_stone_gate")
	check("shelter_progress_persists_and_the_stone_gate_is_visible_after_reload",
		loaded and Game.quest_step("q2") == "peaks_ridge" and stone_gate != null and stone_gate.visible
		and stone_gate.global_position.is_equal_approx(STONE_GATE) and _kings().is_empty())
	var gate_body: Node = main.world.get_node_or_null("PeaksStoneGate")
	var gate_collision: CollisionShape2D = null
	if gate_body != null and gate_body.get_child_count() > 0:
		gate_collision = gate_body.get_child(0) as CollisionShape2D
	check("stone_gate_collider_is_latched_before_interaction", gate_collision != null and not gate_collision.disabled)
	response = await _interact_with(stone_gate, "en")
	var bosses := _kings()
	check("english_stone_gate_dialogue_unlocks_exactly_one_king",
		_point_dialogue_is_localized(response, "peaks_stone_gate", "en") and Game.quest_step("q2") == "boss_ready"
		and Game.quest_target().get("kind") == "boss" and bosses.size() == 1, response)
	var king: Node = bosses.front() if bosses.size() == 1 else null
	check("opened_gate_has_no_collider_and_king_waits_at_home", gate_collision != null and gate_collision.disabled
		and king != null and not king.engaged and king.global_position.is_equal_approx(king.home))
	if king != null:
		await _walk("move_up", func(): return king.engaged, 45)
	check("walking_north_through_the_open_gate_engages_the_king",
		king != null and king.engaged and player.global_position.y < STONE_GATE.y)
	loaded = await _reload_peaks()
	bosses = _kings()
	check("boss_ready_reload_keeps_a_single_encounter", loaded and Game.quest_step("q2") == "boss_ready" and bosses.size() == 1)
	if not bosses.is_empty():
		bosses[0].hurt(1e9, false, Vector2.RIGHT)
		await frames(12)
	check("defeating_the_king_completes_q2_and_restores_the_return_to_zal",
		Game.is_defeated("boss2") and Game.q(2) == "complete" and Game.quest_target().get("map") == "village")
	await _verify_quenched_fissures("victory_quenches_the_active_fissures_without_burn_damage")
	main.goto_map("peaks", Vector2(573, 890))
	await _remove_regular_foes()
	check("reentry_does_not_respawn_the_defeated_king", _kings().is_empty())
	await _verify_quenched_fissures("fissures_stay_cold_after_reentry")

	Game.new_game("warrior")
	Game.state["tut"] = {"step": "skipped", "hits": 0, "rolls": 0}
	Game.set_q(1, "done")
	Game.set_q(2, "active")
	Game.state.erase("quest_progress")
	main.goto_map("peaks", Vector2(573, 890))
	await _remove_regular_foes()
	check("legacy_active_q2_with_no_step_still_spawns_the_king", Game.quest_step("q2").is_empty()
		and _kings().size() == 1 and Game.quest_target().get("kind") == "boss")

	Game.rush = {"map": "peaks", "type": "boss2", "i": 1, "hp": 1200.0, "dmg": 1.0}
	main.goto_map("peaks", Vector2(573, 890))
	await frames(4)
	check("boss_rush_preserves_the_king_and_excludes_campaign_fissures", main.world.rush and _kings().size() == 1
		and main.world.hazard_layer.vents.is_empty())
	Game.rush = {}

	print("ASHEN_PEAKS_TEST_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
