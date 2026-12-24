extends "res://tests/questpointtest.gd"
## Walk through the actual Forge door and first encounter. Ordinary mobs
## are removed; the boss AI, camera, attack timing, and terrain stay live.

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
	if main.world.key != "village":
		main._quit_to_title()
		await frames(6)
		main._on_start(spec[2], false)
		await frames(12)
	Game.new_game(spec[2])
	Game.Tut.skip()
	for n in [1, 2, 3]:
		Game.state["q%d" % n] = "done"
	Game.state["c2"] = {"step": "done"}
	Game.brann_set("anvil")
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
	check("pulad_uses_real_forge_entrance_" + locale, main.world.key == "emberforge", p.global_position)
	if main.world.key != "emberforge":
		return
	var w: Node = main.world
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == w and not foe.is_in_group("bosses"):
			foe.queue_free()
	await frames(15)
	var b: Node = w.ysort.get_node_or_null("Enemy_anvilward")
	if not is_instance_valid(b):
		check("pulad_native_spawn_" + locale, false)
		return
	var spawn: Vector2 = b.global_position
	await frames(30)
	check("pulad_waits_while_player_observes_entrance_" + locale, not b.engaged and b.moves.is_empty()
		and b.global_position.distance_to(spawn) < 0.1, [spawn, b.global_position, p.global_position])
	var compass: Node2D = w.fx.overlay.get_node("Compass")
	var route: Array[Vector2] = []
	var contacts := 0
	var premature := ""
	var start_hp: float = Game.hp
	for i in 420:
		if b.engaged or p.dead or get_tree().paused:
			break
		if i % 45 == 0:
			route.append(p.global_position.round())
		if p.get_slide_collision_count() > 0:
			contacts += 1
		if not b.moves.is_empty() and premature.is_empty():
			premature = b.last_move
		p.joy = Vector2.from_angle(compass.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("pulad_compass_reaches_first_introduction_" + locale,
		b.engaged and Game.fight.get("type") == "anvilward" and not p.dead and contacts == 0,
		[route, contacts, p.global_position, b.global_position, main.hud.intro.on, Game.fight])
	check("pulad_has_not_attacked_before_intro_" + locale, premature.is_empty() and b.moves.is_empty()
		and is_equal_approx(start_hp, Game.hp), [premature, b.moves, start_hp - Game.hp])
	if main.hud.intro.on:
		main.hud.intro.finish()
	if not b.engaged or p.dead:
		return
	var walk := OS.has_environment("PULAD_WALK_OUT")
	var hp_before: float = Game.hp
	var start_feet: Vector2 = p.global_position
	var sidestep := Vector2.ZERO
	var safe_before_fire := false
	var warning: Dictionary = {}
	var first := -1
	var release := -1
	var hurt := -1
	var hud: Control = main.hud.boss_ui
	var label_frames := 0
	var title_overlap_frames := 0
	var action := Game.t("Step between the fire lanes", "به فاصلهٔ میان شیارهای آتش برو")
	var screen := get_viewport().get_visible_rect()
	for i in 155:
		if warning.is_empty():
			for cue in b.bfx.tele:
				if cue.get("en") == b and not cue.get("done", false):
					warning = cue
					first = i
					if cue.get("kind") == "lane":
						var along: Vector2 = cue["b"] - cue["pos"]
						sidestep = along.normalized().orthogonal()
						if sidestep.x > 0.0:
							sidestep = -sidestep
					print("PULAD_WARNING ", locale, " ", [cue.get("src"), cue.get("kind"), cue.get("total"), p.global_position])
					break
		if not warning.is_empty():
			if warning.get("done", false) and release < 0:
				release = i
			if not warning.get("done", false):
				var active: bool = hud.action_l.visible and hud.action_l.text == action
				if active and screen.encloses(hud.action_l.get_global_rect()):
					label_frames += 1
					if hud.banner_showing() and hud.banner_a.text == Game.boss_name("anvilward"):
						title_overlap_frames += 1
				if walk and i - first >= 12:
					# Walk toward the open left gap, not toward the upper wall.
					var distance: float = (p.global_position - start_feet).dot(sidestep)
					p.joy = sidestep if distance < 55.0 else Vector2.ZERO
					if distance >= 50.0 and not active:
						safe_before_fire = true
			if i - first == 13:
				await _shot(locale)
		if Game.hp < hp_before:
			hurt = i
			break
		if release >= 0 and i - release > 18:
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(2)
	var tag := locale + ("_walk" if walk else "_stand")
	check("native_pulad_furrows_give_the_full_warning_" + tag, warning.get("src") == "furrows"
		and is_equal_approx(float(warning.get("total", 0.0)), 0.9)
		and first >= 0 and release - first >= 52 and release - first <= 56, [first, release])
	check("pulad_first_warning_has_a_contextual_caption_" + tag, label_frames >= (11 if walk else 48), label_frames)
	check("pulad_intro_title_never_overlaps_the_action_" + tag, title_overlap_frames == 0, title_overlap_frames)
	check("pulad_contact_or_safe_gap_" + tag, (hurt == -1 and safe_before_fire and is_equal_approx(Game.hp, hp_before)) if walk
		else (hurt >= release and is_equal_approx(hp_before - Game.hp, 14.0)),
		[hurt, release, safe_before_fire, hp_before - Game.hp])
	check("pulad_caption_clears_after_the_warning_" + tag, not hud.action_l.visible or hud.action_l.text != action)

func _shot(locale: String) -> void:
	var dir := OS.get_environment("PULAD_SHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(locale + ".png"))


func _tap_talk()->void:
	var button:Dictionary=main.hud.pad.buttons().get("talk",{})
	if button.is_empty():return
	var pos:Vector2=main.hud.pad.get_global_transform_with_canvas()*button["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
