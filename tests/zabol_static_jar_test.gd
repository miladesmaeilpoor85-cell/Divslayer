extends "res://tests/questpointtest.gd"
## First fixed 3D-sourced prop: verify actual Godot scene assets and collision.

const OLD := "res://assets/art/MapObjects/g_jar.png"
const NEW := "res://assets/art/MapObjects/g_jar_zabol_3d.png"
const LOCATION := Vector2(236, 352)

func _sprite_at(feet: Vector2) -> Sprite2D:
	for child in main.world.ysort.get_children():
		if child is Sprite2D and child.position == feet:
			return child
	return null

func _read_asset_path(spr: Sprite2D) -> String:
	return spr.texture.resource_path if is_instance_valid(spr) and is_instance_valid(spr.texture) else ""

func run(m: Node) -> void:
	main = m
	var expected := OLD if Game.has_arg("--expect-old") else NEW
	var role := "rogue" if Game.has_arg("--en") else "warrior"
	Game.new_game(role)
	Game.Tut.skip()
	Game.set_lang("en" if role == "rogue" else "fa")
	main.start_world()
	main.goto_map("village", Vector2(260, 355))
	await frames(32)
	var jar := _sprite_at(LOCATION)
	check("one_zabol_jar_uses_the_expected_file", _read_asset_path(jar) == expected, _read_asset_path(jar))
	if not is_instance_valid(jar):
		get_tree().quit(1)
		return
	check("other_two_zabol_jars_keep_the_original", _read_asset_path(_sprite_at(Vector2(92,205))) == OLD
		and _read_asset_path(_sprite_at(Vector2(106,210))) == OLD)
	# The original fixed jar must be a single sprite, not an overlapping
	# duplicate. The new southern district intentionally reuses the same
	# verified 2D asset at two other distinct positions.
	check("exactly_one_sprite_at_original_anchor",main.world.ysort.get_children().filter(
		func(n):return n is Sprite2D and n.position==LOCATION).size()==1)
	var north_matches: Array=main.world.ysort.get_children().filter(
		func(n):return n is Sprite2D and n.position.y<650 and _read_asset_path(n)==NEW)
	check("one_matching_asset_in_original_north",north_matches.size()==(0 if expected==OLD else 1))
	if main.world.size.y>650 and expected==NEW:
		check("south_reuses_two_separate_verified_jars",
			_read_asset_path(_sprite_at(Vector2(695,899)))==NEW and _read_asset_path(_sprite_at(Vector2(696,1248)))==NEW)
	check("same_authoring_anchor_and_sprite_layer", jar.get_parent() == main.world.ysort and not jar.centered
		and jar.position == LOCATION and jar.offset == Vector2(-36, -78)
		and jar.z_index == 0 and jar.texture.get_size() == Vector2(72, 84))
	var rgba := jar.texture.get_image()
	check("same_visible_silhouette_bounds", rgba.get_used_rect() == Rect2i(8, 3, 55, 76), rgba.get_used_rect())
	check("no_live_3d_or_extra_draw_pass_for_this_prop", jar.texture is CompressedTexture2D
		and jar.get_child_count() == 0 and not jar.texture is ViewportTexture)
	var p: CharacterBody2D = main.player
	p.joy = Vector2.LEFT
	var slides := 0
	for k in 27:
		await frames(1)
		slides += p.get_slide_collision_count()
	p.joy = Vector2.ZERO
	check("same_gameplay_stop_on_original_2d_geometry", absf(p.global_position.x - 253.0062) < 0.1 and slides >= 23 and slides <= 26,
		[p.global_position,slides])
	var out := OS.get_environment("DIVSLAYER_STATIC_JAR_SHOTS")
	if not out.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("zabol.png"))
		rgba.save_png(out.path_join("jar.png"))
		var canvas := jar.get_global_transform_with_canvas() * Vector2.ZERO
		print("ZABOL_STATIC_JAR_SCREEN_ANCHOR ", canvas)
	main.goto_map("forest", Vector2(80, 320))
	await frames(6)
	main.goto_map("village", Vector2(260, 355))
	await frames(12)
	var again := _sprite_at(LOCATION)
	check("same_asset_returns_without_baking_after_leaving_zabol", _read_asset_path(again) == expected
		and again.get_child_count() == 0)
	print("ZABOL_STATIC_JAR_FAILURES ", fails)
	get_tree().quit(0 if fails.is_empty() else 1)
