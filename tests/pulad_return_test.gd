extends "res://tests/jamshid_forge_route_test.gd"
## Follow the tracked Forge branch from a real entrance to Jamshid, including
## live exit colliders and touch interaction. Roamers are removed and the
## boss takes a fixture hit; this is a route test, not a balance test.

func _route(spec: Array) -> void:
	# The previous fixture may end in the Peaks instead of in Zabol.
	if main.world.key != "village":
		main._quit_to_title()
		await frames(6)
		main._on_start(spec[2], false)
		await frames(12)
	await super._route(spec)
	var locale: String = spec[0]
	if main.world.key != "emberforge":
		return
	var w: Node = main.world
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == w and not foe.is_in_group("bosses"):
			foe.queue_free()
	await frames(24)
	var p: Node = main.player
	var boss: Node = w.ysort.get_node_or_null("Enemy_anvilward")
	if not is_instance_valid(boss):
		check("pulad_return_uses_native_encounter_" + locale, false)
		return
	var compass: Node2D = w.fx.overlay.get_node("Compass")
	for i in 420:
		if boss.engaged or p.dead:
			break
		p.joy = Vector2.from_angle(compass.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("pulad_return_uses_native_encounter_" + locale, boss.engaged and Game.fight.get("type") == "anvilward")
	if not boss.engaged:
		return
	if main.hud.intro.on:
		main.hud.intro.finish()
	await frames(3)
	boss.inv = 0.0
	boss.hurt(1e8, false, Vector2.RIGHT)
	await frames(40)
	check("pulad_victory_tracks_jamshid_after_reload_" + locale,
		Game.is_defeated("anvilward") and Game.brann() == "anvil_done" and Game.fight.is_empty()
		and Game.load_game() and Game.brann() == "anvil_done"
		and Game.quest_target() == Game.brann_target() and Game.compass_point("emberforge").get("to") == "peaks")
	for leg in [["emberforge", "peaks"], ["peaks", "forest"], ["forest", "village"], ["village", "brann"]]:
		if main.world.key != leg[0]:
			return
		var point := Game.compass_point(leg[0])
		check("pulad_keeps_actual_return_target_%s_%s" % [leg[0], locale],
			point.get("to") == leg[1] if leg[1] != "brann" else point.get("pos") == Vector2(213, 504), point)
		var walk: Dictionary
		if leg[1] == "brann":
			walk = await _follow("brann")
		else:
			walk = await _forge_walk(leg[1], true)
		print("PULAD_RETURN ", locale, " ", leg, " ", walk)
		check("pulad_return_reaches_%s_without_wall_or_hazard_%s" % [leg[1], locale],
			walk.reached and walk.contacts == 0 and walk.get("hazard", 0) == 0, walk)
		if not walk.reached:
			return
	var purse: int = int(Game.state["gold"])
	var tapped := await _tap_talk()
	check("pulad_reward_requires_jamshid_talk_" + locale,
		tapped and main.hud.dialogue.visible and Game.brann() == "anvil_done" and int(Game.state["gold"]) == purse)
	await finish_dialogue()
	check("pulad_reward_and_upgrade_survive_disk_reload_" + locale,
		Game.brann() == "ignarok" and int(Game.state["gold"]) == purse + 350
		and Game.load_game() and Game.brann() == "ignarok" and int(Game.state["gold"]) == purse + 350
		and Game.forge_level("w") == 1 and Game.forge_level("a") == 1 and Game.brann_key())
	await _tap_talk()
	await finish_dialogue()
	check("pulad_reward_cannot_be_claimed_twice_" + locale, int(Game.state["gold"]) == purse + 350)
	# If the player returns to the main plot, the optional second Forge boss
	# must not replace the King's active objective.
	Game.state["q2"] = "active"
	Game.state["q3"] = "not_started"
	check("second_forge_boss_does_not_replace_main_plot_" + locale,
		Game.quest_target().get("map") == "peaks" and Game.objective() != Game.brann_objective())

	# Victories can end away from the initial engagement point. Stage a
	# plausible safe point beneath the arena vent, then take the same exit.
	Game.brann_set("anvil_done")
	var arena_feet := Vector2(648, 955) if locale == "fa" else Vector2(455, 874)
	main.goto_map("emberforge", arena_feet)
	await frames(36)
	var arena_exit := await _forge_walk("peaks", true)
	check("pulad_return_rejoins_the_route_from_the_south_arena_" + locale,
		arena_exit.reached and arena_exit.contacts == 0 and arena_exit.hazard == 0, arena_exit)
