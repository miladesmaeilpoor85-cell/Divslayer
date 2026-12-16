extends "res://tests/bosstest.gd"
## Follow the post-Akvan route from a story checkpoint, then open the vault with
## native combat and movement. Roamers are removed to isolate wayfinding.

const WITNESS := "user://memory-vault-witness.json"
const PRIOR := "user://memory-vault-before-open.json"
const LEGACY := "user://memory-vault-intermediate.json"

func snapshot(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func store_text(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func write_fixture(path: String, data: Dictionary) -> void:
	store_text(path, JSON.stringify(data))

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	if Game.has_arg("--vault-resume"):
		await resume_vault()
		return
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("MEMORY_LOCALE") if OS.has_environment("MEMORY_LOCALE") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("left_hand", Game.lang == "en")
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true}
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	Game.Ch2.take_shard("frost")
	Game.Ch2.st()["heart"] = "have"
	main.start_world()
	await frames(9)
	main.goto_map("frostvale", Vector2(990, 507) if OS.get_environment("MEMORY_WEST") == "1" else Vector2(1155, 550))
	var p: Node = main.player
	await clear_roamers()
	var from := await follow("frostvale", 820)
	await frames(55)
	check("real_west_exit_returns_to_sanctum", main.world.key == "sanctum", from)
	check("westward_route_keeps_off_frozen_lake", int(from[1]) == 0, from)
	if main.world.key != "sanctum":
		done()
		return
	await clear_roamers()
	var v: Node = main.world.vault
	var gold0 := int(Game.state["gold"])
	var greater0 := int(Game.state.get("greater", 0))
	var next = await follow("sanctum", 400, 160.0)
	check("native_compass_reaches_the_vault_approach", p.global_position.y <= 160.0 and absf(p.global_position.x - 1143.0) < 70.0, next)
	check("ice_and_chest_are_still_intact_on_arrival", not v.is_open() and v.intact().size() == 5)
	var gate: Dictionary = v.cells[3]
	var pad: Control = main.hud.pad
	var attack_button: Dictionary = pad.buttons().get("attack", {})
	var charged := 0
	if not attack_button.is_empty():
		for i in 2:
			p.facing = "up"
			touch(4, attack_button["pos"], true)
			await frames(32)
			if p.hold_attack and p.charge >= p.HEAVY_AT:
				charged += 1
			touch(4, attack_button["pos"], false)
			await frames(36)
	check("two_real_touch_holds_charge_the_weapon", charged == 2, charged)
	check("two_touch_holds_open_southern_cell", gate["hp"] <= 0.0 and Game.Ch2.st()["vault"].has("vault3"), [gate["hp"], p.global_position])
	var prior_bytes := FileAccess.get_file_as_string(Game.SAVE_PATH)
	store_text(PRIOR, prior_bytes)
	var during: Array[String] = []
	Game.stats_changed.connect(func():
		if during.is_empty() and bool(Game.Ch2.st()["vault_open"]) and bool(Game.Ch2.st()["shards"]["memory"]):
			during.append(FileAccess.get_file_as_string(Game.SAVE_PATH + ".bak")))
	p.joy = Vector2.UP
	for i in 150:
		if v.is_open():
			break
		await frames(1)
	p.joy = Vector2.ZERO
	check("walking_through_cell_collects_third_shard", v.is_open() and Game.Ch2.shards_have() == 3 and Game.Ch2.step() == "forge", [v.is_open(), p.global_position, Game.Ch2.step()])
	var expected_gold := int(round(150.0 * Game.gold_mul()))
	check("chest_pays_gold_and_greater_potion_once", int(Game.state["gold"]) == gold0 + expected_gold and int(Game.state["greater"]) == greater0 + 1)
	var primary := snapshot(Game.SAVE_PATH)
	var intermediate: Variant = JSON.parse_string(during[0]) if not during.is_empty() else null
	var partial: bool = Game._is_usable_hero_save(intermediate) and bool(intermediate.state.c2.vault_open) and not bool(intermediate.state.c2.shards.memory)
	if partial:
		var old := FileAccess.open(LEGACY, FileAccess.WRITE)
		old.store_string(during[0])
		old.close()
	check("no_intermediate_open_chest_without_memory", not partial)
	check("single_vault_checkpoint_rotates_the_exact_pre_open_save",
		FileAccess.get_file_as_string(Game.SAVE_PATH + ".bak") == prior_bytes)
	check("primary_contains_whole_vault_settlement",
		Game._is_usable_hero_save(primary) and bool(primary.state.c2.vault_open) and bool(primary.state.c2.shards.memory)
		and str(primary.state.c2.step) == "forge" and int(primary.state.gold) == gold0 + expected_gold
		and int(primary.state.greater) == greater0 + 1
		and primary.state.gear.eq.size() + primary.state.gear.bag.size() == 1)
	write_fixture(WITNESS, primary)
	var loaded := Game.load_game()
	var spot: Vector2 = p.global_position
	main.goto_map("sanctum", spot)
	await clear_roamers()
	check("vault_cell_shard_and_open_chest_survive_reload", loaded and main.world.vault.is_open() and Game.Ch2.st()["vault"].has("vault3") and Game.Ch2.shards_have() == 3)
	check("reentry_does_not_repeat_chest_rewards", int(Game.state["gold"]) == gold0 + expected_gold and int(Game.state["greater"]) == greater0 + 1)
	check("next_story_target_is_sorush", Game.quest_target().get("map") == "sanctum" and Game.quest_target().get("kind") == "npc"
		and Game.quest_target().get("pos") == Vector2(613, 534))
	done()

func clear_roamers() -> void:
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			en.queue_free()
	await frames(48)

func follow(map_key: String, cap: int, stop_y := -1.0) -> Array:
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var p: Node = main.player
	var ice := 0
	var last: Vector2 = p.global_position
	for i in cap:
		if main.switching or main.world.key != map_key or p.dead or (stop_y >= 0.0 and p.global_position.y <= stop_y):
			break
		last = p.global_position
		p.joy = Vector2.from_angle(arrow.rotation)
		if main.world.on_ice(p.body_rect()):
			ice += 1
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(4)
	return [last, ice]

func done() -> void:
	get_tree().quit(0 if fails.is_empty() else 1)


func resume_vault() -> void:
	var fixture := snapshot(WITNESS)
	if not Game._is_usable_hero_save(fixture):
		check("memory_fixture_available", false)
		done()
		return
	var do_replay: bool = Game.has_arg("--rollback")
	var use_unopened: bool = do_replay or Game.has_arg("--unopened")
	var source := OS.get_environment("MEMORY_NATURAL_LEGACY")
	var old: Dictionary = snapshot(source) if not source.is_empty() else snapshot(LEGACY)
	if do_replay:
		fixture = snapshot(PRIOR)
	elif not use_unopened and not old.is_empty():
		fixture = old
	else:
		fixture.state.c2.step = "shards"
		fixture.state.c2.shards.memory = false
		fixture.state.c2.vault_open = not use_unopened
		if use_unopened:
			# Keep this negative control away from the real proximity trigger.
			fixture.state.x = 1141.0
			fixture.state.y = 165.0
	check("older_fixture_has_no_memory", fixture.state.c2.step == "shards" and not fixture.state.c2.shards.memory)
	var prior_state: Dictionary = fixture.state.duplicate(true)
	var prior_gear := JSON.stringify(prior_state.gear)
	if do_replay:
		store_text(Game.SAVE_PATH + ".bak", FileAccess.get_file_as_string(PRIOR))
	elif not use_unopened and not old.is_empty():
		store_text(Game.SAVE_PATH + ".bak", FileAccess.get_file_as_string(LEGACY if source.is_empty() else source))
	else:
		write_fixture(Game.SAVE_PATH + ".bak", fixture)
	var fault := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	fault.store_string("{\"v\":2,")
	fault.close()
	main.show_menu()
	await frames(9)
	var button := main.menu.find_child("Continue", true, false) as Button
	check("real_continue_button_available", is_instance_valid(button) and button.visible and not button.disabled)
	if not is_instance_valid(button) or button.disabled:
		done()
		return
	var point := get_tree().root.get_final_transform() * (button.get_global_transform_with_canvas() * (button.size * 0.5))
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 5
		event.position = point
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	await frames(4)
	check("real_title_continue_restores_sanctum", is_instance_valid(main.world) and main.world.key == "sanctum")
	if not is_instance_valid(main.world):
		done()
		return
	var adjusted := not use_unopened
	check("only_a_certified_open_chest_restores_the_missing_shard",
		bool(Game.Ch2.st().shards.memory) == adjusted and main.world.vault.is_open() == adjusted
		and Game.Ch2.step() == ("forge" if adjusted else "shards"))
	if adjusted:
		check("recovered_story_arrow_points_to_sorush", Game.quest_target().get("kind") == "npc"
			and Game.quest_target().get("pos") == Vector2(613, 534))
		main.world.vault.open_chest()
	check("continue_does_not_pay_gold_potion_or_accessory_again",
		int(Game.state.gold) == int(prior_state.gold) and int(Game.state.get("greater", 0)) == int(prior_state.get("greater", 0))
		and JSON.stringify(Game.state.gear) == prior_gear)
	var persisted := snapshot(Game.SAVE_PATH)
	check("continue_checkpoints_coherent_recovered_story", Game._is_usable_hero_save(persisted)
		and bool(persisted.state.c2.shards.memory) == adjusted
		and JSON.stringify(persisted.state.gear) == prior_gear)
	if do_replay:
		await clear_roamers()
		var p := main.player as Node2D
		await follow("sanctum", 400, 160.0)
		p.joy = Vector2.UP
		for i in 150:
			if main.world.vault.is_open():
				break
			await frames(1)
		p.joy = Vector2.ZERO
		check("replay_after_real_pre_open_checkpoint_pays_once",
			main.world.vault.is_open() and Game.Ch2.step() == "forge"
			and int(Game.state.gold) == int(prior_state.gold) + int(round(150.0 * Game.gold_mul()))
			and int(Game.state.get("greater", 0)) == int(prior_state.get("greater", 0)) + 1
			and Game.Gear.eq().size() + Game.Gear.bag().size() == 1)
	await frames(40)
	done()
