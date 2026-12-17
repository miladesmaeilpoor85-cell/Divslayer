extends Node
## Fixed-position physics fixture on an authored Alborz wall, using the native east guard.
## Run with an isolated XDG_DATA_HOME: start and map entry can save user://.

const WALL := Rect2(985, 480, 28, 140)
const SHELTER := Rect2(885, 500, 110, 100)
const BAIT := Vector2(945, 559)
const HOME := Vector2(1034, 559)

func _ticks(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame

func _fail(message: String) -> void:
	printerr("ALBORZ_CHASE_FAIL: " + message)
	get_tree().quit(1)

func run(main: Node) -> void:
	seed(7143)
	main._on_start("warrior", false)
	Game.Ch4.set_step("rescue")
	for option: String in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	main.goto_map("alborz", BAIT)
	var w: Node = main.world
	var p: Node = main.player
	p.set_physics_process(false)
	p.global_position = BAIT
	var east: CharacterBody2D
	for child: Node in w.ysort.get_children():
		if not child.is_in_group("enemies"):
			continue
		if child.get("type") == "serpentguard" and child.get("home") == HOME:
			east = child as CharacterBody2D
		else:
			child.set_physics_process(false)
			child.queue_free()
	if east == null or not w.wall_rects.has(WALL) or w.wind_zones.is_empty() or not w.wind_zones[0]["shelters"].has(SHELTER):
		_fail("authored map/guard fixture missing: %s" % str(w.ysort.get_children()))
		return
	# World replacement frees the previous world's colliders at end of frame.
	east.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	east.global_position = HOME
	east.set_physics_process(true)
	# Record native physics evidence, not just endpoint distance: the guard must
	# physically go around an edge before crossing to the other side.
	var went_around := false
	var crossed_wall := false
	var teleported := false
	var entered_contact := false
	var first_contact_tick := -1
	var jitter_target := OS.get_environment("ALBORZ_CHASE_JITTER") == "1"
	var first_detour_sign := 0
	var reversals := 0
	var reached_far_side := false
	var settled := HOME
	var previous := east.global_position
	for i: int in 240:
		if jitter_target and not reached_far_side:
			# Straddle the symmetry line of the swept wall every six ticks.
			p.global_position = BAIT + Vector2(0, -6.0 if i % 12 < 6 else 6.0)
		await _ticks(1)
		var feet := east.global_position
		reached_far_side = reached_far_side or feet.x < WALL.position.x - 12.0
		var lateral := feet.y - previous.y
		if not reached_far_side and absf(lateral) > 0.25:
			var side := 1 if lateral > 0 else -1
			if first_detour_sign != 0 and side != first_detour_sign:
				reversals += 1
			first_detour_sign = side
		went_around = went_around or ((feet.y < WALL.position.y or feet.y > WALL.end.y + 18.0)
			and feet.x >= WALL.position.x - 12.0 and feet.x <= WALL.end.x + 12.0)
		var body := Rect2(feet - Vector2(9.6, 18), Vector2(19.2, 18)).grow(-0.2)
		crossed_wall = crossed_wall or WALL.intersects(body)
		if previous.distance_to(feet) > 3.0:
			print("ALBORZ_CHASE_STEP tick=%d %s -> %s" % [i + 1, str(previous), str(feet)])
		teleported = teleported or previous.distance_to(feet) > 3.0
		previous = feet
		if i == 119:
			settled = feet
		if float(east.get("contact_windup")) > 0.0:
			entered_contact = true
			if first_contact_tick < 0:
				first_contact_tick = i + 1
	var final := east.global_position
	var gap := final.distance_to(BAIT)
	var late_travel := final.distance_to(settled)
	var nonzero_collision := east.get_slide_collision_count() > 0
	var wind_allows_bait: bool = SHELTER.has_point(p.global_position)
	print("ALBORZ_CHASE_CROSS_WALL end=%s gap=%.3f after_tick120=%.3f colliding=%s alert=%s bypass=%s warning_tick=%d overlap=%s jumped=%s" %
		[str(final), gap, late_travel, str(nonzero_collision), str(east.get("alert")), str(went_around), first_contact_tick, str(crossed_wall), str(teleported)])
	print("ALBORZ_CHASE_SYMMETRY moving_target=%s reversals_before_cross=%d" % [str(jitter_target), reversals])
	if reversals != 0:
		_fail("guard reversed sides before clearing the symmetric wall")
		return
	# Positive control: normal pursuit still functions when the existing wall doesn't block it.
	p.global_position = Vector2(1045, 650)
	east.global_position = HOME
	var clear_start := east.global_position.distance_to(p.global_position)
	await _ticks(110)
	var clear_end := east.global_position.distance_to(p.global_position)
	print("ALBORZ_CHASE_CLEAR start=%.3f end=%.3f" % [clear_start, clear_end])
	if not wind_allows_bait or clear_start - clear_end < 15.0:
		_fail("invalid fixture or unobstructed chase control failed")
		return
	if gap > 45.0 or not went_around or crossed_wall or teleported or not entered_contact:
		_fail("native guard never reached strike range around the wall")
		return
	print("PASS alborz_obstacle_chase")
	get_tree().quit(0)
