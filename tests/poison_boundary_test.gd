extends Node
## In headless mode check the damage shape; a rendered run checks the cue in greyscale
## and can record the real Shadowfen scene with a phone-shaped viewport.

const DrawHazards = preload("res://scripts/hazards.gd")
var failures := 0

func check(label: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + label + " " + str(detail))

func check_render() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(200, 150)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var r := Rect2(40, 40, 120, 70)
	var visual := DrawHazards.new()
	vp.add_child(visual)
	visual.setup(null, [{"rect": r, "type": "poison"}], [])
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var bright := 0
	# Two points per corner, in the centers of the horizontal and vertical legs.
	for x in [40, 160]:
		for y in [40, 110]:
			var sx := 1 if x == 40 else -1
			var sy := 1 if y == 40 else -1
			for p in [Vector2i(x + sx * 6, y), Vector2i(x, y + sy * 6)]:
				var c := img.get_pixelv(p)
				if c.a > 0.75 and c.get_luminance() > 0.5:
					bright += 1
	check("all_eight_static_poison_corner_samples_are_visible_without_hue", bright == 8, bright)
	vp.queue_free()

func run(main: Node) -> void:
	await get_tree().process_frame
	Game.new_game("warrior")
	Game.lang = "fa"
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	get_tree().root.size = Vector2i(1280, 576)
	main.start_world()
	await get_tree().physics_frame
	main.goto_map("shadowfen", Vector2(260, 325))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	for i in 12:
		await get_tree().physics_frame

	var static_pool: Dictionary = main.world.hazards[0]
	var r: Rect2 = static_pool["rect"]
	var corner_hits := 0
	for x in [r.position.x + 2.0, r.end.x - 3.0]:
		for y in [r.position.y + 2.0, r.end.y - 3.0]:
			static_pool["tick"] = 0.0
			if main.world.hazard_hits(Rect2(x, y, 1, 1), 0.0).has("poison"):
				corner_hits += 1
	static_pool["tick"] = 0.0
	var beyond: Array = main.world.hazard_hits(Rect2(r.position - Vector2(3, 3), Vector2.ONE), 0.0)
	check("static_poison_still_damages_all_rect_corners_and_not_outside", corner_hits == 4 and beyond.is_empty(), corner_hits)
	if DisplayServer.get_name() != "headless":
		var out := OS.get_environment("POISON_SCREENSHOT")
		if out != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out)
		await check_render()
	get_tree().quit(1 if failures else 0)
