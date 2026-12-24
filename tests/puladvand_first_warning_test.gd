extends "res://tests/pulad_first_warning_test.gd"
## Play the real Forge arrival, then stage two clear positions near Puladvand.
## No attack is invoked by the fixture: the boss picks from its existing AI.

func _route(spec: Array) -> void:
	for move in ["charge", "volley"]:
		await _probe(spec, move)

func _probe(spec: Array, move: String) -> void:
	var locale: String = spec[0]
	var tag := locale + "_" + move
	Game.set_lang(locale)
	Game.set_setting("left_hand", spec[1])
	if main.world.key != "village":
		main._quit_to_title()
		await frames(6)
		main._on_start(spec[2], false)
		await frames(12)
	Game.new_game(spec[2])
	Game.Tut.skip()
	Game.state["defeated"] = {"anvilward": true}
	Game.brann_set("ignarok")
	main.player.revive()
	main.goto_map("peaks", Vector2(935, 854))
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world:
			foe.queue_free()
	await frames(45)
	var p: Node = main.player
	p.joy = Vector2.UP
	for i in 90:
		if main.switching or main.world.key != "peaks" or (is_instance_valid(p.near_npc) and p.near_npc.get_meta("id","")=="forge_entrance"):
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(2)
	await _tap_talk()
	await frames(45)
	check("puladvand_uses_the_real_forge_entrance_" + tag, main.world.key == "emberforge")
	if main.world.key != "emberforge":
		return
	var w: Node = main.world
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == w and not foe.is_in_group("bosses"):
			foe.queue_free()
	var boss: Node = w.ysort.get_node_or_null("Enemy_ignarok")
	if not is_instance_valid(boss):
		check("puladvand_native_spawn_" + tag, false)
		return
	await frames(18)
	var spawn: Vector2 = boss.global_position
	var authored_center := Vector2(656, 192)
	p.global_position = Vector2(339, 415)
	var original_hp: float = Game.hp
	await frames(84)
	check("puladvand_has_no_attacks_outside_engagement_" + tag,
		not boss.engaged and boss.moves.is_empty() and boss.bfx.shots.is_empty()
		and boss.global_position.distance_to(Vector2(656, 234)) < 0.1 and is_equal_approx(Game.hp, original_hp),
		[spawn, boss.global_position, boss.moves, boss.bfx.shots.size(), Game.fight])
	if boss.engaged or p.dead:
		# A broken baseline can start the encounter already. Keep the
		# assertion above but do not forge a second first encounter.
		return
	if move == "volley":
		boss.cd["charge"] = 6.0
	if tag == "en_volley":
		# A deliberate ranged hit must still begin the encounter from
		# the same observation point, without requiring the hero to close.
		boss.hurt(1.0, false, Vector2.ZERO)
	else:
		p.global_position = authored_center + Vector2(-270, 162)
	await frames(3)
	check("puladvand_intro_owns_first_attack_frame_" + tag,
		boss.engaged and main.hud.intro.on and boss.moves.is_empty(), [boss.moves, boss.global_position, p.global_position])
	if main.hud.intro.on:
		main.hud.intro.finish()
	var warning: Dictionary = {}
	var screen := get_viewport().get_visible_rect()
	var hud: Control = main.hud.boss_ui
	var caption := Game.t("Firebolts spread outward", "گلوله‌های آتش به هر سو می‌روند") if move == "volley" else 		Game.t("Step out of the charge lane", "از مسیر یورش کنار برو")
	var seen := 0
	var warning_frames := 0
	var shot_count := 0
	var released := false
	for i in 120:
		if warning.is_empty():
			for cue in boss.bfx.tele:
				if cue.get("en") == boss and cue.get("src") == move:
					warning = cue
					break
		if not warning.is_empty():
			if warning.get("done", false):
				released = true
				shot_count = boss.bfx.shots.size()
				break
			warning_frames += 1
			if hud.action_l.visible and hud.action_l.text == caption and screen.encloses(hud.action_l.get_global_rect()):
				seen += 1
			if warning_frames == 14:
				await _shot(tag)
		await frames(1)
	check("puladvand_preserves_native_attack_" + tag,
		released and warning.get("kind") == ("circle" if move == "volley" else "lane")
		and is_equal_approx(float(warning.get("total", 0.0)), 0.55 if move == "volley" else 0.65)
		and (move != "volley" or shot_count == 12), [warning_frames, shot_count])
	check("puladvand_action_caption_is_visible_for_the_native_windup_" + tag, seen >= warning_frames - 2
		and warning_frames >= 30, [seen, warning_frames, hud.action_l.text])
	await frames(3)
	check("puladvand_never_leaves_a_stale_windup_caption_" + tag,
		not hud.action_l.visible or hud.action_l.text != caption, hud.action_l.text)
