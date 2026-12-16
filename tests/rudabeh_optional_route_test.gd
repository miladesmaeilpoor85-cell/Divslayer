extends Node
## Compare the direct route and a real Rudabeh potion before the same hunt.
## The common checkpoint is after the King falls, before Zal's reward.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func gold() -> int:
	return int(Game.state.get("gold", 0))

func open_npc(id: String) -> bool:
	var npc: Node2D
	for node in get_tree().get_nodes_in_group("npcs"):
		if node.get_meta("id", "") == id and main.world.is_ancestor_of(node):
			npc = node
	if not is_instance_valid(npc):
		print("NPC missing ", id, " ", main.world.key, " paused ", get_tree().paused)
		return false
	main.player.global_position = npc.global_position + Vector2(0, 24)
	await frames(7)
	var pad: Control = main.hud.pad
	if main.player.near_npc != npc:
		print("NPC not near ", id, " ", main.world.key, " paused ", get_tree().paused, " pos ", main.player.global_position, " wanted ", npc.global_position, " actual ", main.player.near_npc)
		return false
	var button: Dictionary = pad.buttons().get("talk", {})
	if button.is_empty():
		print("NO TALK BUTTON ", id, " paused ", get_tree().paused)
		return false
	var touch: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = touch
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	if not main.hud.dialogue.visible:
		print("TOUCH DID NOT OPEN ", id, " paused ", get_tree().paused, " active ", main.hud.pad.visible, " touch ", touch)
	return main.hud.dialogue.visible

func close_dialogue() -> void:
	var dlg: Control = main.hud.dialogue
	for i in 12:
		if not dlg.visible:
			break
		dlg.skip_typing()
		dlg._block_until = 0
		dlg.advance()
		await get_tree().process_frame
	await frames(2)

func walk_route() -> bool:
	# Use the actual linked Forest and Peaks doors, staging in the forest's
	# east approach so unrelated wilderness encounters do not vary the comparison.
	main.goto_map("forest", Vector2(1028, 448))
	await frames(45)
	main.player.joy = Vector2.RIGHT
	for i in 85:
		if main.switching or main.world.key != "forest":
			break
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(45)
	if main.world.key != "peaks":
		return false
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			en.queue_free()
	await frames(3)
	var compass: Node2D = main.world.fx.overlay.get_node("Compass")
	for i in 350:
		if main.switching or main.world.key != "peaks":
			break
		main.player.joy = Vector2.from_angle(compass.rotation)
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(45)
	return main.world.key == "shadowfen"

func exercise(prepare: bool) -> void:
	var label := "with_potion" if prepare else "direct"
	if prepare:
		# Start a distinct session; the prior arrival may have paused at the
		# live boss introduction, which must not be inherited by this fixture.
		main._quit_to_title()
		await get_tree().process_frame
		main._on_start("warrior", false)
		await frames(9)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_q(1, "done")
	Game.set_q(2, "complete")
	Game.set_q(3, "not_started")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true}
	Game.state["miri_met"] = false
	Game.state["herbs"] = 2
	main.goto_map("village", Vector2(430, 365))
	main.player.revive()
	await frames(10)
	var before := gold()
	var potions := int(Game.state["potions"])
	check("zal_turn_in_opens_" + label, await open_npc("elder"))
	await close_dialogue()
	check("king_reward_is_exactly_300_once_" + label, Game.q(2) == "done" and gold() == before + 300)
	check("zal_offers_the_sorceress_hunt_" + label, await open_npc("elder"))
	await close_dialogue()
	check("taking_hunt_does_not_repeat_reward_" + label, Game.q(3) == "active" and gold() == before + 300)
	var gold_after_prepare := before + 300
	if prepare:
		check("rudabeh_opens_intro_" + label, await open_npc("alchemist"))
		await close_dialogue()
		var craft: Control = main.hud.craft
		var options := craft.find_children("Brew_hp_potion", "Button", true, false)
		var button: Button = options[0] if options.size() == 1 else null
		check("rudabeh_opens_enabled_potion_recipe_" + label, get_tree().paused and craft.visible
			and is_instance_valid(button) and not button.disabled)
		if is_instance_valid(button) and not button.disabled:
			# Drive the actual Brew button signal; the NPC itself used viewport touch.
			button.pressed.emit()
			gold_after_prepare -= 3
		await frames(2)
		check("preparation_adds_one_potion_for_one_herb_and_three_gold",
			int(Game.state["potions"]) == potions + 1 and Game.herbs() == 1 and gold() == gold_after_prepare)
		if craft.visible:
			craft.close()
		await frames(2)
	check("both_choices_preserve_hunt_and_compass_" + label,
		not get_tree().paused and Game.q(3) == "active" and Game.quest_target().get("map") == "shadowfen"
		and bool(Game.state["miri_met"]) == prepare)
	check("native_peaks_exit_reaches_shadowfen_" + label, await walk_route(), main.world.key)
	var boss_present := false
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world and en.type == "matriarch" and not en.dead:
			boss_present = true
	check("both_choices_spawn_the_story_sorceress_" + label, main.world.key == "shadowfen" and boss_present)
	Game.save_game()
	check("reload_preserves_route_and_reward_without_duplicate_" + label, Game.load_game()
		and Game.q(2) == "done" and Game.q(3) == "active" and gold() == gold_after_prepare
		and int(Game.state["potions"]) == potions + (1 if prepare else 0)
		and bool(Game.state["miri_met"]) == prepare)

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	main.start_world()
	await frames(7)
	await exercise(false)
	await exercise(true)
	get_tree().quit(1 if failures else 0)
