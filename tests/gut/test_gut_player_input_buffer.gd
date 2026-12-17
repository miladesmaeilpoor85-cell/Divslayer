extends GutTest

const PlayerScript := preload("res://scripts/player.gd")


func test_buffers_attack_during_cooldown_or_pending_impact() -> void:
	assert_true(
		PlayerScript.should_buffer_attack_input(false, false, false, 0.15, false),
		"Attack input during cooldown should be buffered"
	)
	assert_true(
		PlayerScript.should_buffer_attack_input(false, false, false, 0.0, true),
		"Attack input while impact is pending should be buffered"
	)


func test_rejects_buffer_when_dead_blocking_or_ultimate() -> void:
	assert_false(PlayerScript.should_buffer_attack_input(true, false, false, 0.15, false))
	assert_false(PlayerScript.should_buffer_attack_input(false, true, false, 0.15, false))
	assert_false(PlayerScript.should_buffer_attack_input(false, false, true, 0.15, false))
	assert_false(PlayerScript.should_buffer_attack_input(false, false, false, 0.0, false))


func test_can_release_buffered_attack_only_when_ready() -> void:
	assert_true(PlayerScript.can_release_buffered_attack(0.12, 0.0, false, false, false, false))
	assert_false(PlayerScript.can_release_buffered_attack(0.12, 0.05, false, false, false, false))
	assert_false(PlayerScript.can_release_buffered_attack(0.12, 0.0, true, false, false, false))
	assert_false(PlayerScript.can_release_buffered_attack(0.0, 0.0, false, false, false, false))


func test_buffer_time_after_release_refreshes_only_for_heavy() -> void:
	assert_almost_eq(
		PlayerScript.buffer_time_after_release(0.08, false, 0.30),
		0.08,
		0.0001
	)
	assert_almost_eq(
		PlayerScript.buffer_time_after_release(0.08, true, 0.30),
		0.30,
		0.0001
	)
	assert_almost_eq(
		PlayerScript.buffer_time_after_release(0.0, true, 0.30),
		0.0,
		0.0001
	)
