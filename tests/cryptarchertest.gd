extends "res://tests/blocktest.gd"
## Exercise a real crypt archer, the warning and arrow physics, and player movement.

const ARCHER_FEET := Vector2(512, 494)
const PLAYER_FEET := Vector2(652, 494)
const ARROW_SOURCE := "archer:arrow"
const MOVE_ACTION := "move_down"

var player: Node
var effects: Node
var authored_archers := 0

func _setup_archer(map := "dungeon", feet := PLAYER_FEET, replace_at := Vector2.INF) -> Node:
	main.goto_map(map, feet)
	effects = main.world.bossfx
	authored_archers = 0
	var archer: Node = null
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world and foe.type == "archer" and replace_at == Vector2.INF:
			archer = foe
			authored_archers += 1
		else:
			foe.remove_from_group("enemies")
			foe.queue_free()
	if archer == null:
		var foe_feet := ARCHER_FEET if replace_at == Vector2.INF else replace_at
		archer = main.world.spawn_enemy("archer", foe_feet)
	archer.spd = 0.0
	archer.shoot_t = 0.0
	player.joy = Vector2.ZERO
	player.invuln = 0.0
	player.dodge_iframes = 0.0
	player.clear_statuses()
	Game.hp = Game.max_hp()
	await frames(3)
	return archer

func _warning(archer: Node) -> Dictionary:
	var warning = archer.get("_arrow_warning")
	return warning if warning is Dictionary else {}

func _wait_for_arrow() -> Dictionary:
	for tick in 60:
		for shot in effects.shots:
			if shot.get("src") == ARROW_SOURCE:
				return shot
		await frames(1)
	return {}

func _fires_one_arrow_at_its_mark(archer: Node, warning: Dictionary, arrow: Dictionary) -> bool:
	if warning.is_empty() or arrow.is_empty() or not arrow.has("end"):
		return false
	var axis: Vector2 = warning["b"] - warning["pos"]
	var travelled: Vector2 = arrow["pos"] - warning["pos"]
	return effects.shots.size() == 1 and not effects.tele.has(warning) and _warning(archer).is_empty() \
		and (arrow["end"] as Vector2).is_equal_approx(warning["b"]) \
		and is_equal_approx(travelled.cross(axis.normalized()), 0.0) \
		and (arrow["v"] as Vector2).normalized().is_equal_approx(axis.normalized())

func _walk_beyond_mark() -> void:
	var archer := await _setup_archer()
	check("archer_is_placed_in_the_crypt_approach", authored_archers == 1 and archer.home.is_equal_approx(ARCHER_FEET),
		{"archers": authored_archers, "feet": archer.home})
	var warning := _warning(archer)
	var hp := Game.hp
	var archer_marks: Array = effects.tele.filter(func(mark): return mark.get("en") == archer)
	var origin: Vector2 = warning.get("pos", Vector2.INF)
	check("archer_displays_one_lane_before_releasing", archer_marks.size() == 1 and effects.tele.has(warning)
		and warning.get("kind") == "lane" and effects.shots.is_empty()
		and origin.is_equal_approx(archer.center()),
		{"marks": archer_marks.size(), "origin": origin, "archer_center": archer.center()})
	var original_end: Vector2 = warning.get("b", Vector2.INF)
	var walked_from: Vector2 = player.global_position
	Input.action_press(MOVE_ACTION)
	await frames(26)
	Input.action_release(MOVE_ACTION)
	check("lane_keeps_its_heading_and_gives_time_to_walk_aside",
		effects.tele.has(warning) and warning.get("b") == original_end and not effects.in_lane(warning)
		and player.global_position.y > walked_from.y + 25.0 and Game.hp == hp and effects.shots.is_empty())
	var arrow := await _wait_for_arrow()
	check("one_arrow_travels_along_the_original_lane", _fires_one_arrow_at_its_mark(archer, warning, arrow))
	await frames(76)
	check("walking_aside_avoids_the_projectile", Game.hp == hp and not effects.dmg_by.has(ARROW_SOURCE)
		and effects.shots.is_empty())
	check("missed_arrow_ends_exactly_at_the_mark", not arrow.is_empty()
		and (arrow["pos"] as Vector2).is_equal_approx(original_end))

func _stay_inside_mark() -> void:
	var archer := await _setup_archer()
	var hp := Game.hp
	var arrow := await _wait_for_arrow()
	check("release_does_not_apply_instant_damage", not arrow.is_empty() and Game.hp == hp)
	await frames(50)
	var expected_damage := Game.incoming(float(arrow.get("dmg", 0.0)), "dungeon")
	check("remaining_in_the_lane_takes_one_arrow_hit", expected_damage > 0 and hp - Game.hp == expected_damage
		and effects.dmg_by.get(ARROW_SOURCE) == expected_damage and effects.shots.is_empty(),
		{"expected": expected_damage, "taken": hp - Game.hp})
	var after_hit := Game.hp
	player.invuln = 0.0
	await frames(28)
	check("reload_does_not_create_an_extra_arrow", effects.shots.is_empty() and _warning(archer).is_empty()
		and Game.hp == after_hit)

func _test_cover() -> void:
	# The horizontal dungeon wall is already between these two positions.
	var archer := await _setup_archer("dungeon", Vector2(680, 325), Vector2(680, 460))
	var hp := Game.hp
	await frames(58)
	check("solid_cover_prevents_an_initial_windup", _warning(archer).is_empty() and effects.counts["tele"] == 0
		and effects.shots.is_empty() and Game.hp == hp)

	archer = await _setup_archer()
	hp = Game.hp
	var arrow := await _wait_for_arrow()
	var cover := Rect2(590, 445, 4, 70)
	main.world._wall(cover)
	await frames(36)
	var stopped_at: Vector2 = arrow.get("pos", Vector2.INF)
	check("cover_added_in_flight_stops_the_arrow_before_the_hero", not arrow.is_empty()
		and stopped_at.x <= cover.end.x + 6.0 and effects.shots.is_empty() and Game.hp == hp
		and not effects.dmg_by.has(ARROW_SOURCE), stopped_at)

func _test_interruptions() -> void:
	for interruption in ["hit", "freeze", "stun", "death", "effects_clear"]:
		var archer := await _setup_archer()
		var warning := _warning(archer)
		var hp := Game.hp
		await frames(26)
		match interruption:
			"hit":
				archer.hurt(1.0, false, Vector2.ZERO)
			"freeze", "stun":
				archer.apply_status(interruption, 1.0)
			"death":
				archer.hurt(archer.hp + 10.0, false, Vector2.ZERO)
			"effects_clear":
				effects.clear()
		await frames(27)
		check("interruption_clears_the_pending_arrow_" + interruption,
			not warning.is_empty() and not effects.tele.has(warning) and effects.shots.is_empty()
			and (not is_instance_valid(archer) or _warning(archer).is_empty()) and Game.hp == hp)

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	player = await hero("warrior", 4)
	Game.set_q(1, "active")
	Game.set_quest_step("q1", "crypt_inscription")
	await _walk_beyond_mark()
	await _stay_inside_mark()
	await _test_cover()
	await _test_interruptions()

	var archer := await _setup_archer("dungeon", ARCHER_FEET)
	archer.shoot_t = 8.0
	var hp := Game.hp
	await frames(40)
	check("overlapping_the_archer_does_not_deal_contact_damage", archer.hit_rect().intersects(player.body_rect())
		and Game.hp == hp)

	archer = await _setup_archer("trial", PLAYER_FEET, ARCHER_FEET)
	await frames(55)
	check("archer_outside_the_crypt_keeps_its_old_behavior", _warning(archer).is_empty()
		and effects.tele.is_empty() and effects.shots.is_empty())

	print("CRYPT_ARCHER_TEST_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
