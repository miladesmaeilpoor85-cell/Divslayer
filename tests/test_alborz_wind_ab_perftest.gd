extends Node
## Alborz wind subsystem A/B: same seeded world, short replayed route and input schedule.
## Use a disposable save profile; this test starts and saves a new game:
##   profile=$(mktemp -d)
##   XDG_DATA_HOME="$profile/data" DIVSLAYER_BENCH_ISOLATED=1 godot --headless --fixed-fps 60 --path . -- --test res://tests/test_alborz_wind_ab_perftest.gd
## Optional --wind-on-first reverses arm order. Headless wall time is not GPU time.

const SAMPLE_FRAMES := 240
const WARMUP_FRAMES := 30
const RUN_SEED := 6411
const WindGustController = preload("res://scripts/wind_gust.gd")

var main: Node


func _frames(n: int) -> void:
	for _i: int in range(n):
		await get_tree().process_frame


func _reject(reason: String) -> void:
	printerr("ALBORZ_WIND_AB_FAIL " + reason)
	get_tree().quit(1)


func _active_particles(root: Node) -> int:
	# Configured capacity of emitting CPU nodes, not a census of live particles.
	var count := 0
	for emitter in root.find_children("*", "CPUParticles2D", true, false):
		if emitter.emitting:
			count += int(emitter.amount)
	return count


func _sample_alborz(wind_enabled: bool, area: Rect2) -> Dictionary:
	if is_instance_valid(main.world):
		main._quit_to_title()
		await _frames(2)
	seed(RUN_SEED)
	main._on_start("warrior", false)
	Game.state["level"] = 6
	Game.state["day_t"] = 0.87
	var center := area.get_center()
	seed(RUN_SEED + 1)
	main.goto_map("alborz", center)
	if main.world.wind_zones.is_empty() or main.world.wind_zones[0]["rect"] != area:
		return {}
	main.world.atmos.forced = "snow"
	main.world.atmos.set_weather("snow")

	if wind_enabled:
		for zone in main.world.wind_zones:
			var controller = zone["controller"]
			controller.phase = WindGustController.Phase.ACTIVE
			controller.remaining_seconds = WindGustController.MAX_DURATION
	else:
		main.world.wind_zones.clear()
		if is_instance_valid(main.world.wind_visual):
			main.world.wind_visual.queue_free()
			main.world.wind_visual = null

	Game.hp = 99999.0
	await _frames(WARMUP_FRAMES)
	var span := minf(18.0, area.size.x * 0.1)
	var elapsed_us := PackedFloat64Array()
	var total_us := 0.0
	var max_us := 0.0
	var drift_samples := 0
	var active_samples := 0
	var accepted_attacks := 0
	var accepted_dodges := 0
	var particle_peak := 0
	var nodes_peak := 0
	for i: int in range(SAMPLE_FRAMES):
		var x := lerpf(-span, span, pingpong(float(i) / 60.0, 1.0))
		var pose := center + Vector2(x, 0)
		if not area.has_point(pose):
			return {}
		# Pin before each sampled frame so wind/dodge drift cannot select a different route.
		main.player.global_position = pose
		var drift: Vector2 = main.world.wind_drift(pose)
		drift_samples += int(not drift.is_zero_approx())
		if wind_enabled and main.world.wind_zones[0]["controller"].is_active():
			active_samples += 1
		Game.hp = 99999.0
		var started_us := Time.get_ticks_usec()
		if i % 20 == 0:
			var previous_cd: float = main.player.atk_cd
			main.player.attack()
			accepted_attacks += int(main.player.atk_cd > previous_cd)
		if i % 60 == 0:
			var previous_rolls: int = main.player.rolls_n
			main.player.dodge()
			accepted_dodges += int(main.player.rolls_n > previous_rolls)
		await get_tree().process_frame
		var dt_us := float(Time.get_ticks_usec() - started_us)
		elapsed_us.append(dt_us)
		total_us += dt_us
		max_us = maxf(max_us, dt_us)
		if i % 20 == 0 or i == SAMPLE_FRAMES - 1:
			particle_peak = maxi(particle_peak, _active_particles(main.world))
			nodes_peak = maxi(nodes_peak, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))

	elapsed_us.sort()
	var visual: Node = main.world.wind_visual
	return {
		"frame_ms": snapped(total_us / float(SAMPLE_FRAMES) / 1000.0, 0.001),
		"p95_ms": snapped(elapsed_us[ceili(SAMPLE_FRAMES * 0.95) - 1] / 1000.0, 0.001),
		"worst_ms": snapped(max_us / 1000.0, 0.001),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"nodes_sampled_peak": nodes_peak,
		"particles": _active_particles(main.world),
		"particle_capacity_sampled_peak": particle_peak,
		"wind_zones": main.world.wind_zones.size(),
		"wind_visual_active": is_instance_valid(visual),
		"wind_visual_nodes": 1 + visual.get_child_count() if is_instance_valid(visual) else 0,
		"wind_owned_particle_capacity": _active_particles(visual) if is_instance_valid(visual) else 0,
		"wind_active_samples": active_samples,
		"nonzero_drift_samples": drift_samples,
		"accepted_attacks": accepted_attacks,
		"accepted_dodges": accepted_dodges,
	}


func run(m: Node) -> void:
	main = m
	if OS.get_environment("DIVSLAYER_BENCH_ISOLATED") != "1" or not OS.has_environment("XDG_DATA_HOME") or FileAccess.file_exists(Game.SAVE_PATH):
		_reject("A fresh disposable XDG_DATA_HOME and DIVSLAYER_BENCH_ISOLATED=1 are required.")
		return
	var map_data: Dictionary = Game.map_data("alborz").get("data", {})
	var zones: Array = map_data.get("windGusts", [])
	if zones.is_empty() or not (zones[0] is Dictionary):
		_reject("Missing Alborz wind zone.")
		return
	var bounds: Array = zones[0].get("rect", [])
	if bounds.size() != 4 or float(bounds[2]) <= 0.0 or float(bounds[3]) <= 0.0:
		_reject("Malformed Alborz wind zone bounds.")
		return
	var area := Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3]))
	var on_first := "--wind-on-first" in OS.get_cmdline_user_args()
	var first := await _sample_alborz(on_first, area)
	var second := await _sample_alborz(not on_first, area)
	var wind_on := first if on_first else second
	var wind_off := second if on_first else first
	if wind_on.is_empty() or wind_off.is_empty():
		_reject("Could not replay the same authored route in both arms.")
		return
	if wind_off["wind_zones"] != 0 or wind_off["wind_visual_active"] or wind_off["nonzero_drift_samples"] != 0:
		_reject("OFF condition still contains wind.")
		return
	if not wind_on["wind_visual_active"] or wind_on["wind_active_samples"] != SAMPLE_FRAMES or wind_on["nonzero_drift_samples"] != SAMPLE_FRAMES:
		_reject("ON condition did not keep the primary gust active throughout the route.")
		return
	if wind_on["accepted_attacks"] != wind_off["accepted_attacks"] or wind_on["accepted_dodges"] != wind_off["accepted_dodges"]:
		_reject("Attack/dodge acceptance differs between arms: " + str([wind_off, wind_on]))
		return
	var delta := {
		"delta_frame_ms": snappedf(wind_on["frame_ms"] - wind_off["frame_ms"], 0.001),
		"delta_p95_ms": snappedf(wind_on["p95_ms"] - wind_off["p95_ms"], 0.001),
		"delta_worst_ms": snappedf(wind_on["worst_ms"] - wind_off["worst_ms"], 0.001),
		"delta_nodes": int(wind_on["nodes"]) - int(wind_off["nodes"]),
		"delta_particles": int(wind_on["particles"]) - int(wind_off["particles"]),
		"delta_wind_owned_particle_capacity": int(wind_on["wind_owned_particle_capacity"]) - int(wind_off["wind_owned_particle_capacity"]),
	}
	print("ALBORZ_WIND_AB_JSON " + JSON.stringify({
		"map": "alborz", "fixed_pos": [area.get_center().x, area.get_center().y], "frames": SAMPLE_FRAMES,
		"order": "on,off" if on_first else "off,on",
		"metric_scope": "headless wall-clock; particles are emitting CPU capacity, not live particles",
		"wind_off": wind_off, "wind_on": wind_on, "delta": delta,
	}))
	get_tree().quit(0)
