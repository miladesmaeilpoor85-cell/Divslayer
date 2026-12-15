extends "res://tests/bosstest.gd"
## Follow the quest arrow from the real east Sanctum exit to Akvan's engagement;
## pause outside his radius to make premature movement and attacks observable.
## By default isolate navigation from regular enemies; VALE_OPEN=1 keeps them.
const Compass = preload("res://scripts/fx/compass.gd")

func run(m: Node) -> void:
	main = m
	seed(31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("VALE_LOCALE") if OS.get_environment("VALE_LOCALE") != "" else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("music", false)
	Game.set_setting("sound", false)
	Game.state["level"] = 12
	Game.state["weapon"] = 4
	Game.state["armor"] = 2
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true}
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	main.start_world()
	await frames(9)
	main.goto_map("sanctum", Vector2(1020, 520))
	await frames(36)
	var p: Node = main.player
	p.joy = Vector2.RIGHT
	for i in 200:
		if main.switching or main.world.key != "sanctum":
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(40)
	check("native_east_link", main.world.key == "frostvale", [main.world.key, p.global_position])
	if main.world.key != "frostvale":
		get_tree().quit(1)
		return
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "glaciertitan":
				b = en
			elif OS.get_environment("VALE_OPEN") != "1":
				en.queue_free()
	await frames(40)
	if not is_instance_valid(b):
		get_tree().quit(1)
		return
	if OS.get_environment("VALE_STATIONARY") == "1":
		await check_still_bank(p)
		get_tree().quit(0 if fails.is_empty() else 1)
		return
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var target := Game.compass_point("frostvale")
	var authored: Vector2 = Game.Ch2.target()["pos"]
	check("map_target_still_marks_akvans_spawn", target.get("pos") == authored and target.get("kind") == "boss")
	var alternative := {"pos": Vector2(296, 862), "kind": "npc"}
	var returning := {"pos": Vector2(10, 540), "kind": "exit", "to": "sanctum"}
	check("hom_and_the_west_exit_keep_their_normal_bearings",
		Compass.guidance_position("frostvale", p.global_position, alternative) == alternative["pos"]
		and Compass.guidance_position("frostvale", p.global_position, returning) == returning["pos"])
	var waiting_position: Vector2 = authored
	var maximum_drift := 0.0
	var provoked := false
	var early_hit := false
	var early_cue := false
	var waited := false
	var waiting_frames := 0
	var ice := 0
	var visible_detour_frames := 0
	var last: Vector2 = p.global_position
	for i in 800:
		if b.engaged or p.dead:
			break
		last = p.global_position
		maximum_drift = maxf(maximum_drift, b.global_position.distance_to(waiting_position))
		early_cue = early_cue or bfx_has_akvan_warning(b)
		if p.global_position.x >= 715.0 and not waited and OS.get_environment("VALE_OPEN") != "1":
			p.joy = Vector2.ZERO
			for tick in 230:
				if b.engaged or p.dead:
					break
				maximum_drift = maxf(maximum_drift, b.global_position.distance_to(waiting_position))
				if bfx_has_akvan_warning(b):
					early_cue = true
				await frames(1)
				waiting_frames += 1
			early_hit = float(main.world.bossfx.dmg_by.get("icicles", 0.0)) > 0.0 or float(main.world.bossfx.dmg_by.get("wave", 0.0)) > 0.0
			waited = true
			if OS.get_environment("VALE_PROVOKE") == "1" and not b.engaged:
				b.hurt(1.0, false, Vector2.ZERO)
				await frames(2)
				provoked = b.engaged and b.hp < b.max_hp
				break
		p.joy = Vector2.from_angle(arrow.rotation)
		if main.world.on_ice(p.body_rect()):
			ice += 1
		if arrow.visible and Compass.guidance_position("frostvale", last, target) != authored:
			visible_detour_frames += 1
		await frames(1)
	p.joy = Vector2.ZERO
	if OS.get_environment("VALE_OPEN") != "1":
		check("akvan_does_not_attack_or_damage_before_engagement", waited and waiting_frames == 230 and not early_cue and not early_hit,
			[waiting_frames, early_cue, early_hit, main.world.bossfx.dmg_by, b.moves])
		check("akvan_keeps_his_arena_position_until_engagement", maximum_drift < 1.0,
			[waiting_position, maximum_drift])
	if OS.get_environment("VALE_PROVOKE") == "1":
		check("deliberate_hit_from_outside_still_engages_akvan", provoked)
	check("following_compass_reaches_akvan", b.engaged and not p.dead, [last, b.global_position, "ice frames", ice, "hp", Game.hp, "moves", b.moves])
	check("the_north_bank_guidance_is_visible_before_engagement", visible_detour_frames > 0, visible_detour_frames)
	check("following_the_bank_does_not_cross_ice", ice == 0, ice)
	if b.engaged and not p.dead:
		var action := false
		for i in 200:
			if bfx_has_akvan_warning(b):
				action = true
				break
			if p.dead:
				break
			await frames(1)
		check("engaged_akvan_still_warns_of_attacks", action, b.moves)
	get_tree().quit(0 if fails.is_empty() else 1)

func bfx_has_akvan_warning(b: Node) -> bool:
	for cue in main.world.bossfx.tele:
		if cue.get("en") == b and not cue.get("done", false):
			return true
	return false


func check_still_bank(p: Node) -> void:
	# Positive control for the old falling-ice hit, on snow outside the arena.
	main.goto_map("frostvale", Vector2(675, 492))
	await frames(2)
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "glaciertitan":
				b = en
			else:
				en.queue_free()
	check("bank_probe_has_akvan_and_no_map_ice", is_instance_valid(b) and not main.world.on_ice(p.body_rect()))
	if not is_instance_valid(b):
		return
	var hp0: float = Game.hp
	var peak := 0
	var damaged_before_engage := 0.0
	for i in 200:
		if b.engaged:
			break
		peak = maxi(peak, main.world.bossfx.tele.size())
		damaged_before_engage = maxf(damaged_before_engage, hp0 - Game.hp)
		await frames(1)
	check("waiting_on_the_bank_does_not_start_the_battle", not b.engaged and b.moves.is_empty(), b.moves)
	check("waiting_on_the_bank_has_no_falling_ice_or_damage", peak == 0 and damaged_before_engage == 0.0,
		[peak, damaged_before_engage, main.world.bossfx.dmg_by])
