extends "res://tests/crypt_inscription_handoff_test.gd"
## Render the first warning chosen by native Arzhang AI, with the player
## staying still or walking away after the natural story approach. No boss positioning,
## attack injection, invulnerability, or camera override.

func _route(spec: Array) -> void:
	await super._route(spec)
	var locale: String = spec[0]
	var p: Node = main.player
	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(b):
		check("first_warning_boss_exists_" + locale, false)
		return
	var escape := OS.has_environment("ARZHANG_FIRST_ESCAPE")
	var before: float = Game.hp
	var warning: Dictionary = {}
	var first := -1
	var release := -1
	var hurt := -1
	var label_frames := 0
	var cleared_in_time := false
	var expected := Game.t("Step out of the sweep", "از محدودهٔ ضربه بیرون برو")
	var hud: Control = main.hud.boss_ui
	var screen := get_viewport().get_visible_rect()
	for i in 145:
		if warning.is_empty():
			for item in b.bfx.tele:
				if item.get("en") == b and not item.get("done", false):
					warning = item
					first = i
					var camera_point: Vector2 = b.get_global_transform_with_canvas().origin
					print("FIRST_WARNING ", locale, " ", item.get("kind"), " ", item.get("src"), " ", item.get("total"), " screen ", screen, " boss ", camera_point, " hero ", p.global_position)
					await _shot(locale + "_start")
					break
		if not warning.is_empty():
			if warning.get("done", false):
				if release < 0:
					release = i
					await _shot(locale + "_release")
			else:
				var has_label: bool = hud.action_l.is_visible_in_tree() and hud.action_l.text == expected
				if has_label and screen.encloses(hud.action_l.get_global_rect()):
					label_frames += 1
				if escape and i - first >= 12:
					var from_source: Vector2 = p.pc() - warning["pos"]
					p.joy = from_source.normalized()
					if not b.bfx.inside(warning) and not has_label:
						cleared_in_time = true
			if i - first == 16:
				print("HUD ", locale, " ", hud.action_l.text, " ", hud.action_l.get_global_rect())
				await _shot(locale + "_mid")
		if Game.hp < before:
			hurt = i
			await _shot(locale + "_hit")
			break
		if release >= 0 and i - release > 30:
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(3)
	var tag := locale + ("_walk" if escape else "_stand")
	print("OUTCOME ", tag, " ", [first, release, hurt, label_frames, before - Game.hp])
	check("first_native_sweep_is_not_retimed_" + tag, warning.get("src") == "sweep"
		and is_equal_approx(float(warning.get("total", 0.0)), 0.62)
		and release - first >= 35 and release - first <= 40)
	check("first_warning_has_a_readable_hud_cue_" + tag, label_frames >= (9 if escape else 32))
	check("sweep_cue_is_gone_after_release_" + tag, not hud.action_l.visible or hud.action_l.text != expected)
	check("same_contact_rule_" + tag, (hurt == -1 and cleared_in_time and is_equal_approx(before, Game.hp)) if escape
		else (hurt >= release and is_equal_approx(before - Game.hp, 8.0)), [hurt, release, cleared_in_time])

func _shot(label: String) -> void:
	var dir := OS.get_environment("ARZHANG_FIRST_SHOTS")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(label + ".png"))
