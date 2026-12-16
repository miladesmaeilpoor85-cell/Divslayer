extends Node
## Measure the cue in the actual game with Arzhang above the frame.
## Launch with a real renderer and ARZHANG_CUE_SHOT=/path.png for an optional capture.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func lane_for(b: Node) -> Dictionary:
	for item in main.world.bossfx.tele:
		if item.get("en") == b and item.get("kind") == "lane" and item.get("src") == "charge" and not item.get("done", false):
			return item
	return {}

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "boss_ready")
	Game.v18()["seen"]["boss"] = true
	main.start_world()
	await frames(5)
	main.goto_map("dungeon", Vector2(220, 680))
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.type != "boss":
			foe.queue_free()
	await frames(5)

	var b: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	if not is_instance_valid(b):
		check("arzhang_was_spawned", false)
		get_tree().quit(1)
		return
	var p: Node = main.player
	p.cam.position_smoothing_enabled = false
	b.global_position = Vector2(540, 505)
	p.global_position = Vector2(540, 713)
	b.gcd = 0.0
	b.busy = 0.0
	await frames(6)
	await get_tree().process_frame
	var skin: Node2D = b.get_node("Arzhang3D")
	var boss_screen: Vector2 = skin.get_global_transform_with_canvas().origin
	var live := lane_for(b)
	check("real_charge_warning_from_offscreen_covers_player",
		boss_screen.y < 0.0 and not live.is_empty() and b.bfx.in_lane(live),
		[boss_screen, live.get("total", 0)])

	var ui: Control = main.hud.boss_ui
	var rect: Rect2 = ui.action_l.get_global_rect()
	check("persian_action_survives_offscreen_and_low_fx",
		ui.action_l.is_visible_in_tree() and ui.action_l.text == "به پهلو از مسیر یورش بیرون برو"
		and get_viewport().get_visible_rect().encloses(rect), [ui.action_l.text, rect])
	var out := OS.get_environment("ARZHANG_CUE_SHOT")
	if not out.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out)

	Game.set_lang("en")
	await frames(3)
	check("english_action_uses_same_live_lane", ui.action_l.is_visible_in_tree() and ui.action_l.text == "Move sideways out of the charge lane")
	b.staggered = 0.2
	await frames(2)
	check("live_lane_takes_priority_over_strike_now",
		ui.action_l.is_visible_in_tree() and not ui.name_l.text.contains("Strike now"))
	b.staggered = 0.0
	p.global_position += Vector2(85, 0)
	await frames(4)
	check("step_out_hides_only_caption_while_lane_remains",
		not ui.action_l.visible and not lane_for(b).is_empty() and not b.bfx.in_lane(live))
	p.global_position -= Vector2(85, 0)
	await frames(4)
	check("return_to_warning_lane_restores_caption", ui.action_l.visible and not lane_for(b).is_empty())
	for i in 55:
		if b.motion.get("kind") == "dash":
			break
		await frames(1)
	await get_tree().process_frame
	check("old_caption_does_not_linger_into_dash", b.motion.get("kind") == "dash" and not ui.action_l.visible)
	get_tree().quit(1 if failures else 0)
