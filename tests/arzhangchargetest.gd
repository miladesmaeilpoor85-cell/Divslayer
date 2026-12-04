extends "res://tests/blocktest.gd"
## Compare the indicated area and the actual boss-body sweep on physics ticks.

const START_FEET := Vector2(390, 490)
const PLAYER_IN_PATH := Vector2(555, 478)
const PLAYER_CLEAR := Vector2(880, 650)
const CHARGE_SPEED := 475.0
const CHARGE_DURATION := 0.9
const WINDUP := 0.72
const POSITION_TOLERANCE := 0.12

var player: Node
var effects: Node

func _setup_charge(boss_feet := START_FEET, player_feet := PLAYER_CLEAR) -> Node:
	main.goto_map("dungeon", player_feet)
	clear_foes()
	await frames(2)
	var boss: Node = main.world.spawn_enemy("boss", boss_feet)
	boss.engaged = true
	boss.gcd = 9999.0
	boss.spd = 0.0
	boss.graze_cd = 9999.0
	effects = main.world.bossfx
	player.joy = Vector2.ZERO
	player.invuln = 0.0
	player.dodge_iframes = 0.0
	player.clear_statuses()
	Game.hp = Game.max_hp()
	return boss

func _warning(boss: Node) -> Dictionary:
	var mark = boss.get("_guardian_warning")
	return mark if mark is Dictionary else {}

func _mark(boss: Node, axis: Vector2) -> Dictionary:
	boss._use("charge", 3.6)
	boss.busy = WINDUP + 0.05
	boss.mark_guardian_charge(axis, CHARGE_DURATION, WINDUP, Color.RED)
	return _warning(boss)

func _observe_charge(boss: Node, origin: Vector2, axis: Vector2) -> Dictionary:
	var seen := false
	var endpoint := Vector2.INF
	var max_drift := 0.0
	for tick in 115:
		var current: Vector2 = boss.center()
		max_drift = maxf(max_drift, absf((current - origin).cross(axis)))
		if boss.motion.has("charge_end"):
			seen = true
			endpoint = boss.motion["charge_end"]
		elif seen:
			break
		await frames(1)
	return {"seen": seen, "motion_endpoint": endpoint, "center": boss.center(), "max_drift": max_drift}

func _play_open_charge() -> void:
	var boss := await _setup_charge(START_FEET, PLAYER_IN_PATH)
	var origin: Vector2 = boss.center()
	var half: Vector2 = boss.box * 0.5
	var expected_end := origin + Vector2.RIGHT * CHARGE_SPEED * CHARGE_DURATION
	boss.gcd = 0.0
	await frames(2)
	var mark := _warning(boss)
	var endpoint: Vector2 = mark.get("b", Vector2.INF)
	check("phase_one_ai_warns_over_the_full_open_runway", effects.tele.has(mark) and mark.get("kind") == "lane"
		and is_equal_approx(float(mark.get("total", 0.0)), WINDUP)
		and endpoint.distance_to(expected_end) < POSITION_TOLERANCE, endpoint)

	var area: PackedVector2Array = mark.get("footprint", PackedVector2Array())
	check("open_warning_covers_the_body_at_both_ends", area.size() >= 4
		and Geometry2D.is_point_in_polygon(origin - half + Vector2.ONE, area)
		and Geometry2D.is_point_in_polygon(expected_end + half - Vector2.ONE, area)
		and not Geometry2D.is_point_in_polygon(origin + Vector2(50.0, half.y + 1.0), area))

	var hp := Game.hp
	var starting_y: float = player.global_position.y
	boss.hurt(1.0, false, Vector2.DOWN)
	Input.action_press("move_up")
	await frames(30)
	Input.action_release("move_up")
	check("marked_path_stays_fixed_when_the_hero_moves_and_hits", effects.tele.has(mark)
		and boss.center().distance_to(origin) < POSITION_TOLERANCE
		and mark.get("b") == endpoint and player.global_position.y < starting_y - 60.0)

	var travel := await _observe_charge(boss, origin, Vector2.RIGHT)
	check("open_charge_finishes_at_its_mark_without_lateral_drift", travel["seen"]
		and travel["motion_endpoint"] == endpoint and travel["center"].distance_to(expected_end) < POSITION_TOLERANCE
		and float(travel["max_drift"]) < POSITION_TOLERANCE and boss.n_stag == 0, travel)
	check("real_lateral_input_escapes_the_charge_without_dodge_immunity",
		Game.hp == hp and player.dodge_iframes == 0.0 and not effects.dmg_by.has("charge:dash"))

func _play_phase_two_hit() -> void:
	var boss := await _setup_charge(START_FEET, PLAYER_IN_PATH)
	var origin: Vector2 = boss.center()
	var hp := Game.hp
	boss.ph = 2
	boss.cd["pillars"] = 20.0
	boss.gcd = 0.0
	await frames(2)
	var mark := _warning(boss)
	check("phase_two_keeps_the_shorter_warning", effects.tele.has(mark)
		and is_equal_approx(float(mark.get("total", 0.0)), 0.6))
	var travel := await _observe_charge(boss, origin, Vector2.RIGHT)
	var expected := Game.incoming(maxf(1.0, roundf(boss.dmg * 1.3)), "dungeon")
	check("standing_in_the_marked_sweep_takes_one_charge_hit", travel["seen"]
		and hp - Game.hp == expected and effects.dmg_by.get("charge:dash") == expected,
		{"expected": expected, "damage": hp - Game.hp})

func _clip_the_wall_with_the_body() -> void:
	# The center ray misses the south face of the authored wall, but the body clips its corner.
	var boss := await _setup_charge(Vector2(500, 427))
	var origin: Vector2 = boss.center()
	var half: Vector2 = boss.box * 0.5
	var axis := Vector2(1.0, 0.4).normalized()
	var contact_x := 600.0 - half.x
	var contact_y := origin.y + (contact_x - origin.x) * axis.y / axis.x
	var expected_end := Vector2(contact_x, contact_y)
	var mark := _mark(boss, axis)
	var endpoint: Vector2 = mark.get("b", Vector2.INF)
	check("glancing_wall_caps_the_full_body_warning", contact_y > 420.0 and contact_y - half.y < 420.0
		and endpoint.distance_to(expected_end) < 1.0, {"end": endpoint, "contact": expected_end})
	var travel := await _observe_charge(boss, origin, axis)
	check("glancing_wall_stops_and_staggers_at_the_mark", travel["seen"]
		and travel["center"].distance_to(endpoint) < 1.0 and float(travel["max_drift"]) < POSITION_TOLERANCE
		and boss.n_stag == 1 and boss.staggered > 0.0, travel)

func _charge_squarely_into_the_wall() -> void:
	# Reproduce the center of the boss when his southern approach first locks onto the hero.
	var boss := await _setup_charge(Vector2(740, 671.25), Vector2(740, 465))
	var origin: Vector2 = boss.center()
	var half_height: float = boss.box.y * 0.5
	var mark := _mark(boss, Vector2.UP)
	var endpoint: Vector2 = mark.get("b", Vector2.INF)
	var expected_end := Vector2(740, 420.0 + half_height)
	check("perpendicular_warning_reaches_the_south_wall_face", effects.tele.has(mark)
		and endpoint.distance_to(expected_end) < 0.3,
		{"end": endpoint, "contact": expected_end})
	var travel := await _observe_charge(boss, origin, Vector2.UP)
	check("perpendicular_wall_contact_ends_the_dash_with_one_stagger", travel["seen"]
		and travel["center"].distance_to(endpoint) < POSITION_TOLERANCE
		and float(travel["max_drift"]) < POSITION_TOLERANCE and boss.n_stag == 1 and boss.staggered > 0.0,
		{"motion": travel, "staggers": boss.n_stag})

func _play_pillar_charge(break_first: bool) -> void:
	var boss := await _setup_charge()
	var origin: Vector2 = boss.center()
	var pillar: Node = main.world.spawn_arena("gravepillar", Vector2(620, 480), {"owner": boss, "hp": 60.0})
	boss.pillars = [pillar]
	var mark := _mark(boss, Vector2.RIGHT)
	var expected_end := origin + Vector2.RIGHT * CHARGE_SPEED * CHARGE_DURATION
	var endpoint: Vector2 = mark.get("b", Vector2.INF)
	var collision_x: float = pillar.hit_rect().position.x - boss.box.x * 0.5
	if break_first:
		await frames(12)
		pillar.hurt(pillar.hp + 1.0, true, Vector2.ZERO)
	var travel := await _observe_charge(boss, origin, Vector2.RIGHT)
	var stop: Vector2 = travel["center"]
	if break_first:
		check("broken_pillar_leaves_the_original_runway_clear", travel["seen"]
			and endpoint.distance_to(expected_end) < POSITION_TOLERANCE
			and stop.distance_to(expected_end) < POSITION_TOLERANCE and boss.n_stag == 0, travel)
	else:
		check("live_pillar_stops_the_charge_inside_the_mark_and_staggers", travel["seen"]
			and endpoint.distance_to(expected_end) < POSITION_TOLERANCE and absf(stop.x - collision_x) < 1.0
			and (not is_instance_valid(pillar) or pillar.dead) and boss.n_stag == 1 and boss.staggered > 0.0, travel)

func _stagger_before_release() -> void:
	var boss := await _setup_charge()
	var origin: Vector2 = boss.center()
	var mark := _mark(boss, Vector2.RIGHT)
	await frames(14)
	var was_visible: bool = effects.tele.has(mark)
	boss.add_stagger(100.0)
	await frames(55)
	check("full_stagger_cancels_the_windup_with_no_late_dash", was_visible and not effects.tele.has(mark)
		and _warning(boss).is_empty() and boss.motion.is_empty() and boss.center().is_equal_approx(origin)
		and boss.n_stag == 1 and boss.staggered > 0.0)

func _change_phase_as_warning_ends() -> void:
	var boss := await _setup_charge()
	var origin: Vector2 = boss.center()
	var mark := _mark(boss, Vector2.RIGHT)
	var next_tick := 1.0 / float(Engine.physics_ticks_per_second)
	var about_to_release := false
	for tick in ceili(WINDUP / next_tick) + 1:
		if not effects.tele.has(mark):
			break
		if float(mark["t"]) > 0.0 and float(mark["t"]) <= next_tick:
			about_to_release = true
			break
		await frames(1)
	boss.hp = boss.max_hp * 0.65
	await frames(2)
	check("phase_change_on_release_tick_prevents_any_dash_step", about_to_release and boss.ph == 2
		and boss.inv > 0.0 and boss.motion.is_empty() and boss.center().is_equal_approx(origin)
		and _warning(boss).is_empty() and not effects.tele.has(mark),
		{"phase": boss.ph, "about_to_release": about_to_release, "travel": boss.center().distance_to(origin)})

func _displace_boss_during_charge() -> void:
	var boss := await _setup_charge(START_FEET, Vector2(690, 598))
	var mark := _mark(boss, Vector2.RIGHT)
	boss.gcd = 9999.0
	var hp := Game.hp
	var active := false
	for tick in 60:
		if boss.motion.has("charge_end"):
			active = true
			break
		await frames(1)
	var original_body: Rect2 = boss.hit_rect()
	var was_outside: bool = player.body_rect().position.y > original_body.end.y
	boss.global_position += Vector2.DOWN * 120.0
	var displaced_center: Vector2 = boss.center()
	var displaced_body: Rect2 = boss.hit_rect()
	var runway := Rect2(displaced_body.position, displaced_body.size + Vector2(CHARGE_SPEED * CHARGE_DURATION, 0.0))
	await frames(55)
	check("externally_displaced_boss_cannot_damage_outside_the_mark", active and was_outside
		and runway.intersects(player.body_rect()) and not effects.tele.has(mark) and boss.motion.is_empty()
		and boss.center().is_equal_approx(displaced_center) and Game.hp == hp and not effects.dmg_by.has("charge:dash"),
		{"active": active, "position": boss.center(), "hp_lost": hp - Game.hp})

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	player = await hero("warrior", 4)
	Game.set_q(1, "active")
	Game.set_quest_step("q1", "crypt_inscription")
	await _play_open_charge()
	await _play_phase_two_hit()
	await _clip_the_wall_with_the_body()
	await _charge_squarely_into_the_wall()
	await _play_pillar_charge(false)
	await _play_pillar_charge(true)
	await _stagger_before_release()
	await _change_phase_as_warning_ends()
	await _displace_boss_during_charge()

	print("ARZHANG_CHARGE_TEST_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
