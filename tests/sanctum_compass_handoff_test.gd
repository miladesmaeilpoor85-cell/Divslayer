extends Node
## Follow the post-Shadowfen handoff and native compass from the Forest to the Sanctum.
var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func approach_npc(id: String) -> bool:
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get_meta("id", "") == id and main.world.is_ancestor_of(n):
			main.player.global_position = n.global_position + Vector2(0, 24)
			await frames(9)
			return await tap_npc(id)
	return false

func gold() -> int:
	return int(Game.state.get("gold", 0))

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	var guard := 0
	while d.visible and guard < 20:
		d.skip_typing()
		d._block_until = 0
		d.advance()
		guard += 1
	await frames(2)

func tap_npc(expected_id: String) -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	var npc: Node = main.player.near_npc
	if button.is_empty() or not is_instance_valid(npc) or str(npc.get_meta("id", "")) != expected_id:
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	return main.hud.dialogue.visible

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	await check_handoff("fa")
	main._quit_to_title()
	await get_tree().process_frame
	main._on_start("warrior", false)
	await frames(7)
	await check_handoff("en")
	get_tree().quit(1 if failures else 0)

func check_handoff(locale: String) -> void:
	Game.new_game("warrior")
	Game.set_lang(locale)
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "complete")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true}
	if main.player == null:
		main.start_world()
	else:
		main.goto_map("village", Vector2(430, 365))
	await frames(10)
	check("after_matriarch_the_compass_routes_back_to_zal_" + locale, Game.quest_target().get("map") == "village"
		and Game.compass_point("shadowfen").get("to") == "peaks"
		and Game.compass_point("peaks").get("to") == "forest"
		and Game.compass_point("forest").get("to") == "village")
	var pot := gold()
	check("native_zal_turn_in_opens_" + locale, await approach_npc("elder"))
	await finish_dialogue()
	check("zal_pays_once_and_still_has_chapter_two_to_tell_" + locale, gold() == pot + 500 and Game.q(3) == "done"
		and Game.Ch2.step() == "" and Game.quest_target().get("map") == "village")
	check("native_zal_followup_opens_" + locale, await approach_npc("elder"))
	await finish_dialogue()
	check("zal_then_unlocks_the_sorush_objective_without_duplicate_reward_" + locale,
		gold() == pot + 500 and Game.Ch2.step() == "keeper" and Game.quest_target().get("map") == "sanctum")
	main.goto_map("forest", Vector2(1028, 448))
	await frames(45)
	main.player.joy = Vector2.RIGHT
	for i in 85:
		if main.switching or main.world.key != "forest":
			break
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(55)
	check("the_forest_door_enters_peaks_at_the_authored_south_approach_" + locale, main.world.key == "peaks", main.world.key)
	if main.world.key != "peaks":
		return
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			en.queue_free()
	await frames(130)
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	var damage_before: float = main.player.damage_taken
	var lava_frames := 0
	var last: Vector2 = main.player.global_position
	for i in 580:
		if main.switching or main.world.key != "peaks" or main.player.dead:
			break
		last = main.player.global_position
		main.player.joy = Vector2.from_angle(compass.rotation)
		for h in main.world.hazards:
			if h["type"] == "lava" and h["rect"].intersects(main.player.body_rect()):
				lava_frames += 1
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(55)
	check("following_the_native_north_compass_reaches_the_sanctum_" + locale, main.world.key == "sanctum",
		[main.world.key, last, lava_frames])
	check("the_compass_route_does_not_cross_lava_" + locale, lava_frames == 0 and main.player.damage_taken == damage_before,
		[lava_frames, main.player.damage_taken - damage_before])
	if main.world.key == "sanctum":
		check("native_sorush_dialog_opens_at_the_destination_" + locale, await approach_npc("keeper"))
		await finish_dialogue()
		check("sorush_unlocks_shards_and_east_route_" + locale, Game.Ch2.step() == "shards" and Game.Ch2.east_open())
