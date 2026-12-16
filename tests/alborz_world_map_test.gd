extends "res://tests/wyrm_door_route_test.gd"
## Walk through the real Chapter IV pass and eyrie gates; inspect the parchment opened via HUD touch.

const Atlas = preload("res://scripts/ui/world_map.gd")
const ALBORZ := "alborz"
const EYRIE := "alborz_eyrie"
var prior_local_map: WeakRef

func run(m: Node) -> void:
	main = m
	var locale := "fa" if Game.has_arg("--fa") else "en"
	get_tree().root.size = Vector2i(1280, 576) if locale == "fa" else Vector2i(854, 400)
	Game.new_game("warrior")
	Game.set_lang(locale)
	Game.Tut.skip()
	for o in ["sound", "music", "shake"]:
		Game.set_setting(o, false)
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", locale == "en")
	Game.set_setting("ui", 2 if locale == "en" else 1)
	Game.state["level"] = 20
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true,
		"ancientwyrm": true, "kondrow": true, "zahhak": true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.set_step("pass")
	main.start_world()
	await frames(9)
	main.goto_map("peaks", Vector2(985, 226))
	await clear_roamers()
	await follow("peaks", 330)
	await frames(42)
	check("actual_compass_gate_enters_pass_" + locale, main.world.key == ALBORZ and Game.Ch4.step() == "rescue", main.world.key)
	if main.world.key == ALBORZ:
		await appraise(ALBORZ, "npc", locale)
		# Set the alternate campaign checkpoint before taking the real eyrie door.
		Game.Ch4.set_step("done")
		main.goto_map(ALBORZ, Vector2(1343, 532))
		await frames(45)
		await follow(ALBORZ, 110)
		await frames(42)
		check("actual_pass_exit_enters_eyrie_" + locale, main.world.key == EYRIE, main.world.key)
		if main.world.key == EYRIE:
			await appraise(EYRIE, "boss", locale)
	done()

func appraise(map_key: String, kind: String, locale: String) -> void:
	var prefix := map_key + "_" + locale
	var prev: Vector2 = main.player.global_position
	var pause: Control = main.hud.pause
	if locale == "en":
		# Alternate real Menu→Map route in the mirrored controls layout.
		await tap_control(main.hud.menu_btn)
		if pause.visible:
			await tap_control(pause._tabs["map"])
	else:
		await tap_control(main.hud.minimap)
	var tally := fails.size()
	check("tap_real_hud_opens_paused_map_" + prefix, pause.visible and pause.tab == "map" and get_tree().paused)
	var wm: Control = null
	for node in pause.body.find_children("*", "Control", true, false):
		if node.get_script() == Atlas:
			wm = node
	var local_map: Control = wm.get_parent().get_child(0) if is_instance_valid(wm) else null
	var title: Label = pause.body.get_child(0).get_child(1) if pause.body.get_child_count() > 0 else null
	check("new_local_map_and_current_region_title_" + prefix, is_instance_valid(local_map) and local_map.is_visible_in_tree()
		and is_instance_valid(title) and title.text == Game.map_title(map_key))
	if map_key == ALBORZ and is_instance_valid(local_map):
		prior_local_map = weakref(local_map)
	elif map_key == EYRIE:
		check("old_pause_map_control_freed_after_travel_" + prefix, prior_local_map != null and prior_local_map.get_ref() == null)
	var goal: Dictionary = Game.quest_target()
	check("authored_goal_is_unmodified_" + prefix, goal.get("map") == map_key and goal.get("kind") == kind, goal)
	check("current_region_has_visible_tile_" + prefix, is_instance_valid(wm) and wm.here == ALBORZ and Atlas.LAYOUT.has(ALBORZ))
	var visible_goal: String = wm.call("marker_region", goal) if is_instance_valid(wm) and wm.has_method("marker_region") else str(goal.get("map", ""))
	check("goal_region_has_visible_tile_" + prefix, visible_goal == ALBORZ and Atlas.LAYOUT.has(ALBORZ))
	if is_instance_valid(wm) and Atlas.LAYOUT.has(ALBORZ):
		var tile_rect := Rect2(wm._pos(ALBORZ) - wm.tile() / 2.0, wm.tile())
		var inside := Rect2(Vector2.ZERO, wm.size).encloses(tile_rect)
		var clipper := pause.body.get_parent() as ScrollContainer
		check("alborz_tile_fits_player_map_" + prefix, inside and clipper.get_global_rect().has_point(wm.get_global_transform() * wm._pos(ALBORZ)), tile_rect)
		check("tile_uses_existing_region_ground_" + prefix, wm._ground(ALBORZ) == load(Game.ART + "Maps/alborz_ground.svg"))
		if map_key == EYRIE:
			check("eyrie_uses_existing_ground_" + prefix, wm._ground(EYRIE) == load(Game.ART + "Maps/alborz_eyrie_ground.svg"))
		var p: Vector2 = wm.get_global_transform() * wm._pos(ALBORZ)
		await tap_at(p)
		check("actual_touch_selects_alborz_" + prefix, wm.picked == ALBORZ)
		check("atlas_hits_and_captions_fit_without_overlap_" + prefix, atlas_fits(wm))
		var has_pass_road := false
		for e in Game.world_graph().get(ALBORZ, {}).get("exits", []):
			has_pass_road = has_pass_road or (e.get("to") == "peaks" and Atlas.LAYOUT.has("peaks"))
		check("peaks_road_has_two_map_endpoints_" + prefix, has_pass_road)
	else:
		check("actual_touch_selects_alborz_" + prefix, false)
		check("peaks_road_has_two_map_endpoints_" + prefix, false)
	if not OS.get_environment("SHOTS").is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		check("captured_real_atlas_" + prefix, image.save_png(OS.get_environment("SHOTS").path_join(prefix + ".png")) == OK)
	if pause.visible:
		for node in pause.nav.get_children():
			if node is Button:
				await tap_control(node)
				break
	check("real_resume_preserves_player_and_objective_" + prefix, not pause.visible and not get_tree().paused and main.world.key == map_key and main.player.global_position.is_equal_approx(prev) and Game.quest_target() == goal, tally)
	if map_key == EYRIE:
		var pad: Control = main.hud.pad
		var point: Vector2 = pad.get_global_transform_with_canvas() * Vector2(pad.size.x * (.78 if locale == "en" else .22), pad.size.y * .60)
		var press := InputEventScreenTouch.new()
		press.index = 9
		press.position = point
		press.pressed = true
		get_viewport().push_input(press, true)
		var drag := InputEventScreenDrag.new()
		drag.index = 9
		drag.position = point + Vector2(30, 0)
		drag.relative = Vector2(30, 0)
		get_viewport().push_input(drag, true)
		await frames(9)
		check("fresh_stick_moves_after_eyrie_map_resume_" + prefix, main.player.global_position.x > prev.x + .1 and pad.joy_id == 9, [main.player.global_position, prev])
		press.pressed = false
		press.position = drag.position
		get_viewport().push_input(press, true)
		check("fresh_stick_releases_after_eyrie_map_resume_" + prefix, pad.joy_id == -1 and main.player.joy == Vector2.ZERO)

func atlas_fits(wm: Control) -> bool:
	var canvas := Rect2(Vector2.ZERO, wm.size)
	var hits: Array[Rect2] = []
	var captions: Array = []
	for k in Atlas.LAYOUT:
		var hit: Rect2 = wm._hit_rect(k)
		if not canvas.encloses(hit) or wm._ground(k) == null:
			return false
		for h in hits:
			if hit.intersects(h):
				return false
		hits.append(hit)
		var runs: Array = wm._caption(k)
		if runs.is_empty():
			return false
		for run in runs:
			var r := Rect2(run[2] + Vector2(-2, -float(run[1])), Vector2(float(run[3]) + 4, float(run[1]) + 4))
			if not canvas.encloses(r):
				return false
			# One region may use two adjoining lines; different regions may not overlap.
			for n in captions:
				if n[0] != k and r.intersects(n[1]):
					return false
			captions.append([k, r])
	return true

func tap_control(control: Control) -> void:
	await tap_at(control.get_global_rect().get_center())

func tap_at(p: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 4
		ev.pressed = down
		ev.position = p
		get_viewport().push_input(ev, true)
		await frames(2)
