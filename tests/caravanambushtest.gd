extends Node
## Broken Caravan test. Headless checks gameplay; a graphical run also measures the first warning frame.
## Run: godot --headless --fixed-fps 60 --path . -- --test res://tests/caravanambushtest.gd
## For the isolated render check omit --headless and add --caravan-visual-only after the test path.

const Ambush = preload("res://visual3d/ambush.gd")
var main: Node
var failed := 0

func check(label: String, ok: bool, info = null) -> void:
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + label + ("" if info == null else " " + str(info)))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func forest(practice: bool) -> Node:
	Game.rehearsal = practice
	Game.practice_stage = "ForestQuickStart" if practice else ""
	Game.new_game("warrior")
	if not is_instance_valid(main.player):
		main.start_world()
		await frames(6)
	main.goto_map("village", Vector2(433, 524))
	await frames(6)
	main.goto_map("forest", Ambush.WAGON + Vector2(0, 19))
	await frames(6)
	main.player.set_physics_process(false)
	main.player.invuln = 0.0
	main.player.roll_t = 0.0
	main.player.dodge_iframes = 0.0
	main.player.move_dir = Vector2.ZERO
	return main.world.ysort.get_node_or_null("AshAmbush")

func count_enemies(kind := "") -> int:
	var n := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.world == main.world and (kind.is_empty() or enemy.type == kind) and not enemy.dead:
			n += 1
	return n

func warning_start() -> void:
	main.player.global_position = Ambush.WAGON + Vector2(-80, 0)
	await frames(3)

func pixels() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(112, 112)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = true
	add_child(viewport)
	var marker := Ambush.new()
	marker.position = Vector2(56, 56)
	viewport.add_child(marker)
	marker.set_physics_process(false)
	marker.phase = Ambush.Phase.WARNING
	marker.age = 0.0
	marker.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	var lit := 0
	for i in 8:
		var direction := Vector2.from_angle(i * TAU / 8.0)
		var found := false
		for radius in range(32, 37):
			var p := Vector2i((marker.position + direction * radius).round())
			var sample := img.get_pixelv(p)
			found = found or (sample.r > 0.55 and sample.g > 0.40 and sample.a > 0.6)
		if found:
			lit += 1
	check("all_8_boundary_samples_visible_on_first_frame", lit == 8, lit)
	viewport.queue_free()

func run(scene: Node) -> void:
	main = scene
	if Game.has_arg("--caravan-visual-only"):
		check("graphics_renderer_available", DisplayServer.get_name() != "headless")
		if failed == 0:
			await pixels()
		get_tree().quit(0 if failed == 0 else 1)
		return
	await frames(4)
	var ambush: Node = await forest(true)
	check("practice_loads_caravan_ambush", is_instance_valid(ambush))
	if not is_instance_valid(ambush):
		get_tree().quit(1)
		return
	check("practice_removes_all_forest_enemies", count_enemies() == 0, count_enemies())
	var before: float = Game.hp
	await frames(900)
	check("stationary_cart_15_seconds_no_damage", is_equal_approx(Game.hp, before) and ambush.phase == Ambush.Phase.TRACKING, before - Game.hp)
	await warning_start()
	check("stepping_away_starts_warning", ambush.phase == Ambush.Phase.WARNING and ambush.age < 0.1)
	await frames(67)
	check("no_damage_before_warning_expires", is_equal_approx(Game.hp, before) and ambush.phase == Ambush.Phase.WARNING)
	var damage: int = Game.incoming(7.0, "forest")
	await frames(18)
	check("standing_inside_takes_the_single_ambush_hit", is_equal_approx(Game.hp, before - damage), before - Game.hp)
	check("practice_completion_flag_set", bool(Game.state.get("ash_wheel_encounter", false)))
	await frames(120)
	check("no_repeat_damage_after_eruption", is_equal_approx(Game.hp, before - damage) and ambush.phase == Ambush.Phase.FINISHED)
	main.goto_map("village", Vector2(433, 524))
	await frames(6)
	main.goto_map("forest", Ambush.WAGON + Vector2(0, 19))
	await frames(6)
	var revisited: Node = main.world.ysort.get_node_or_null("AshAmbush")
	check("completed_ambush_stays_finished_on_reentry", is_instance_valid(revisited) and revisited.phase == Ambush.Phase.FINISHED)
	ambush = await forest(true)
	before = Game.hp
	await warning_start()
	main.player.global_position = ambush.global_position + Vector2(-50, 0)
	await frames(82)
	check("step_outside_avoids_damage_and_completes", is_equal_approx(Game.hp, before) and ambush.escaped
		and bool(Game.state.get("ash_wheel_encounter", false)))
	ambush = await forest(false)
	check("story_keeps_slimes_and_wraith", count_enemies("slime") > 0 and count_enemies("wraith") > 0, count_enemies())
	if DisplayServer.get_name() != "headless":
		await pixels()
	print("CARAVAN_TEST_FAILURES ", failed)
	get_tree().quit(0 if failed == 0 else 1)
