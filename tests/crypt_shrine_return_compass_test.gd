extends "res://tests/questpointtest.gd"
## Walk through the actual Forest exit, use contextual touch at the inscription,
## then approach Arzhang. Remove roamers only to isolate the encounter handoff.

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	var saved: Dictionary = Game.settings.duplicate()
	var saved_lang: String = Game.lang
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	Game.set_setting("compass", 1)
	main.start_world()
	await frames(9)
	for spec in [["fa", false, "warrior"], ["en", true, "rogue"]]:
		await _route(spec)
	for k in ["sound", "music", "shake", "ui", "fx", "compass", "left_hand"]:
		Game.set_setting(k, saved[k])
	Game.set_lang(saved_lang)
	get_tree().quit(0 if fails.is_empty() else 1)

func _route(spec: Array) -> void:
	var locale: String = spec[0]
	Game.set_lang(locale)
	Game.set_setting("left_hand", spec[1])
	Game.new_game(spec[2])
	Game.Tut.skip()
	main.player.revive()
	Game.elder_lines()
	Game.quest_point_interact("forest", "forest_banner")
	Game.quest_point_interact("forest", "forest_wagon")
	main.goto_map("forest", Vector2(560, 127))
	await frames(45)
	var p: Node = main.player
	p.joy = Vector2.UP
	for i in 115:
		if main.switching or main.world.key != "forest":
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(47)
	check("uses_real_crypt_exit_" + locale, main.world.key == "dungeon"
		and Game.quest_step("q1") == "crypt_inscription" and live_arzhang_count() == 0, p.global_position)
	if main.world.key != "dungeon":
		return
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world:
			foe.queue_free()
	await frames(4)
	# Deliberately use the real optional exit before following the main
	# compass. No stage or player relocation after the Crypt arrival.
	p.joy=Vector2.LEFT
	for i in 200:
		if p.global_position.x<=93.0: break
		await frames(1)
	p.joy=Vector2.UP
	for i in 140:
		if main.switching or main.world.key!="dungeon" or (is_instance_valid(p.near_npc) and p.near_npc.get_meta("id","")=="shrine_entrance"): break
		await frames(1)
	p.joy=Vector2.ZERO
	await frames(2)
	await _tap_talk()
	await frames(48)
	check("intentional_entry_uses_actual_weight_shrine_"+locale,main.world.key=="shrine_weight", [main.world.key,p.global_position])
	if main.world.key!="shrine_weight": return
	p.joy=Vector2.DOWN
	for i in 130:
		if main.switching or main.world.key!="shrine_weight": break
		await frames(1)
	p.joy=Vector2.ZERO
	await frames(48)
	check("real_shrine_exit_preserves_crypt_stage_and_uses_authored_feet_"+locale,
		main.world.key=="dungeon" and p.global_position.distance_to(Vector2(92,696))<.02 and Game.quest_step("q1")=="crypt_inscription",
		[main.world.key,p.global_position,Game.quest_step("q1")])
	if main.world.key!="dungeon": return
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world==main.world:foe.queue_free()
	await frames(6)
	check("real_tablet_remains_minimap_target_"+locale,Game.compass_point("dungeon").get("pos")==Vector2(760,540))
	var point := quest_point("crypt_inscription")
	if not is_instance_valid(point):
		check("live_inscription_" + locale, false)
		return
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	var slides := 0
	var steps := 0
	for i in 470:
		if p.near_npc == point or p.dead:
			break
		p.joy = Vector2.from_angle(compass.rotation)
		if p.get_slide_collision_count() > 0:
			slides += 1
		steps = i + 1
		await frames(1)
	p.joy = Vector2.ZERO
	var reading_spot: Vector2 = p.global_position
	check("compass_walk_reaches_contextual_inscription_" + locale, p.near_npc == point and slides == 0, [reading_spot, steps, slides])
	if p.near_npc != point:
		return
	var tapped := await _tap_talk()
	check("touch_opens_inscription_before_fight_intro_" + locale, tapped and main.hud.dialogue.visible
		and not main.hud.intro.on and Game.fight.is_empty()
		and Game.quest_step("q1") == "boss_ready" and live_arzhang_count() == 1)
	var direction := Game.t("hall to the southeast", "تالارِ جنوب‌شرقی")
	check("inscription_explains_where_to_go_" + locale, not main.hud.dialogue.lines.is_empty()
		and str(main.hud.dialogue.lines[0]).contains(direction))
	var boss: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(boss):
		return
	var spawn: Vector2 = boss.global_position
	await finish_dialogue()
	await frames(72)
	check("arzhang_waits_after_reading_" + locale, not main.hud.intro.on and not boss.engaged
		and boss.global_position.is_equal_approx(spawn) and Game.fight.is_empty(),
		[reading_spot, spawn, boss.global_position, p.global_position, main.hud.intro.on, boss.engaged])
	if not boss.engaged:
		for i in 120:
			if main.hud.intro.on or boss.engaged:
				break
			p.joy = Vector2.from_angle(compass.rotation)
			await frames(1)
	p.joy = Vector2.ZERO
	check("following_boss_objective_starts_single_encounter_" + locale,
		boss.engaged and main.hud.intro.on and Game.fight.get("type") == "boss"
		and live_arzhang_count() == 1 and p.global_position.distance_to(reading_spot) > 40.0
		and boss.moves.is_empty() and boss.global_position.is_equal_approx(spawn),
		[reading_spot, p.global_position, boss.engaged, main.hud.intro.on])
	if main.hud.intro.on:
		main.hud.intro.finish()
	await frames(4)

func _tap_talk() -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	if button.is_empty():
		return false
	var pos: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = pos
		event.pressed = down
		get_viewport().push_input(event, true)
		await frames(1)
	return true
