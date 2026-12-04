extends Node
## Debug playtest entry point. Uses the real hero and HUD with an isolated layout and profile.

const Course = preload("res://prototypes/shadowfen/watercourse.gd")
const CourseScene = preload("res://prototypes/shadowfen/watercourse.tscn")
const ROUTES := ["pier", "stone"]
const STATE_PATH := "user://shadowfen-water.json"
const EVENT_PATH := "user://shadowfen-water.ndjson"

var main: Node
var course: Node2D
var variant: String
var initial_route: String
var complete := false
var _returned := false
var _reached_east_bank := false
var _used := false
var _first_approach := ""
var _last_approach := ""
var _last_crossing := ""
var _started_at := 0
var _file: FileAccess

func _arg(flag: String, fallback: String) -> String:
	var index := Game.args.find(flag)
	return Game.args[index + 1] if index >= 0 and index + 1 < Game.args.size() else fallback

func run(m: Node) -> void:
	if FileAccess.file_exists(Game.SAVE_PATH) or FileAccess.file_exists(Game.SAVE_PATH + ".bak"):
		push_error("Shadowfen trial requires a separate profile. Start it with tools/playtest/shadowfen_water.sh.")
		get_tree().quit(2)
		return
	var mode := _arg("--variant", "B")
	var dry := _arg("--dry-route", "pier")
	if mode not in ["A", "B"] or dry not in ROUTES:
		push_error("Use --variant A|B and --dry-route pier|stone.")
		get_tree().quit(2)
		return
	Game.lang = _arg("--lang", Game.lang)
	if Game.has_arg("--left-handed"):
		Game.settings["left_hand"] = true
	var resume_run := Game.has_arg("--resume-water")
	if not start(m, mode, dry, resume_run):
		get_tree().quit(2)

func start(m: Node, mode: String, dry: String, resume_run := false) -> bool:
	main = m
	variant = mode
	initial_route = dry
	var restored := _restore() if resume_run else {}
	if resume_run and restored.is_empty():
		push_error("The saved water state could not be opened for this variant and starting route.")
		return false
	_file = FileAccess.open(EVENT_PATH, FileAccess.READ_WRITE if resume_run and FileAccess.file_exists(EVENT_PATH) else FileAccess.WRITE)
	if _file == null:
		push_error("Unable to open the Shadowfen event log.")
		return false
	_file.seek_end()
	_started_at = Time.get_ticks_msec()
	complete = bool(restored.get("complete", false))
	Game.rehearsal = true
	Game.practice_stage = "ShadowfenWaterTrial"
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.state["map"] = "shadowfen"
	Game.state["x"] = Course.START.x
	Game.state["y"] = Course.START.y
	Game.state["shadowfen_trial_complete"] = complete
	main.start_world(Course.layout())
	# The prototype's routes are read in the scene. The campaign compass would point to a different map.
	main.world.fx.overlay.get_node("Compass").queue_free()
	main.hud.minimap.hide()
	main.world.lighting.forced_phase = 1
	main.world.atmos.calm = true
	main.world.atmos.set_weather("")
	course = CourseScene.instantiate()
	main.world.add_child(course)
	course.setup(main.world, variant == "B", str(restored.get("route", dry)))
	course.route_changed.connect(_on_route_changed)
	main.player.interact.disconnect(main._on_interact)
	main.player.interact.connect(_on_interact)
	main.player.died.disconnect(main._on_died)
	main.player.died.connect(_restart_at_bank.call_deferred)
	_record("resume" if resume_run else "start", {"variant": variant, "initial_route": initial_route,
		"dry_route": course.dry_route, "language": Game.lang, "left_hand_layout": Game.settings["left_hand"],
		"size": [get_viewport().size.x, get_viewport().size.y]})
	return _save()

func _on_interact(target: Node) -> void:
	if target != course.lever:
		return
	var result: String = course.use(main.player)
	if result in ["inspected", "switched"]:
		_used = true
		_last_approach = ""
		_record("sluice", {"result": result, "dry_route": course.dry_route, "first_approach": _first_approach})
		var message := Game.t("The pier is open.", "راهِ اسکله باز است.") if course.dry_route == "pier" \
			else Game.t("The stone ford is open.", "گذرِ سنگی باز است.")
		main.hud.toast(message, "info")
	elif result == "occupied":
		main.hud.toast(Game.t("Someone is still crossing.", "کسی هنوز روی گذرگاه است."), "lock")

func _on_route_changed(_route: String) -> void:
	if not _save():
		main.hud.toast(Game.t("Water state could not be saved.", "وضعیت آب ذخیره نشد."), "lock")

func _restart_at_bank() -> void:
	if not is_instance_valid(course) or not is_instance_valid(main.player):
		return
	_record("retry", {"dry_route": course.dry_route})
	main.hud.pad.release_all()
	main.player.revive()
	Game.hp = Game.max_hp()
	Game.mp = Game.max_mp()
	main.player.enter_world(main.world, Course.START)
	_reached_east_bank = false
	_last_crossing = ""
	_last_approach = ""
	Game.stats_changed.emit()

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(course) or not is_instance_valid(main.player) or main.player.dead:
		return
	var feet: Vector2 = main.player.global_position
	if feet.x >= 190 and feet.x < Course.RIVER.position.x:
		var approach: String = course.route_at(Vector2(Course.RIVER.position.x + 1, feet.y))
		if not approach.is_empty() and approach != _last_approach:
			_last_approach = approach
			if not _used and _first_approach.is_empty():
				_first_approach = approach
			_record("approach", {"route": approach, "dry_route": course.dry_route, "after_interaction": _used})
	var crossing: String = course.route_at(feet)
	if not crossing.is_empty() and crossing != _last_crossing:
		_record("enter_crossing", {"route": crossing, "dry_route": course.dry_route})
	_last_crossing = crossing
	if Course.SHELTER.has_point(feet):
		_reached_east_bank = true
	if not complete and _reached_east_bank:
		complete = true
		Game.state["shadowfen_trial_complete"] = true
		_record("shelter_reached", {"dry_route": course.dry_route, "first_approach": _first_approach,
			"damage_taken": main.player.damage_taken})
		_save()
		Game.stats_changed.emit()
		main.hud.toast(Game.t("Shelter reached. You can return the same way.", "به پناهگاه رسیدی. از همین راه می‌توانی برگردی."), "info")
	elif _reached_east_bank and not _returned and feet.x < Course.RIVER.position.x:
		_returned = true
		_record("returned", {"dry_route": course.dry_route})

func _save() -> bool:
	var state := {"schema": 1, "variant": variant, "initial": initial_route, "route": str(course.dry_route), "complete": complete}
	return Game.write_safe(STATE_PATH, JSON.stringify(state), _valid_state)

func _valid_state(data: Variant) -> bool:
	return (data is Dictionary and data.get("schema") == 1 and data.get("variant") == variant
		and data.get("initial") == initial_route and data.get("route") in ROUTES and data.get("complete") is bool
		and (variant == "B" or data["route"] == initial_route))

func _restore() -> Dictionary:
	for path in [STATE_PATH, STATE_PATH + ".bak"]:
		if FileAccess.file_exists(path):
			var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if _valid_state(state):
				return state
	return {}

func _record(event: String, details: Dictionary) -> void:
	if _file == null:
		return
	var line := {"event": event, "elapsed_ms": Time.get_ticks_msec() - _started_at}
	line.merge(details)
	_file.store_line(JSON.stringify(line))
	_file.flush()
