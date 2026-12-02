extends Node
## Regression coverage for fair, telegraphed ordinary-enemy contact attacks.

const EnemyCombat = preload("res://scripts/enemy.gd")

var results := {}
var fails: Array = []

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func clear_foes() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.remove_from_group("enemies")
			enemy.queue_free()


func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func run(main: Node) -> void:
	var enemy_bounds := Rect2(100.0, 100.0, 24.0, 24.0)
	var just_outside := Rect2(133.0, 100.0, 26.0, 34.0)
	var too_far := Rect2(136.0, 100.0, 26.0, 34.0)

	check("contact_reach_includes_small_pre_contact_margin",
		EnemyCombat.contact_attack_in_range(enemy_bounds, just_outside))
	check("contact_reach_rejects_target_outside_warning_range",
		not EnemyCombat.contact_attack_in_range(enemy_bounds, too_far))
	check("contact_reach_never_expands_for_negative_values",
		not EnemyCombat.contact_attack_in_range(enemy_bounds, just_outside, -8.0))
	check("contact_reach_still_hits_an_overlapping_target",
		EnemyCombat.contact_attack_in_range(enemy_bounds, Rect2(120.0, 108.0, 26.0, 34.0)))

	check("ordinary_enemy_can_begin_contact_windup",
		EnemyCombat.should_start_contact_attack(0.0, 0.0, false, true, true, true, false))
	check("contact_attack_waits_for_hit_cooldown",
		not EnemyCombat.should_start_contact_attack(0.01, 0.0, false, true, true, true, false))
	check("contact_attack_does_not_stack_windups",
		not EnemyCombat.should_start_contact_attack(0.0, 0.1, false, true, true, true, false))
	check("boss_contact_is_left_to_authored_boss_moves",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, true, true, true, true, false))
	check("miniboss_contact_is_left_to_authored_moves",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, true, true, true, true, false))
	check("captain_is_marked_as_authored_miniboss_in_boss_config",
		EnemyCombat.is_miniboss_type(Game.enemy_def("captain"), Game.boss_cfg("captain")))
	check("enemy_table_miniboss_flag_is_still_respected",
		EnemyCombat.is_miniboss_type(Game.enemy_def("anvilward"), Game.boss_cfg("anvilward")))
	check("anvil_warden_miniboss_uses_reworked_telegraphed_contact",
		bool(Game.boss_cfg("anvilward").get("rework", false)) and bool(Game.boss_cfg("anvilward").get("mini", false)))
	check("ordinary_skeleton_is_not_classified_as_miniboss",
		not EnemyCombat.is_miniboss_type(Game.enemy_def("skeleton"), Game.boss_cfg("skeleton")))
	var captain_is_miniboss := EnemyCombat.is_miniboss_type(Game.enemy_def("captain"), Game.boss_cfg("captain"))
	check("captain_uses_authored_miniboss_moves",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, captain_is_miniboss, true, true, true, false))
	check("invalid_target_cannot_start_contact_attack",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, false, false, false, true, false))
	check("dead_target_cannot_start_contact_attack",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, false, true, false, true, false))
	check("out_of_range_target_cannot_start_contact_attack",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, false, true, true, false, false))
	check("another_special_move_takes_priority",
		not EnemyCombat.should_start_contact_attack(0.0, 0.0, false, true, true, true, true))

	check("contact_attack_lands_after_warning_if_target_stays",
		EnemyCombat.should_resolve_contact_attack(0.0, true, true, true, true, false))
	check("contact_attack_cannot_land_before_warning_finishes",
		not EnemyCombat.should_resolve_contact_attack(0.01, true, true, true, true, false))
	check("contact_attack_misses_if_target_dodges_out",
		not EnemyCombat.should_resolve_contact_attack(0.0, true, true, false, true, false))
	check("contact_attack_cancels_if_target_is_invalid",
		not EnemyCombat.should_resolve_contact_attack(0.0, false, false, false, true, false))
	check("contact_attack_cancels_if_target_dies",
		not EnemyCombat.should_resolve_contact_attack(0.0, true, false, true, true, false))
	check("contact_attack_cancels_if_enemy_dies",
		not EnemyCombat.should_resolve_contact_attack(0.0, true, true, true, false, false))
	check("contact_attack_cancels_on_interrupt",
		not EnemyCombat.should_resolve_contact_attack(0.0, true, true, true, true, true))

	# Exercise the real Enemy + Player runtime in a clean Trial arena. The previous
	# checks cover pure decision gates; these checks prove the physics loop starts,
	# presents, cancels and resolves an ordinary enemy's actual contact strike.
	Game.testing = true
	Game.new_game("warrior")
	if main.player == null:
		main.start_world()
		await frames(5)
	main.goto_map("trial", Vector2(450.0, 520.0))
	await frames(5)
	clear_foes()
	await frames(1)

	var hero: Node = main.player
	hero.global_position = Vector2(450.0, 520.0)
	hero.dead = false
	hero.invuln = 0.0
	hero.dodge_iframes = 0.0
	hero.ward_t = 0.0
	hero.fire_t = 0.0
	hero.blocking = false
	hero.statuses.clear()
	Game.hp = Game.max_hp()

	var foe: Node = main.world.spawn_enemy("skeleton", Vector2(480.0, 520.0))
	foe.spd = 0.0
	foe.calm = 0.0
	foe.hit_cd = 0.0
	var rings_before: int = main.world.fx.rings.size()
	await frames(2)
	var warning_started: bool = foe.contact_windup > 0.20 and foe.contact_target == hero
	check("runtime_contact_attack_starts_real_warning", warning_started,
		{"windup": foe.contact_windup, "target_valid": foe.contact_target == hero})
	check("runtime_contact_attack_emits_warning_ring",
		main.world.fx.rings.size() > rings_before or (not main.world.fx.rings.is_empty() and
			main.world.fx.rings.back().get("pos", Vector2.INF).distance_to(foe.center()) < 0.1))
	var hp_before_warning: float = Game.hp
	await frames(5)
	check("runtime_contact_attack_does_not_damage_before_warning_expires",
		is_equal_approx(Game.hp, hp_before_warning), {"before": hp_before_warning, "after": Game.hp})

	# Use the actual player Dodge action to leave the warned reach before impact.
	hero.stamina = 100.0
	hero.dodge_cd = 0.0
	hero.facing = "left"
	var dodge_start: Vector2 = hero.global_position
	hero.dodge()
	await frames(24)
	var dodge_left_marked_reach := not EnemyCombat.contact_attack_in_range(foe.hit_rect(), hero.body_rect())
	check("runtime_contact_attack_uses_real_dodge_to_leave_warning_reach",
		hero.global_position.distance_to(dodge_start) > 20.0 and dodge_left_marked_reach,
		{"start": dodge_start, "end": hero.global_position, "outside_reach": dodge_left_marked_reach})
	check("runtime_contact_attack_misses_after_real_player_evade",
		is_equal_approx(Game.hp, hp_before_warning) and foe.contact_windup <= 0.0 and foe.contact_target == null,
		{"before": hp_before_warning, "after": Game.hp, "windup": foe.contact_windup})

	# A player hit during a second wind-up must cancel the pending contact strike.
	hero.global_position = Vector2(450.0, 520.0)
	foe.global_position = Vector2(480.0, 520.0)
	foe.hit_cd = 0.0
	foe.contact_windup = 0.0
	foe.contact_target = null
	foe.calm = 0.0
	foe.knock = Vector2.ZERO
	await frames(2)
	var interrupt_started: bool = foe.contact_windup > 0.20
	var hp_before_interrupt: float = Game.hp
	foe.hurt(1.0, false, Vector2.UP)
	foe.calm = 99.0
	await frames(24)
	check("runtime_contact_attack_cancels_when_enemy_is_hit",
		interrupt_started and foe.contact_windup <= 0.0 and foe.contact_target == null and
			is_equal_approx(Game.hp, hp_before_interrupt),
		{"started": interrupt_started, "hp_before": hp_before_interrupt, "hp_after": Game.hp})

	# Leave the hero inside the warned reach long enough for a real strike to land.
	hero.global_position = Vector2(450.0, 520.0)
	hero.invuln = 0.0
	hero.dodge_iframes = 0.0
	foe.global_position = Vector2(480.0, 520.0)
	foe.hit_cd = 0.0
	foe.contact_windup = 0.0
	foe.contact_target = null
	foe.calm = 0.0
	foe.knock = Vector2.ZERO
	await frames(2)
	var landing_started: bool = foe.contact_windup > 0.20
	var hp_before_landing: float = Game.hp
	await frames(24)
	check("runtime_contact_attack_hits_only_after_full_warning",
		landing_started and Game.hp < hp_before_landing,
		{"started": landing_started, "hp_before": hp_before_landing, "hp_after": Game.hp})

	clear_foes()
	await frames(1)
	Game.testing = false

	if fails.is_empty():
		print("CONTACT_WINDUP_TESTS_PASSED count=%d" % results.size())
	else:
		printerr("CONTACT_WINDUP_TESTS_FAILED count=%d failures=%s" % [fails.size(), str(fails)])
	get_tree().quit(1 if not fails.is_empty() else 0)
