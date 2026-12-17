extends GutTest

const PadScript := preload("res://scripts/touch_pad.gd")
const GearScript := preload("res://scripts/gear.gd")


class TraceWorld:
	extends Node
	var fx: Node


class TracePlayer:
	extends "res://scripts/player.gd"
	var strikes: Array[bool] = []

	func attack(heavy := false) -> void:
		strikes.append(heavy)


var _old_class: String
var _old_state: Dictionary


func before_each() -> void:
	_old_class = Game.cls
	_old_state = Game.state.duplicate(true)
	Game.state["gear"] = {"eq": {}, "bag": []}
	Game.state["talents"] = {}


func after_each() -> void:
	Game.cls = _old_class
	Game.state = _old_state


func _baseline() -> bool:
	return OS.get_environment("DIVSLAYER_CALIBRATION_BASELINE") == "1"


func _hero() -> TracePlayer:
	var hero := TracePlayer.new()
	autofree(hero)
	hero.world = autofree(TraceWorld.new())
	hero.caster = autofree(preload("res://scripts/caster.gd").new())
	hero.stamina = 100.0
	return hero


func _ticks(hero: TracePlayer, count: int) -> void:
	const DT := 1.0 / 60.0
	for _i in range(count):
		var cooldown_before := hero.dodge_cd
		hero.dodge_cd = maxf(0.0, cooldown_before - DT)
		hero.atk_cd = maxf(0.0, hero.atk_cd - DT)
		if hero.has_method("_tick_dodge_buffer"):
			hero.call("_tick_dodge_buffer", DT, cooldown_before)
		hero._tick_attack_buffer(DT)


func _roll_tap(hero: TracePlayer, touch_id: int = -1) -> void:
	if _baseline():
		hero.dodge()
	else:
		hero.call("request_dodge", touch_id)


func test_attack_queue_dispatches_once_only_within_the_window() -> void:
	for cooldown in [0.10, 0.20, 0.35]:
		var hero := _hero()
		hero.atk_cd = cooldown
		hero.attack_press()
		hero.attack_release()
		assert_eq(hero.strikes.size(), 0)
		_ticks(hero, 30)
		var expected := 1 if cooldown == 0.10 or (_baseline() and cooldown == 0.20) else 0
		assert_eq(hero.strikes.size(), expected, "attack cooldown %.2fs" % cooldown)
		if expected == 1:
			assert_eq(hero.strikes, [false])


func test_held_heavy_still_dispatches_once() -> void:
	var hero := _hero()
	hero.atk_cd = 0.10
	hero.attack_press()
	_ticks(hero, 32)
	assert_eq(hero.strikes.size(), 0)
	hero.charge = 0.50
	hero.attack_release()
	_ticks(hero, 20)
	assert_eq(hero.strikes, [true])


func test_roll_buffer_uses_stamina_only_once_when_the_roll_dispatches() -> void:
	for cooldown in [0.0, 0.10, 0.18]:
		var hero := _hero()
		hero.dodge_cd = cooldown
		_roll_tap(hero)
		assert_eq(hero.stamina, 70.0 if cooldown == 0.0 else 100.0)
		_ticks(hero, 30)
		var expected := 1 if cooldown == 0.0 or (not _baseline() and cooldown == 0.10) else 0
		assert_eq(hero.rolls_n, expected, "roll cooldown %.2fs" % cooldown)
		assert_almost_eq(hero.stamina, 100.0 - 30.0 * expected, 0.0001)


func test_dodge_cancels_the_queued_attack_before_it_can_fire() -> void:
	var hero := _hero()
	hero.atk_cd = 0.10
	hero.dodge_cd = 0.10
	hero.attack_press()
	hero.attack_release()
	_roll_tap(hero)
	_ticks(hero, 20)
	assert_eq(hero.rolls_n, 0 if _baseline() else 1)
	assert_eq(hero.strikes.size(), 1 if _baseline() else 0)


func test_cancelled_touch_and_lost_focus_do_not_leave_a_queued_roll() -> void:
	for kind in ["cancel", "focus", "release_all", "low_stamina", "busy", "other_touch"]:
		var hero := _hero()
		hero.dodge_cd = 0.10
		var pad = PadScript.new()
		add_child_autofree(pad)
		pad.player = hero
		if kind == "low_stamina":
			hero.stamina = 29.0
		if kind == "busy":
			hero.caster.dance = {"fixture": true}
		_roll_tap(hero, 4)
		match kind:
			"cancel", "other_touch":
				var id := 4 if kind == "cancel" else 3
				pad.held[id] = "dodge"
				var event := InputEventScreenTouch.new()
				event.index = id
				event.canceled = true
				event.pressed = false
				pad._input(event)
			"focus":
				hero.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"release_all":
				pad.release_all()
			"low_stamina":
				hero.stamina = 100.0
			"busy":
				hero.caster.dance = {}
		_ticks(hero, 20)
		assert_eq(hero.rolls_n, 1 if kind == "other_touch" and not _baseline() else 0, kind)


func test_worn_sandals_are_additive_for_all_classes() -> void:
	var sandals: Dictionary = {}
	for item in GearScript.POOL:
		if item["name"] == "Worn Sandals":
			sandals = item
			break
	assert_false(sandals.is_empty())
	for hero_class in ["rogue", "mage", "warrior"]:
		Game.cls = hero_class
		var base_time: float = {"rogue": 0.58, "mage": 0.32, "warrior": 0.42}[hero_class]
		for equipped in [false, true]:
			Game.state["gear"]["eq"] = {"boots": sandals} if equipped else {}
			var bonus := 0.1 if equipped and (not _baseline() or hero_class == "warrior") else 0.0
			for ranks in [0, 1]:
				Game.talents()["dodge_master"] = ranks
				var hero := _hero()
				hero.dodge()
				assert_eq(hero.rolls_n, 1)
				assert_almost_eq(hero.dodge_iframes, base_time + bonus + 0.10 * ranks, 0.0001)

func test_mobile_tap_release_keeps_queued_roll() -> void:
	var hero := _hero()
	hero.dodge_cd = 0.10
	var pad = PadScript.new()
	add_child_autofree(pad)
	pad.player = hero
	pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pad.size = Vector2(960, 540)
	var dodge_pos: Vector2 = pad.buttons()["dodge"]["pos"]
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.position = pad.get_global_transform_with_canvas() * dodge_pos
	touch.pressed = true
	pad._input(touch)
	assert_eq(pad.held.get(4, ""), "dodge", "The actual touch handler must select Roll")
	touch.pressed = false
	pad._input(touch)
	_ticks(hero, 20)
	assert_eq(hero.rolls_n, 0 if _baseline() else 1)
