extends "res://tests/wyrm_door_route_test.gd"
## Position fixtures on the authored Eyrie map. Native AI selects the ordinary vortex.
## Samples two pillar faces, two corners, and center, with / without environmental drift.
## Fixed headings compare wall collisions with successful displacement, not player strategy.
const POINTS := {
	"west": Vector2(379, 334), "east": Vector2(621, 334),
	"southwest": Vector2(390, 390), "southeast": Vector2(610, 390),
	"core": Vector2(500, 399),
}
const CASES := ["stand", "stand_spent", "walk_radial", "walk_south", "walk_south_spent", "roll_radial_early", "roll_south_early", "roll_radial_late"]
func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game(OS.get_environment("GALE_CLASS") if OS.has_environment("GALE_CLASS") else "warrior")
	Game.set_lang(OS.get_environment("GALE_LANG") if OS.has_environment("GALE_LANG") else "fa")
	Game.set_setting("left_hand", Game.lang == "en")
	Game.set_setting("fx", 0)
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = 20
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.st()["scout_rescued"] = true
	Game.Ch4.set_step("done")
	main.start_world()
	await frames(9)
	for loc in POINTS:
		for windy in [false, true]:
			for mode in CASES:
				await _probe_one(loc, windy, mode)
	done()

func _probe_one(loc: String, windy: bool, mode: String) -> void:
	# Return via the safe staging map to rebuild fresh boss, FX, and wind.
	main.goto_map("alborz", Vector2(1300, 600))
	await frames(4)
	main.goto_map("alborz_eyrie", Vector2(80, 570))
	await frames(4)
	var p: Node = main.player
	var b: Node
	for en in get_tree().get_nodes_in_group("bosses"):
		if en.world == main.world and en.type == "alborzwarden":
			b = en
	if not is_instance_valid(b):
		check("gale_probe_boss_present", false, [loc, windy, mode, main.world.key])
		return
	var tag := "%s/%s/%s" % [loc, "gust" if windy else "calm", mode]
	var gust: WindGust = main.world.wind_zones[0]["controller"]
	if windy:
		gust.advance(gust.remaining_seconds + 0.04)
	else:
		gust.advance(gust.remaining_seconds + gust.active_seconds + 0.04)
	Game.hp = Game.max_hp()
	p.stamina = 0.0 if mode.ends_with("spent") else Game.max_stamina()
	p.invuln = 0.0
	p.dodge_cd = 0.0
	p.dodge_iframes = 0.0
	p.dash_t = 0.0
	p.roll_t = 0.0
	p.joy = Vector2.ZERO
	p.global_position = POINTS[loc] + Vector2(0, 12)
	b.global_position += Vector2(500, 335) - b.center()
	b.gcd = 0.0
	await frames(2)
	var bfx: Node = b.bfx
	var seen: Array = bfx.tele.filter(func(t): return t.get("src") == "vortex" and t.get("kind") == "circle")
	check("gale_ring_start_" + tag, seen.size() == 1 and b.engaged and b.moves.get("vortex") == 1 and not p.dead,
		[seen.size(), b.moves, p.pc()])
	if seen.size() != 1:
		return
	var ring: Dictionary = seen[0]
	var origin: Vector2 = p.pc()
	var center: Vector2 = ring["pos"]
	var direction := Vector2.DOWN if mode.contains("south") else (origin - center).normalized()
	var roll0: int = p.rolls_n
	var perfect0 := int(bfx.counts["perfect"])
	var pad: Control = main.hud.pad
	var button: Vector2 = pad.buttons()["dodge"]["pos"]
	var stick := Vector2(pad.size.x * (0.82 if Game.lang == "en" else 0.18), pad.size.y * 0.63)
	var steering := false
	var response_frame := 12
	var response_seen := false
	var other_warning := false
	var before_last := origin
	var was_outside := false
	var elapsed := 0
	var actual_drift: Vector2 = main.world.wind_drift(p.global_position)
	var delay_dist := 0.0
	for i in 75:
		if bool(ring["done"]) or p.dead:
			break
		if i == 6 and mode.begins_with("stand"):
			var action: Label = main.hud.boss_ui.action_l
			var expected := Game.t("Leave the wind ring", "از حلقهٔ باد بیرون برو") if mode == "stand_spent" \
				else Game.t("Roll toward open ground", "به فضای باز غلت بزن")
			check("gale_ring_prompts_for_available_action_" + tag, action.visible and action.text == expected, action.text)
		var should_respond := float(ring["t"]) <= 0.25 if mode.ends_with("late") else i >= response_frame
		if not response_seen and should_respond and not mode.begins_with("stand"):
			response_seen = true
			touch(1, stick, true)
			drag(1, stick + direction * 52.0)
			steering = p.joy.dot(direction) > 0.75
			delay_dist = p.pc().distance_to(center)
			if mode.begins_with("roll"):
				touch(2, button, true)
				touch(2, button, false)
		before_last = p.pc()
		was_outside = not bfx.in_circle(ring)
		await frames(1)
		if not bool(ring["done"]) and bfx.tele.any(func(other): return other.get("src") != "vortex"):
			other_warning = true
		elapsed += 1
	if not mode.begins_with("stand"):
		touch(1, stick, false)
	var loss := float(bfx.dmg_by.get("vortex", 0.0))
	var perfect := int(bfx.counts["perfect"]) - perfect0
	check("gale_ring_resolves_with_expected_input_" + tag, bool(ring["done"]) and not p.dead and p.joy.is_zero_approx()
		and (mode.begins_with("stand") or steering) and (p.rolls_n - roll0 == (1 if mode.begins_with("roll") else 0))
		and (absf(actual_drift.y) > 0.1) == windy and not other_warning and b.busy > 0.05,
		[elapsed, steering, p.rolls_n - roll0, actual_drift, b.busy])
	if mode.begins_with("stand"):
		check("gale_ring_standing_inside_is_positive_control_" + tag, loss > 0.0 and not was_outside and perfect == 0)
	elif mode == "walk_south_spent":
		check("gale_ring_open_side_walk_escapes_without_a_roll_" + tag, loss == 0.0 and was_outside and perfect == 0
			and before_last.distance_to(center) >= bfx._circle_warning_radius(ring) + 4.0, before_last.distance_to(center))
	elif mode == "roll_south_early":
		check("gale_ring_open_side_roll_escapes_by_displacement_" + tag, loss == 0.0 and was_outside and perfect == 0)
	elif mode == "roll_radial_late":
		check("gale_ring_release_relative_roll_avoids_damage_" + tag, loss == 0.0 and (was_outside or perfect == 1))
	print("GALE_ESCAPE ", JSON.stringify([loc, windy, mode, loss, perfect, was_outside,
		snappedf(origin.distance_to(center), 0.01), snappedf(delay_dist, 0.01),
		snappedf(before_last.distance_to(center), 0.01), [before_last.x, before_last.y], actual_drift.y]))
