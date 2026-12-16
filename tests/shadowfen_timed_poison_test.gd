extends Node
## Trigger a real regional attack and isolate the hazard after the impact.

const BossFx = preload("res://scripts/bossfx.gd")
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func check_render(world: Node, native_pool: Dictionary, label: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(142, 142)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var source: Dictionary = native_pool.duplicate()
	var r: Rect2 = source["rect"]
	var visual := BossFx.new()
	vp.add_child(visual)
	visual.world = world
	visual.set_physics_process(false)
	var m := 30
	visual.position = Vector2(m, m) - r.position
	visual.pools.append(source)
	visual.queue_redraw()
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var bright := 0
	for sx in [1, -1]:
		for sy in [1, -1]:
			var x := m + (0 if sx > 0 else int(r.size.x))
			var y := m + (0 if sy > 0 else int(r.size.y))
			for sample in [Vector2i(x + sx * 6, y), Vector2i(x, y + sy * 6)]:
				var pix := img.get_pixelv(sample)
				if pix.a > 0.75 and pix.get_luminance() > 0.5:
					bright += 1
	check("temporary_pool_boundary_has_eight_visible_samples_" + label, bright == 8, bright)
	var out := OS.get_environment("TIMED_POISON_SCREEN_DIR")
	if out != "":
		img.save_png(out + "/boundary-" + label + ".png")
	vp.queue_free()

func run(main: Node) -> void:
	await get_tree().process_frame
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "active")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true}
	get_tree().root.size = Vector2i(1280, 576)
	main.start_world()
	await frames(2)
	main.goto_map("shadowfen", Vector2(940, 500))
	var mosquito: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world != main.world:
			continue
		if en.type == "mosquito" and en.global_position.x > 410.0 and en.global_position.x < 455.0:
			mosquito = en
		else:
			en.queue_free()
	await frames(144)
	if not is_instance_valid(mosquito):
		check("native_mosquito_exists", false)
		get_tree().quit(1)
		return
	# Keep the selected foe and put the player within its authored attack range.
	mosquito.global_position = Vector2(440, 160)
	mosquito.regional_cooldown = 0.0
	main.player.global_position = Vector2(425, 304)
	var bfx: Node = main.world.bossfx
	var warning: Dictionary = {}
	for i in 12:
		for cue in bfx.tele:
			if cue["en"] == mosquito:
				warning = cue
				break
		if not warning.is_empty():
			break
		await frames(1)
	check("mosquito_winds_up_with_its_native_54_radius_and_0_70s_warning", not warning.is_empty()
		and is_equal_approx(warning.get("r", 0.0), 54.0) and is_equal_approx(warning.get("total", 0.0), 0.7))
	if warning.is_empty():
		get_tree().quit(1)
		return
	# Let the registered regional timer fire, without unrelated follow-up attacks.
	mosquito.set_physics_process(false)
	bfx.shots.clear()
	main.player.global_position = Vector2(420, 444)
	var hp := Game.hp
	var pool: Dictionary = {}
	for i in 60:
		if not bfx.pools.is_empty():
			pool = bfx.pools[0]
			break
		await frames(1)
	check("stepping_away_avoids_impact_and_native_pool_is_82_square_for_3_4s", not pool.is_empty()
		and is_equal_approx(Game.hp, hp) and is_equal_approx(pool.get("max", 0.0), 3.4)
		and pool.get("rect", Rect2()).size == Vector2(82, 82), pool.get("rect", Rect2()))
	if pool.is_empty():
		get_tree().quit(1)
		return
	var r: Rect2 = pool["rect"]
	# Outside by 2 px, then overlapping bottom-left corner by 2 × 2 px.
	var corner := Vector2(r.position.x, r.end.y)
	main.player.global_position = corner + Vector2(-15, 32)
	await frames(60)
	check("outside_the_square_takes_no_damage", is_equal_approx(Game.hp, hp), hp - Game.hp)
	main.player.global_position = corner + Vector2(-11, 32)
	await frames(3)
	check("overlapping_only_the_live_corner_costs_five_health", is_equal_approx(Game.hp, hp - 5.0), hp - Game.hp)
	main.player.global_position = Vector2(420, 444)
	if DisplayServer.get_name() != "headless":
		var out := OS.get_environment("TIMED_POISON_SCREEN_DIR")
		if out != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/native-fa.png")
		await check_render(main.world, pool, "active")
	while float(pool["life"]) > 0.1 and bfx.pools.has(pool):
		await frames(1)
	check("pool_still_exists_at_the_end_of_its_life", bfx.pools.has(pool) and float(pool["life"]) > 0.0)
	if DisplayServer.get_name() != "headless":
		await check_render(main.world, pool, "near_expiry")
	await frames(12)
	check("pool_expires_and_no_longer_reports_poison", bfx.pools.is_empty()
		and not main.world.hazard_hits(Rect2(r.get_center(), Vector2.ONE), 0.0).has("poison"))
	get_tree().quit(1 if failures else 0)
