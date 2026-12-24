extends "res://tests/arzhang_zal_return_test.gd"
## Verify the real key conversation and the route when the optional Forge
## quest is tracked. Main-story progress is staged only after the key check.

func _tap_talk() -> bool:
	var n: Node = main.player.near_npc
	var giving_key: bool = is_instance_valid(n) and n.get_meta("id") == "brann" and Game.brann() == "core"
	var tapped := await super._tap_talk()
	if giving_key:
		var compass_warning := Game.t("Zal must open the eastern road", "زال باید راه شرق را از جنگل باز کند")
		var south_east := Game.t("southeast of the Ashen Peaks", "جنوب‌شرقیِ قله‌های خاکستر")
		var text := " ".join(main.hud.dialogue.lines)
		check("jamshid_names_the_forge_corner_" + Game.lang, south_east in text, text)
		check("jamshid_explains_the_early_road_seal_only_when_needed_" + Game.lang,
			(compass_warning in text) == (Game.q(2) == "not_started"), text)
	return tapped

func _route(spec: Array) -> void:
	# A fresh title/new-game lifecycle releases the previous Forge world
	# before the next fixture is created, instead of teleporting between runs.
	if main.world.key == "emberforge":
		main._quit_to_title()
		await frames(6)
		main._on_start(spec[2], false)
		await frames(12)
	await super._route(spec)
	var locale: String = spec[0]
	check("key_does_not_replace_main_story_tracking_" + locale, Game.brann_key()
		and Game.quest_target().get("map") == ("peaks" if Game.q(2) == "active" else "village"),
		[Game.q(2), Game.quest_target()])
	if not Game.brann_key() or main.world.key != "village":
		return
	# Existing story priority: after the main arcs, the Forge is tracked.
	# Keep the real player's position from the actual Jamshid conversation.
	for n in [1, 2, 3]:
		Game.state["q%d" % n] = "done"
	Game.state["c2"] = {"step": "done"}
	Game.state["c3"]={"step":"done"}
	Game.state["c4"]={"step":"done"}
	Game.state["defeated"]["alborzwarden"]=true
	Game.save_game()
	check("tracked_forge_points_to_the_real_route_" + locale, Game.quest_target() == Game.brann_target()
		and Game.quest_target().get("map") == "emberforge")
	for leg in [["village", "forest"], ["forest", "peaks"], ["peaks", "emberforge"]]:
		if main.world.key != leg[0]:
			return
		var point := Game.compass_point(leg[0])
		check("tracked_forge_keeps_actual_exit_mark_%s_%s" % [leg[0], locale], point.get("to") == leg[1])
		var route := await _forge_walk(leg[1])
		check("gameplay_arrow_reaches_%s_%s" % [leg[1], locale],
			route.reached and route.contacts == 0 and route.hazard == 0, route)
		if not route.reached:
			return
	check("forge_entry_preserves_key_and_targets_pulad_" + locale, Game.load_game() and Game.brann_key()
		and Game.brann() == "anvil" and Game.compass_point("emberforge").get("kind") == "boss"
		and str(Game.state["map"]) == "emberforge")

func _forge_walk(next: String, include_vents := false) -> Dictionary:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world:
			foe.queue_free()
	await frames(24)
	var p: Node = main.player
	var start: Vector2 = p.global_position
	var last: Vector2 = start
	var w: Node = main.world
	var path: Array[Vector2] = []
	var contacts := 0
	var danger := 0
	var compass: Node2D = w.fx.overlay.get_node("Compass")
	for i in 560:
		if main.switching or p.dead or main.world != w:
			break
		if next=="emberforge" and is_instance_valid(p.near_npc) and p.near_npc.get_meta("id","")=="forge_entrance":
			p.joy=Vector2.ZERO
			await _tap_talk()
			break
		p.joy = Vector2.from_angle(compass.rotation)
		if p.get_slide_collision_count() > 0:
			contacts += 1
		var hazards: Array = w.hazards + w.hazard_layer.vents if include_vents else w.hazards
		for h in hazards:
			if h["rect"].intersects(p.body_rect()):
				danger += 1
		last = p.global_position
		if i % 45 == 0:
			path.append(last.round())
		await frames(1)
	p.joy = Vector2.ZERO
	if main.switching:
		await frames(50)
	return {"reached": main.world.key == next, "contacts": contacts, "hazard": danger,
		"starting": start.round(), "last": last.round(), "path": path, "map": main.world.key}
