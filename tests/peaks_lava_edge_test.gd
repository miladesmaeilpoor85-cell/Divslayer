extends Node
## Measure the real southwest lava pool's unchanged hit rectangle and sample
## both legs of every corner in a renderer without relying on hue.

const DrawHazards = preload("res://scripts/hazards.gd")
const Steam = preload("res://assets/art/VFX/peaks-soft-steam.tres")
var failures := 0

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func check_render(world: Node, pool: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(190, 140)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var r: Rect2 = pool["rect"]
	var visual := DrawHazards.new()
	vp.add_child(visual)
	# Keep the world-space rectangle (its position seeds the authored rocks).
	var margin := Vector2(30, 30)
	visual.position = margin - r.position
	visual.setup(world, [pool], [])
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var bright := 0
	for sx in [1, -1]:
		for sy in [1, -1]:
			var x := int(margin.x + (0.0 if sx > 0 else r.size.x))
			var y := int(margin.y + (0.0 if sy > 0 else r.size.y))
			for sample in [Vector2i(x + sx * 6, y), Vector2i(x, y + sy * 6)]:
				var pix := img.get_pixelv(sample)
				if pix.a > 0.75 and pix.get_luminance() > 0.5:
					bright += 1
	check("lava_edges_have_eight_readable_corner_samples", bright == 8, bright)
	var out := OS.get_environment("LAVA_SCREEN_DIR")
	if out != "":
		img.save_png(out + "/boundary.png")
	vp.queue_free()

func run(main: Node) -> void:
	await get_tree().process_frame
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "done")
	Game.set_q(2, "active")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true}
	get_tree().root.size = Vector2i(1280, 576)
	main.start_world()
	await get_tree().physics_frame
	main.goto_map("peaks", Vector2(219, 806))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	for i in 144:
		await get_tree().physics_frame
	var scree := main.world.get_node_or_null("PeaksBasaltScree") as Sprite2D
	check("approved_scree_is_a_leaf_sprite_below_the_hazard_layer",
		scree != null and scree.get_child_count() == 0 and scree.z_index < main.world.hazard_layer.z_index)
	check("approved_scree_uses_its_fixed_authored_position_and_texture",
		scree != null and not scree.centered and scree.position == Vector2(247, 705)
		and scree.texture != null and scree.texture.get_size() == Vector2(325, 153))
	var vent_count := 0
	var soft_vents: Array[Vector2] = []
	for it: Dictionary in main.world.props.items:
		var spec: Dictionary = it["spec"]
		if spec.has("smoke"):
			vent_count += 1
		if spec.get("soft_steam", false):
			soft_vents.append(it["node"].position)
	check("only_the_approved_southwest_vent_uses_soft_steam",
		vent_count == 8 and soft_vents.size() == 1
		and soft_vents[0].distance_to(Vector2(126, 792)) < 2)
	check("approved_steam_is_the_full_loop", Steam.get_frame_count("default") == 16
		and Steam.get_animation_loop("default") and Steam.get_animation_speed("default") == 12.0)
	var pool: Dictionary = {}
	for h in main.world.hazards:
		if h["rect"] == Rect2(150, 650, 130, 80) and h["type"] == "lava":
			pool = h
			break
	check("southwest_static_lava_uses_the_authored_rect", not pool.is_empty())
	if pool.is_empty():
		get_tree().quit(1)
		return
	var r: Rect2 = pool["rect"]
	var inside := 0
	var outside := 0
	for sx in [1, -1]:
		for sy in [1, -1]:
			var corner := Vector2(r.position.x if sx > 0 else r.end.x, r.position.y if sy > 0 else r.end.y)
			pool["tick"] = 0.0
			if main.world.hazard_hits(Rect2(corner + Vector2(sx, sy) * 2.0, Vector2.ONE), 0.0).has("lava"):
				inside += 1
			pool["tick"] = 0.0
			if main.world.hazard_hits(Rect2(corner - Vector2(sx, sy) * 3.0, Vector2.ONE), 0.0).is_empty():
				outside += 1
	check("all_four_lava_corners_hit_only_on_the_inside", inside == 4 and outside == 4, [inside, outside])
	# Only the bottom-right corner can overlap the body here by 2 × 2 pixels.
	var initial := Game.hp
	pool["tick"] = 0.0
	main.player.global_position = r.end + Vector2(11, 32)
	for i in 3:
		await get_tree().physics_frame
	check("a_live_corner_contact_still_costs_five_health", is_equal_approx(Game.hp, initial - 5.0), initial - Game.hp)
	main.player.global_position = Vector2(219, 806)
	if DisplayServer.get_name() != "headless":
		var out := OS.get_environment("LAVA_SCREEN_DIR")
		if out != "":
			for i in 28:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/native-fa.png")
		await check_render(main.world, pool)
	main.goto_map("forest", Vector2(530, 600))
	await get_tree().physics_frame
	check("approved_scree_does_not_follow_the_hero_to_the_forest",
		main.world.key == "forest" and not main.world.has_node("PeaksBasaltScree"))
	main.goto_map("damavand", Vector2(530, 600))
	await get_tree().physics_frame
	var damavand_vents := 0
	var reskinned := 0
	for it: Dictionary in main.world.props.items:
		if it["spec"].has("smoke"):
			damavand_vents += 1
		if it["spec"].get("soft_steam", false):
			reskinned += 1
	check("damavand_vents_keep_the_original_smoke", main.world.key == "damavand"
		and damavand_vents > 0 and reskinned == 0)
	main.goto_map("peaks", Vector2(265, 808))
	await get_tree().physics_frame
	check("approved_scree_returns_once_on_reentry",
		main.world.get_children().filter(func(node: Node) -> bool: return node.name == "PeaksBasaltScree").size() == 1)
	get_tree().quit(1 if failures else 0)
