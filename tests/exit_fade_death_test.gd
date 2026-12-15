extends "res://tests/questpointtest.gd"
## Walk through the actual Shadowfen east door and let the existing poison
## engine tick while the travel fade runs. No fights or balance changes.

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(9)
	for loc in ["fa", "en"]:
		Game.set_lang(loc)
		Game.set_setting("left_hand", loc == "en")
		await _cross(loc, false)
		await _cross(loc, true)
		await _cross(loc, true, true)
		await _forest_to_village(loc)
	print("EXIT_FADE_DEATH_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func _cross(loc: String, lethal: bool, reload := false) -> void:
	var label := loc + ("_lethal" if lethal else "_nonlethal") + ("_continue" if reload else "")
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "active")
	Game.state["gold"] = 100
	main.player.revive()
	Game.hp = 1.0 if lethal else 20.0
	main.goto_map("shadowfen", Vector2(1085, 654))
	await frames(44)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world == main.world:
			e.queue_free()
	await frames(4)
	var p: Node = main.player
	var current: Node = main.world
	var saved: String = FileAccess.get_file_as_string(Game.SAVE_PATH)
	var entered: Array = []
	var deaths: Array = []
	var on_death := func(): deaths.append([main.world.key, main.switching])
	p.died.connect(on_death, CONNECT_ONE_SHOT)
	# Schedule the next poison tick on the real outgoing door signal; do not
	# manually invoke take_hit, the death handler, the travel, or a save.
	current.exit_reached.connect(func(to, _spawn):
		entered.append([to, main.switching])
		p.apply_status("poison", 0.12, 1.0)
		p.statuses["poison"]["tick"] = 0.08
	, CONNECT_ONE_SHOT)
	_stick(Vector2.RIGHT, true)
	for i in 45:
		if not entered.is_empty():
			break
		await frames(1)
	_stick(Vector2.RIGHT, false)
	check("real_east_exit_started_" + label, entered == [["peaks", true]], entered)
	for i in 92:
		await get_tree().process_frame
	if p.died.is_connected(on_death):
		p.died.disconnect(on_death)
	var panel: Control = main.hud.death
	var body: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	if not lethal:
		check("nonlethal_tick_still_allows_travel_" + label, main.world.key == "peaks"
			and not main.switching and not p.dead and Game.hp < 20.0 and Game.hp > 0.0
			and int(Game.state["gold"]) == 100, [main.world.key, Game.hp, deaths])
		check("nonlethal_saves_real_arrival_" + label, body.get("state", {}).get("map") == "peaks"
			and is_equal_approx(float(body.get("hp", -1.0)), Game.hp) and not panel.visible)
		return

	check("status_tick_kills_in_original_map_during_fade_" + label, deaths == [["shadowfen", true]] and Game.hp == 0.0, deaths)
	check("lethal_never_commits_arrival_" + label, main.world == current and not main.switching
		and Game.state.get("map") == "shadowfen" and FileAccess.get_file_as_string(Game.SAVE_PATH) == saved,
		[main.world.key, Game.state.get("map"), body.get("state", {}).get("map"), body.get("hp")])
	check("source_visible_under_death_overlay_" + label, panel.visible and get_tree().paused
		and main.hud.fade.modulate.a <= 0.0001 and main.world.key == "shadowfen")
	if reload:
		# Tear down the old scene without using Save & Quit, as on a fresh
		# launch. The real title button must read the pre-crossing save.
		main.world.queue_free()
		main.hud.queue_free()
		main.player = null
		main.world = null
		main.hud = null
		get_tree().paused = false
		await frames(3)
		main.show_menu()
		await frames(6)
		var cont := main.menu.find_child("Continue", true, false) as Button
		check("title_has_continue_" + label, is_instance_valid(cont) and cont.is_visible_in_tree())
		if is_instance_valid(cont):
			await _tap(cont)
		await frames(4)
		check("continue_loads_prior_living_checkpoint_" + label, main.menu == null and main.player != null
			and main.world.key == "shadowfen" and not main.player.dead and Game.hp == 1.0
			and main.player.global_position.distance_to(Vector2(1085, 654)) < 0.1
			and int(Game.state["gold"]) == 100 and not main.switching and not get_tree().paused,
			[main.world.key if main.world != null else "", Game.hp, Game.state["gold"]])
		return
	if panel.visible:
		await _tap(panel.home_btn)
	await frames(4)
	check("real_respawn_button_takes_one_penalty_" + label, main.world.key == "village" and not p.dead
		and not main.switching and not panel.visible and not get_tree().paused
		and int(Game.state["gold"]) == 80 and Game.hp > 0.0,
		[main.world.key, Game.state["gold"], Game.hp])

func _forest_to_village(loc: String) -> void:
	var p: Node = main.player
	p.revive()
	main.goto_map("forest", Vector2(63, 326))
	await frames(44)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world == main.world:
			e.queue_free()
	await frames(3)
	_stick(Vector2.LEFT, true)
	for i in 55:
		if main.switching:
			break
		await frames(1)
	_stick(Vector2.LEFT, false)
	await frames(42)
	check("unaffected_forest_to_zabol_" + loc, main.world.key == "village" and not p.dead
		and not main.switching and main.hud.fade.modulate.a <= 0.0001
		and Game.state["map"] == "village", [main.world.key, main.hud.fade.modulate.a])

func _stick(dir: Vector2, down: bool) -> void:
	var pad: Control = main.hud.pad
	var origin := Vector2(pad.size.x * (0.78 if Game.settings.get("left_hand", false) else 0.22), pad.size.y * 0.57)
	var pos := pad.get_global_transform_with_canvas() * origin
	var shifted := pad.get_global_transform_with_canvas() * (origin + dir * 65.0)
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.position = pos if down else shifted
	touch.pressed = down
	get_viewport().push_input(touch, true)
	if down:
		var drag := InputEventScreenDrag.new()
		drag.index = 4
		drag.position = shifted
		drag.relative = shifted - pos
		get_viewport().push_input(drag, true)

func _tap(button: Button) -> void:
	var canvas_point := button.get_global_transform_with_canvas() * (button.size / 2.0)
	var pos := get_tree().root.get_final_transform() * canvas_point
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 3
		e.position = pos
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
