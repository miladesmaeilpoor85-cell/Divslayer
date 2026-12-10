extends Node
## Native King boulder: isolate the first targeted rock so other attacks can't hide edges.

const Fixture = preload("res://tests/bosstest.gd")
const TARGET := Vector2(650, 520)
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func snapshot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dir := OS.get_environment("KING_BOULDER_SHOTS")
	if dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(dir.path_join(label + ".png"))

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(5)
	var setup := Fixture.new()
	add_child(setup)
	setup.main = main
	var b: Node = await setup.arena("boss2", true, false)
	setup.hold(b)
	b.ph = 3
	b.hp = b.max_hp * 0.25
	b.vent_t = 9999.0
	b.last_move = "boulders"
	b.global_position = Vector2(620, 438)
	var p: Node = main.player
	p.cam.position_smoothing_enabled = false
	p.global_position = TARGET + Vector2(52.0, 12.0)
	var fx: Node = main.world.bossfx
	fx.clear()
	b._throw_boulders(TARGET, 5)
	check("phase_three_native_volley_keeps_five_rocks_and_timing", fx.lobs.size() == 5
		and is_equal_approx(float(fx.lobs.front()["total"]), 1.05)
		and is_equal_approx(float(fx.lobs.back()["total"]), 1.61))
	var first: Dictionary = fx.lobs.front()
	check("king_boulder_shows_the_full_existing_impact_radius",
		visible_radius(fx, first) == 56.0 and first["r"] == 48.0, visible_radius(fx, first))
	fx.clear()

	# Non-King callers keep their legacy presentation.
	fx.lob(TARGET - Vector2(0, 100), TARGET, 1.0, 44.0, b, 0.9, Color.WHITE, "ice")
	check("unrelated_lobs_keep_original_visual_radius", visible_radius(fx, fx.lobs.front()) == 44.0)

	var outcome := []
	for radius in [46, 52, 58]:
		fx.clear()
		fx.dmg_by.clear()
		Game.hp = Game.max_hp()
		p.global_position = TARGET + Vector2(radius, 12)
		p.invuln = 0.0
		p.dodge_iframes = 0.0
		b._throw_boulders(TARGET, 1)
		await frames(18)
		check("warning_precedes_any_damage_at_%d" % radius,
			is_equal_approx(Game.hp, Game.max_hp()) and fx.lobs.size() == 1)
		if radius == 52:
			await snapshot("annulus")
		await frames(51)
		outcome.append(float(fx.dmg_by.get("boulders", 0.0)))
	check("same_native_damage_inside_and_none_outside",
		outcome[0] > 0.0 and outcome[0] == outcome[1] and outcome[2] == 0.0, outcome)
	get_tree().quit(1 if failures else 0)

func visible_radius(fx: Node, lob: Dictionary) -> float:
	# Legacy baseline did not expose a drawing radius, and drew lob.r directly.
	return float(fx.call("_lob_warning_radius", lob)) if fx.has_method("_lob_warning_radius") else float(lob["r"])
