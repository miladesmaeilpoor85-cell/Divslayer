extends Node
## Run with a fresh XDG_DATA_HOME and --variant A|B --dry-route pier|stone.
## Movement uses player input and the actual PhysicsServer collision shapes.

const Entry = preload("res://tests/shadowfen_water_playtest.gd")
const Course = preload("res://prototypes/shadowfen/watercourse.gd")

var main: Node
var runner: Node
var failures: Array[String] = []
var lever_interactions := 0

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _check(label: String, ok: bool, details = null) -> void:
	if not ok:
		failures.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if details == null else "  " + str(details)))

func _option(flag: String, fallback: String) -> String:
	var index := Game.args.find(flag)
	return Game.args[index + 1] if index >= 0 and index + 1 < Game.args.size() else fallback

func _other(route: String) -> String:
	return "stone" if route == "pier" else "pier"

func _crossing_y(route: String) -> float:
	return 286.0 if route == "pier" else 150.0

func _walk_until(action: String, axis: int, bound: float, ticks := 220) -> bool:
	var direction := -1.0 if action in ["move_up", "move_left"] else 1.0
	var reached := false
	Input.action_press(action)
	for i in ticks:
		await _frames(1)
		var feet: Vector2 = main.player.global_position
		if (feet[axis] - bound) * direction >= 0.0:
			reached = true
			break
	Input.action_release(action)
	await _frames(2)
	return reached

func _move_to_bank(y: float) -> void:
	main.player.global_position = Vector2(192, y)
	await _frames(4)

func _blocked(route: String) -> bool:
	await _move_to_bank(_crossing_y(route))
	var entered := await _walk_until("move_right", 0, Course.RIVER.position.x + 24.0, 60)
	return not entered and main.player.global_position.x < Course.RIVER.position.x \
		and runner.course.route_at(main.player.global_position) == ""

func _round_trip(route: String) -> bool:
	var crossing_y := _crossing_y(route)
	await _move_to_bank(crossing_y)
	var entered := await _walk_until("move_right", 0, Course.RIVER.get_center().x)
	entered = entered and runner.course.route_at(main.player.global_position) == route
	var emerged := await _walk_until("move_right", 0, Course.SHELTER.get_center().x)
	if route == "stone":
		await _walk_until("move_down", 1, Course.SHELTER.get_center().y)
	var at_shelter: bool = Course.SHELTER.has_point(main.player.global_position) and runner.complete
	if route == "stone":
		await _walk_until("move_up", 1, crossing_y)
	var returned := await _walk_until("move_left", 0, Course.RIVER.position.x - 31.0)
	return entered and emerged and at_shelter and returned and not main.player.dead and main.player.damage_taken == 0

func _go_to_lever() -> void:
	main.player.global_position = Course.LEVER + Vector2(-14, 8)
	await _frames(4)

func _press_e() -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await _frames(2)

func _tap_talk() -> bool:
	var pad: Control = main.hud.pad
	var buttons: Dictionary = pad.buttons()
	if not buttons.has("talk"):
		return false
	var point: Vector2 = pad.get_global_transform_with_canvas() * (buttons["talk"]["pos"] as Vector2)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = point
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await _frames(2)
	return true

func _count_event(name: String, result := "") -> int:
	var count := 0
	for line in FileAccess.get_file_as_string(Entry.EVENT_PATH).split("\n", false):
		var event: Variant = JSON.parse_string(line)
		if event is Dictionary and event.get("event") == name and (result.is_empty() or event.get("result") == result):
			count += 1
	return count

func _save_state() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Entry.STATE_PATH))
	return data if data is Dictionary else {}

func _on_player_interact(target: Node) -> void:
	if target == runner.course.lever:
		lever_interactions += 1

func _close_trial() -> void:
	runner.set_physics_process(false)
	runner.queue_free()
	main.hud.queue_free()
	main.world.queue_free()
	main.hud = null
	main.world = null
	main.player = null
	await _frames(4)

func run(m: Node) -> void:
	main = m
	for path in [Entry.STATE_PATH, Entry.STATE_PATH + ".bak", Entry.EVENT_PATH, Game.SAVE_PATH, Game.SAVE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			_check("disposable_profile_required", false, path)
			get_tree().quit(2)
			return
	var variant := _option("--variant", "B")
	var initial := _option("--dry-route", "pier")
	runner = Entry.new()
	add_child(runner)
	runner.run(main)
	if not is_instance_valid(runner.course):
		_check("starts_from_cli_options", false)
		get_tree().quit(2)
		return
	await _frames(6)
	main.player.interact.connect(_on_player_interact)
	var closed := _other(initial)
	_check("starts_from_cli_options", runner.variant == variant and runner.initial_route == initial
		and runner.course.switchable == (variant == "B") and runner.course.dry_route == initial)
	_check("course_uses_its_own_layout", main.world.key == "shadowfen" and main.world.size == Course.SIZE
		and main.player.global_position.is_equal_approx(Course.START))
	_check("initial_flooded_crossing_blocks_player", await _blocked(closed), main.player.global_position)
	_check("initial_dry_crossing_reaches_shelter_and_returns", await _round_trip(initial), main.player.global_position)
	_check("round_trip_records_shelter_and_return", _count_event("shelter_reached") == 1 and _count_event("returned") == 1)

	await _go_to_lever()
	_check("lever_is_the_real_nearby_interaction", main.player.near_npc == runner.course.lever)
	if variant == "A":
		await _press_e()
		_check("fixed_variant_inspects_with_e", lever_interactions == 1 and runner.course.dry_route == initial
			and _count_event("sluice", "inspected") == 1)
		_check("fixed_variant_remains_closed_on_other_route", await _blocked(closed), main.player.global_position)
	else:
		var npc := Node2D.new()
		npc.position = (Course.PIER if initial == "pier" else Course.STONES[0]).get_center()
		npc.add_to_group("npcs")
		main.world.ysort.add_child(npc)
		var saved_before := _save_state()
		await _press_e()
		_check("npc_on_dry_crossing_prevents_switch", lever_interactions == 1 and runner.course.dry_route == initial
			and _save_state() == saved_before and _count_event("sluice", "switched") == 0)
		npc.queue_free()
		await _frames(4)
		var tapped := await _tap_talk()
		_check("touch_talk_switches_after_npc_moves", tapped and lever_interactions == 2
			and runner.course.dry_route == closed and _count_event("sluice", "switched") == 1)
		_check("retired_crossing_blocks_real_player", await _blocked(initial), main.player.global_position)
		_check("alternate_crossing_reaches_shelter_and_returns", await _round_trip(closed), main.player.global_position)

	var last_route: String = runner.course.dry_route
	await _move_to_bank(_crossing_y(last_route))
	main.player.invuln = 0.0
	main.player.take_hit(9999.0)
	await _frames(6)
	_check("retry_returns_to_dry_bank_with_water_state_intact", not main.player.dead and Game.hp == Game.max_hp()
		and main.player.global_position.is_equal_approx(Course.START) and runner.course.dry_route == last_route
		and _count_event("retry") == 1)
	var saved := _save_state()
	_check("water_progress_is_separate_from_campaign_save", saved.get("variant") == variant
		and saved.get("initial") == initial and saved.get("route") == last_route and saved.get("complete") == true
		and not FileAccess.file_exists(Game.SAVE_PATH) and not FileAccess.file_exists(Game.SAVE_PATH + ".bak"), saved)
	await _close_trial()

	runner = Entry.new()
	add_child(runner)
	var resumed: bool = runner.start(main, variant, initial, true)
	await _frames(6)
	_check("resume_restores_route_and_completed_shelter", resumed and runner.course.dry_route == last_route
		and runner.complete and _count_event("resume") == 1 and _count_event("returned") == 1)
	if resumed:
		_check("resumed_closed_crossing_still_blocks_player", await _blocked(_other(last_route)), main.player.global_position)
		await _close_trial()
	printerr("Shadowfen water ", variant, "/", initial, ": ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
