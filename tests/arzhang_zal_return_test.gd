extends "res://tests/crypt_inscription_handoff_test.gd"
## Walk the post-victory return from the actual quest encounter, then tap Zal.
## A fixture hit ends the fight; foes are removed to isolate wayfinding.

func _route(spec: Array) -> void:
	await super._route(spec)
	var locale: String = spec[0]
	var p: Node = main.player
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(b) or not b.engaged:
		check("arzhang_return_needs_real_encounter_" + locale, false)
		return
	b.inv = 0.0
	b.hurt(1e8, false, Vector2.RIGHT)
	await frames(36)
	check("real_victory_points_back_to_zal_" + locale, Game.q(1) == "complete" and Game.is_defeated("boss")
		and Game.fight.is_empty() and Game.compass_point("dungeon").get("to") == "forest")
	var purse: int = int(Game.state.get("gold"))
	for leg in [["dungeon", "forest"], ["forest", "village"], ["village", "elder"]]:
		if main.world.key != leg[0]:
			return
		var route := await _follow(leg[1])
		check("return_compass_reaches_%s_%s" % [leg[1], locale], route.reached, route)
		check("return_compass_avoids_walls_%s_%s" % [leg[0], locale], route.contacts == 0, route.contacts)
		if not route.reached:
			return
	var tapped := await _tap_talk()
	check("zal_talk_turns_in_the_completed_quest_" + locale,
		tapped and main.hud.dialogue.visible and Game.q(1) == "complete")
	await finish_dialogue()
	var handoff := Game.quest_target()
	check("zal_pays_once_and_points_to_jamshid_" + locale, Game.q(1) == "done" and Game.brann() == "core"
		and int(Game.state.get("gold")) - purse == 100 and handoff == Game.brann_target()
		and Game.objective() == Game.brann_objective(), [handoff, Game.objective(), int(Game.state.get("gold")) - purse])
	check("turn_in_reward_and_handoff_survive_reload_" + locale, Game.load_game() and Game.q(1) == "done"
		and Game.brann() == "core" and Game.quest_target() == handoff and int(Game.state.get("gold")) - purse == 100)
	if locale == "fa":
		await _tap_talk()
		await finish_dialogue()
		check("second_conversation_cannot_pay_again_fa", int(Game.state.get("gold")) - purse == 100)
	var core_route := await _follow("brann")
	check("core_route_reaches_jamshid_without_wall_contact_" + locale, core_route.reached and core_route.contacts == 0, core_route)
	if not core_route.reached:
		return
	var delivered := await _tap_talk()
	check("actual_touch_opens_jamshids_core_turn_in_" + locale, delivered and main.hud.dialogue.visible and Game.brann() == "core")
	await finish_dialogue()
	check("jamshid_opens_forge_and_key_survives_reload_" + locale, Game.brann() == "anvil" and Game.brann_key()
		and Game.load_game() and Game.brann() == "anvil" and Game.brann_key()
		and int(Game.state.get("gold")) - purse == 100)

func _follow(next: String) -> Dictionary:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world:
			foe.queue_free()
	await frames(20)
	var p: Node = main.player
	var started: Vector2 = p.global_position
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	var path: Array[Vector2] = []
	var contacts := 0
	var last: Vector2 = started
	var reached := false
	for i in 445:
		reached = _reached(next)
		if reached or main.switching or p.dead:
			break
		p.joy = Vector2.from_angle(compass.rotation)
		if p.get_slide_collision_count() > 0:
			contacts += 1
		last = p.global_position
		if i % 45 == 0:
			path.append(last.round())
		await frames(1)
	p.joy = Vector2.ZERO
	if main.switching:
		await frames(48)
	return {"reached": _reached(next), "contacts": contacts, "start": started.round(), "last": last.round(), "path": path}

func _reached(next: String) -> bool:
	if next in ["elder", "brann"]:
		var n: Node = main.player.near_npc
		return is_instance_valid(n) and n.get_meta("id") == next
	return main.world.key == next
