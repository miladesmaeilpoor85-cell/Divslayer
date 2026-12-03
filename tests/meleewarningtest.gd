extends "res://tests/blocktest.gd"
## Run the common enemies, hero, and world telegraphs on their real physics ticks.

const ENEMY_FEET := Vector2(440, 520)
const PLAYER_FEET := ENEMY_FEET + Vector2(19, 0)

func _windup(kind := "skeleton") -> Node:
	clear_foes()
	await frames(2)
	var player: CharacterBody2D = main.player
	player.global_position = PLAYER_FEET
	player.joy = Vector2.ZERO
	player.invuln = 0.0
	player.dodge_iframes = 0.0
	player.dodge_cd = 0.0
	player.dash_t = 0.0
	Game.hp = Game.max_hp()
	var foe: Node = main.world.spawn_enemy(kind, ENEMY_FEET)
	foe.spd = 0.0
	await frames(2)
	return foe

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	var player := await hero("warrior")
	var effects: Node = main.world.bossfx
	var foe := await _windup()
	var hp := Game.hp
	var warning: Dictionary = foe._melee_warning
	check("overlapping_skeleton_warns_before_damage", not warning.is_empty() and Game.hp == hp)
	check("warning_marks_the_current_direction", effects.tele.has(warning)
		and warning.get("kind") == "cone" and is_zero_approx(float(warning.get("a", 9.0))))
	await frames(10)
	check("windup_leaves_time_to_react", Game.hp == hp and effects.tele.has(warning))
	await frames(15)
	check("staying_in_warning_takes_one_hit", Game.hp < hp and foe._melee_recovery > 0.0
		and not effects.tele.has(warning), [hp, Game.hp])
	hp = Game.hp
	player.invuln = 0.0
	await frames(10)
	check("hit_cannot_repeat_during_recovery", Game.hp == hp)

	foe = await _windup()
	warning = foe._melee_warning
	hp = Game.hp
	player.global_position = ENEMY_FEET - Vector2(19, 0)
	await frames(9)
	check("warning_does_not_turn_to_follow_hero", effects.tele.has(warning) and is_zero_approx(float(warning.get("a", 9.0))))
	await frames(16)
	check("behind_the_skeleton_avoids_the_swing", Game.hp == hp and foe._melee_recovery > 0.0)

	foe = await _windup()
	hp = Game.hp
	player.facing = "right"
	var rolls: int = player.rolls_n
	player.dodge()
	await frames(25)
	check("rolling_out_of_the_warning_avoids_the_swing", player.rolls_n == rolls + 1 and Game.hp == hp
		and player.global_position.distance_to(ENEMY_FEET) > foe.MELEE_REACH)

	foe = await _windup()
	warning = foe._melee_warning
	hp = Game.hp
	foe.hurt(1.0, false, Vector2.ZERO)
	check("hitting_skeleton_clears_the_warning", not warning.is_empty() and not effects.tele.has(warning)
		and foe._melee_warning.is_empty())
	await frames(25)
	check("interrupted_swing_cannot_land_later", Game.hp == hp)

	foe = await _windup()
	warning = foe._melee_warning
	hp = Game.hp
	foe.apply_status("freeze", 0.65)
	await frames(25)
	check("freezing_skeleton_clears_the_warning", not warning.is_empty() and not effects.tele.has(warning)
		and foe._melee_warning.is_empty() and Game.hp == hp)

	foe = await _windup("bandit")
	warning = foe._melee_warning
	hp = Game.hp
	check("bandit_also_warns_before_damage", not warning.is_empty() and effects.tele.has(warning))
	foe.parley = true
	await frames(25)
	check("parley_cancels_the_bandits_swing", not effects.tele.has(warning) and foe._melee_warning.is_empty()
		and Game.hp == hp)

	foe = await _windup()
	hp = Game.hp
	effects.clear()
	player.global_position = ENEMY_FEET + Vector2(100, 0)
	foe.spd = 90.0
	await frames(24)
	check("clearing_world_effects_releases_the_attacker", foe._melee_warning.is_empty()
		and foe.global_position.x > ENEMY_FEET.x and Game.hp == hp)

	foe = await _windup()
	warning = foe._melee_warning
	hp = Game.hp
	player.global_position = ENEMY_FEET + Vector2(52, 0)
	main.world._wall(Rect2(ENEMY_FEET + Vector2(31, -42), Vector2(4, 84)))
	check("test_hero_is_still_in_the_marked_sector", not warning.is_empty()
		and effects.cone_contains(warning, player.global_position))
	await frames(25)
	check("wall_blocks_a_swing_inside_the_marked_sector", Game.hp == hp and foe._melee_recovery > 0.0)

	print("MELEE_WARNING_TEST_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
