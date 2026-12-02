extends Node
## Regression coverage for fair, telegraphed ordinary-enemy contact attacks.

const EnemyCombat = preload("res://scripts/enemy.gd")

var results := {}
var fails: Array = []

func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func run(_main: Node) -> void:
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

	if fails.is_empty():
		print("CONTACT_WINDUP_TESTS_PASSED count=%d" % results.size())
	else:
		printerr("CONTACT_WINDUP_TESTS_FAILED count=%d failures=%s" % [fails.size(), str(fails)])
	get_tree().quit(1 if not fails.is_empty() else 0)
