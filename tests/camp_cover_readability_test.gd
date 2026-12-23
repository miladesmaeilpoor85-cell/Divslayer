extends "res://tests/questpointtest.gd"
## Drawn foliage patches are pure visuals anchored to the nine real cover
## rectangles, not arbitrary areas of green terrain. Headless checks actual
## terrain instantiation and edge logic (not native-rendered appearance).
func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(9)
	main.goto_map("camp", Vector2(100, 74))
	await frames(20)
	var terrain: Node2D = main.world.get_node_or_null("Terrain")
	check("native_splat_terrain_retained", terrain != null and not main.world.get_node("Ground").visible)
	if terrain == null:
		get_tree().quit(1)
		return
	var actual: Array = main.world.grass
	check("all_nine_real_grass_rectangles", actual.size() == 9)
	check("one_visual_per_cover", terrain.get_child_count() == actual.size())
	var matches := 0
	var edges := 0
	var clean := 0
	var atlas_bounds_ok := 0
	for i in actual.size():
		var r: Rect2 = actual[i]
		var patch: Sprite2D = terrain.get_node_or_null("CoverPatch_%d" % i)
		if patch == null:
			continue
		if patch.position == r.position and patch.get_rect().size * patch.scale == r.size and not patch.centered and patch.region_enabled:
			matches += 1
		var c := r.get_center()
		# Exactly inside four edges is cover; exactly outside remains ordinary grass.
		if main.world.in_grass(c) and main.world.in_grass(Vector2(r.position.x + 0.1, c.y)) and main.world.in_grass(Vector2(r.end.x - 0.1, c.y)) and main.world.in_grass(Vector2(c.x, r.position.y + 0.1)) and main.world.in_grass(Vector2(c.x, r.end.y - 0.1)) and not main.world.in_grass(Vector2(r.position.x - 0.1, c.y)) and not main.world.in_grass(Vector2(r.end.x + 0.1, c.y)) and not main.world.in_grass(Vector2(c.x, r.position.y - 0.1)) and not main.world.in_grass(Vector2(c.x, r.end.y + 0.1)):
			edges += 1
		if patch.z_index + terrain.z_index == -8 and patch.get_child_count() == 0 and not patch.use_parent_material and patch.region_filter_clip_enabled:
			clean += 1
		var source := patch.region_rect
		var atlas: Image = patch.texture.get_image()
		if atlas == null:
			continue
		if atlas.is_compressed():
			atlas.decompress()
		var border_max := 0.0
		for x in range(int(source.position.x), int(source.end.x)):
			border_max = maxf(border_max, atlas.get_pixel(x, int(source.position.y)).a)
			border_max = maxf(border_max, atlas.get_pixel(x, int(source.end.y)-1).a)
		for y in range(int(source.position.y), int(source.end.y)):
			border_max = maxf(border_max, atlas.get_pixel(int(source.position.x), y).a)
			border_max = maxf(border_max, atlas.get_pixel(int(source.end.x)-1, y).a)
		var center_a := atlas.get_pixelv(Vector2i(source.get_center())).a
		if source.size == r.size * 2.0 and center_a > 0.9 and border_max < 0.01 and patch.texture.resource_path == "res://assets/art/Terrain/camp_cover_atlas.webp":
			atlas_bounds_ok += 1
	check("all_nine_exact_native_visual_bounds", matches == 9, matches)
	check("all_nine_native_cover_edge_checks", edges == 9, edges)
	check("all_nine_noncolliding_clipped_ground_sprites", clean == 9, clean)
	check("all_nine_atlas_alpha_borders_and_opaque_centers", atlas_bounds_ok == 9, atlas_bounds_ok)
	check("atlas_memory_budget", terrain.get_node("CoverPatch_0").texture.get_size() == Vector2(640, 1036))
	# Ordinary green ground between the authored beds stays non-cover.
	check("ordinary_green_not_mislabeled", not main.world.in_grass(Vector2(100, 250)) and not main.world.in_grass(Vector2(420, 80)))
	check("expected_checks", results.size() == 9)
	printerr("CAMP_COVER_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
