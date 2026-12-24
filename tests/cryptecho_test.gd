extends Node
## Map-level regression for the Crypt Echo rehearsal (position-controlled Godot player).
## godot --headless --fixed-fps 60 --path . -- --test res://tests/cryptecho_test.gd

const Echo = preload("res://visual3d/echo.gd")
const LOCATION := Vector2(426, 654)
var main: Node
var echo: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, info = null) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + name + ("" if info == null else " " + str(info)))

func wait_phase(want: int, limit := 250) -> bool:
	for i in limit:
		if echo.phase == want:
			return true
		await frames(1)
	return echo.phase == want

func move_to_mark(i: int) -> void:
	main.player.global_position = echo.to_global(Echo.PADS[i]) if i >= 0 else LOCATION + Vector2(0, 40)
	await frames(4)

func open_crypt() -> void:
	main.goto_map("dungeon", LOCATION + Vector2(0, 61))
	main.player.set_physics_process(false)
	main.player.invuln = 999.0
	await frames(6)
	echo = main.world.ysort.get_node_or_null("EmberEcho")

func count_enemies() -> int:
	var total := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.world == main.world and not enemy.dead and not bool(enemy.get("reliquary_guardian")):
			total += 1
	return total

func count_reliquary_guards() -> int:
	var total := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.world == main.world and not enemy.dead and bool(enemy.get("reliquary_guardian")):
			total += 1
	return total

func run(m: Node) -> void:
	main = m
	await frames(5)
	Game.rehearsal = true
	Game.practice_stage = "CryptQuickStart"
	Game.lang = "fa"
	Game.new_game("warrior")
	main.start_world()
	await frames(6)
	await open_crypt()
	check("echo_loaded_in_actual_crypt", is_instance_valid(echo))
	if not is_instance_valid(echo):
		get_tree().quit(1)
		return

	# The puzzle uses its own positional voice; verify it respects the global effects controls.
	check("echo_tone_uses_sound_effects_bus", echo.audio.bus == &"SFX", echo.audio.bus)
	Game.set_setting("sound", true)
	echo.tone(1)
	await frames(2)
	check("echo_tone_still_plays_with_sound_enabled", echo.audio.playing)
	Game.set_setting("sound", false)
	check("muting_while_a_tone_plays_stops_it", not echo.audio.playing)
	echo.tone(1)
	await frames(2)
	check("muted_echo_does_not_start_a_new_tone", not echo.audio.playing)

	check("practice_does_not_spawn_story_encounters", count_enemies() == 0)
	var stock: int = int(Game.state.get("potions", 0))
	await move_to_mark(0)
	check("demonstration_ignores_early_step", echo.phase == Echo.SHOW and echo.step == 0)
	var first_handoff: bool = await wait_phase(Echo.REPEAT)
	await frames(8)
	check("silent_demo_still_reaches_repeat", first_handoff and not echo.audio.playing)
	check("standing_on_wrong_mark_does_not_count_at_handoff", first_handoff and echo.phase == Echo.REPEAT and echo.step == 0,
		[echo.label.text, echo.phase, echo.elapsed, echo.to_local(main.player.global_position), get_tree().paused])
	check("fa_handoff_asks_player_to_step_off", "کنار برو" in echo.label.text, echo.label.text)
	await move_to_mark(1)
	check("moving_between_marks_before_neutral_does_not_count", echo.phase == Echo.REPEAT and echo.step == 0)
	await move_to_mark(-1)
	if echo.phase != Echo.REPEAT:
		echo.show_pattern()
		await wait_phase(Echo.REPEAT)
	Game.lang = "en"
	await move_to_mark(0)
	check("deliberate_wrong_mark_starts_retry", echo.phase == Echo.WRONG and echo.step == 0
		and int(Game.state.get("potions", 0)) == stock, echo.label.text)
	check("retry_prompt_is_usable_without_audio", "Watch" in echo.label.text, echo.label.text)
	await move_to_mark(1)
	var restarted := await wait_phase(Echo.SHOW)
	check("wrong_step_replays_pattern_automatically", restarted and echo.step == 0)
	await wait_phase(Echo.REPEAT)
	await frames(8)
	check("standing_on_first_correct_mark_does_not_skip_first_step", echo.phase == Echo.REPEAT and echo.step == 0)
	check("en_handoff_asks_player_to_step_off", "Step off" in echo.label.text, echo.label.text)

	await move_to_mark(-1)
	check("neutral_ground_reenables_repeat_prompt", echo.phase == Echo.REPEAT and "same order" in echo.label.text)
	# Diagnose the reward independently even when the previous input regression failed.
	if echo.phase != Echo.REPEAT or echo.step != 0:
		echo.show_pattern()
		await wait_phase(Echo.REPEAT)
	await move_to_mark(1)
	check("fresh_step_on_first_mark_counts_once", echo.phase == Echo.REPEAT and echo.step == 1)
	await frames(12)
	check("holding_a_mark_does_not_count_again", echo.phase == Echo.REPEAT and echo.step == 1)
	await move_to_mark(0)
	await move_to_mark(2)
	check("correct_order_lights_seal", echo.phase == Echo.WON and bool(Game.state.get("ember_echo_solved", false)))
	check("potion_reward_granted_exactly_once_and_hud_updates",
		int(Game.state.get("potions", 0)) == stock + 1 and main.hud.pot_chip.get_node("Value").text == Game.num(stock + 1),
		[Game.state.get("potions", 0), main.hud.pot_chip.get_node("Value").text])
	await move_to_mark(-1)
	await move_to_mark(1)
	check("completed_pattern_does_not_pay_again", int(Game.state.get("potions", 0)) == stock + 1)
	main.goto_map("village", Vector2(433, 524))
	await frames(6)
	await open_crypt()
	check("reentry_keeps_seal_lit_without_repeating_reward", is_instance_valid(echo) and echo.phase == Echo.WON
		and int(Game.state.get("potions", 0)) == stock + 1)
	Game.rehearsal = false
	Game.practice_stage = ""
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "crypt_inscription")
	await open_crypt()
	check("story_keeps_four_roamers_before_inscription", count_enemies() == 4, count_enemies())
	check("optional_reliquary_guard_is_separate_before_inscription", count_reliquary_guards() == 1)
	Game.quest_point_interact("dungeon", "crypt_inscription")
	main.world._ensure_q1_boss()
	await frames(3)
	check("story_keeps_all_five_enemies_after_inscription", count_enemies() == 5, count_enemies())
	check("optional_reliquary_guard_is_separate_after_inscription", count_reliquary_guards() == 1)
	print("CRYPT_ECHO_TEST_FAILURES ", failures)
	get_tree().quit(0 if failures == 0 else 1)
