extends GutTest


func test_starts_in_warning_with_zero_drift() -> void:
	var gust := WindGust.new({
		"warning_seconds": 1.0,
		"active_seconds": 1.5,
		"rest_seconds": 2.0,
		"direction": Vector2(1.0, 0.0),
		"drift_speed": 45.0,
		"shelter_multiplier": 0.1,
	})
	assert_eq(gust.phase, WindGust.Phase.WARNING)
	assert_false(gust.is_active())
	assert_eq(gust.drift_velocity(false, false), Vector2.ZERO)


func test_advances_through_active_and_respects_shelter_and_dodge() -> void:
	var gust := WindGust.new({
		"warning_seconds": 1.0,
		"active_seconds": 1.5,
		"rest_seconds": 2.0,
		"direction": Vector2.RIGHT,
		"drift_speed": 50.0,
		"shelter_multiplier": 0.1,
	})
	gust.advance(1.0)
	assert_eq(gust.phase, WindGust.Phase.ACTIVE)
	assert_true(gust.is_active())
	assert_almost_eq(gust.drift_velocity(false, false).x, 50.0, 0.01)
	assert_almost_eq(gust.drift_velocity(true, false).x, 5.0, 0.01)
	assert_eq(gust.drift_velocity(false, true), Vector2.ZERO)


func test_clamps_unsafe_config_and_resets_cleanly() -> void:
	var gust := WindGust.new({
		"warning_seconds": 0.5,
		"active_seconds": 1.0,
		"rest_seconds": 1.0,
		"drift_speed": 999.0,
		"shelter_multiplier": 0.9,
	})
	gust.advance(0.5)
	assert_almost_eq(gust.drift_velocity(false, false).length(), WindGust.MAX_DRIFT_SPEED, 0.01)
	assert_almost_eq(
		gust.drift_velocity(true, false).length(),
		WindGust.MAX_DRIFT_SPEED * WindGust.MAX_SHELTER_MULTIPLIER,
		0.01
	)
	gust.reset()
	assert_eq(gust.phase, WindGust.Phase.WARNING)
	assert_eq(gust.drift_velocity(false, false), Vector2.ZERO)
