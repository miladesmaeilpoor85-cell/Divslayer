extends "res://tests/bosstest.gd"
## Real Emberwall casts from a seeded Chapter II checkpoint. Remove unrelated
## roamers so auto-targeting cannot redirect the spell away from the test wall.

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("mage")
	Game.set_lang("en" if Game.has_arg("--en") else "fa")
	Game.set_setting("left_hand", Game.lang == "en")
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.state["level"] = 14
	Game.state["gift_firewall"] = true
	Game.state["slots"] = ["bolt", "firewall"]
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true}
	Game.state["map"] = "sanctum"
	Game.state["x"] = 1140.0
	Game.state["y"] = 200.0
	Game.Ch2.set_step("keeper")
	main.start_world()
	await setup_approach(Vector2(1140, 200))
	await cast_touch("skill2")
	check("locked_cell_resists_real_emberwall", not broken())
	check("sealed_vault_remains_unopened", not main.world.vault.is_open() and Game.Ch2.shards_have() == 0)
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	Game.Ch2.take_shard("frost")
	await setup_approach(Vector2(105, 235))
	await check_normal_wall()
	await setup_approach(Vector2(1140, 200))
	await cast_touch("skill1")
	check("ordinary_arcane_bolt_cannot_melt_rimeglass", not broken())
	for y in range(198, 206):
		Game.Ch2.st()["vault"] = []
		await setup_approach(Vector2(1140, float(y)))
		await cast_touch("skill2")
		check("emberwall_melts_south_cell_at_" + str(y), broken(), [main.player.global_position, Game.Ch2.st()["vault"]])
	var gold_before := int(Game.state["gold"])
	var greater_before := int(Game.state.get("greater", 0))
	var pad_size: Vector2 = main.hud.pad.size
	var stick := Vector2(pad_size.x * (0.8 if Game.lang == "en" else 0.2), pad_size.y * 0.62)
	touch(1, stick, true)
	drag(1, stick + Vector2.UP * 65.0)
	check("real_touch_stick_owned_for_approach", main.hud.pad.joy_id == 1 and main.player.joy.y < -0.8)
	for i in 200:
		if main.world.vault.is_open():
			break
		await frames(1)
	touch(1, stick, false)
	check("walk_through_melted_gap_gets_memory_and_advances_quest", main.world.vault.is_open() and Game.Ch2.shards_have() == 3 and Game.Ch2.step() == "forge", main.player.global_position)
	var reward := int(round(150.0 * Game.gold_mul()))
	check("treasure_unchanged", int(Game.state["gold"]) == gold_before + reward and int(Game.state.get("greater", 0)) == greater_before + 1)
	var spot: Vector2 = main.player.global_position
	var loaded := Game.load_game()
	await setup_approach(spot)
	check("reloaded_vault_does_not_repeat_reward", loaded and main.world.vault.is_open() and broken() and int(Game.state["gold"]) == gold_before + reward and int(Game.state.get("greater", 0)) == greater_before + 1)
	get_tree().quit(0 if fails.is_empty() else 1)

func setup_approach(at: Vector2) -> void:
	main.goto_map("sanctum", at)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await frames(12)
	main.player.facing = "up"
	main.player.caster.cds.clear()
	Game.mp = Game.max_mp()

func broken() -> bool:
	return Game.Ch2.st()["vault"].has("vault3") and float(main.world.vault.cells[3]["hp"]) <= 0.0 and main.world.vault.cells[3]["body"] == null

func cast_touch(key: String) -> void:
	var cast0: int = main.player.caster.casts
	var pads: Dictionary = main.hud.pad.buttons()
	var button: Vector2 = pads[key]["pos"]
	touch(4, button, true)
	await frames(2)
	touch(4, button, false)
	await frames(55)
	check("actual_touch_cast_" + key, main.player.caster.casts == cast0 + 1)

func check_normal_wall() -> void:
	# The authored stone pillar (80..130 × 80..150) stands in the center
	# projectile's path. The rest of the fan may pass beside the pillar.
	var button: Vector2 = main.hud.pad.buttons()["skill2"]["pos"]
	touch(4, button, true)
	var seen := false
	var crossed := false
	var surviving := false
	for i in 35:
		await frames(1)
		if i == 1:
			touch(4, button, false)
		surviving = false
		for shot in main.world.spells.shots:
			var v: Vector2 = shot["v"]
			var p: Vector2 = shot["p"]
			if absf(v.x) < 0.1 and v.y < 0.0:
				seen = true
				crossed = crossed or p.y < 150.0
				surviving = true
	check("normal_stone_wall_still_stops_real_emberwall_center", seen and not crossed and not surviving and not broken())
