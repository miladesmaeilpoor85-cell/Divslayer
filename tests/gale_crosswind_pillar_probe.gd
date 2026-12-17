extends Node
## Native High Eyrie combat physics with controlled boss/player starting positions.
## Use an isolated XDG profile. No claims about rendered warning or touch hardware.

const BossEffects = preload("res://scripts/bossfx.gd")

const CASES := {
	"core": [Vector2(500, 458), Vector2(500, 240), Vector2.RIGHT, Vector2.LEFT],
	"west_pillar": [Vector2(370, 397), Vector2(370, 180), Vector2.RIGHT, Vector2.LEFT],
	"east_pillar": [Vector2(632, 397), Vector2(632, 180), Vector2.LEFT, Vector2.RIGHT],
	"east_shelf": [Vector2(752, 563), Vector2(526, 551), Vector2.DOWN, Vector2.UP],
	"narrow_shelf_corner": [Vector2(684, 467), Vector2(465, 455), Vector2.DOWN, Vector2.UP],
}

var main: Node
var failures: Array[String] = []

func ticks(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame

func run(m: Node) -> void:
	main = m
	seed(61841)
	Game.new_game("warrior")
	for option: String in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.set_setting("fx", 0)
	Game.state["level"] = 20
	Game.state["armor"] = 5
	Game.Ch4.st()["scout_rescued"] = true
	Game.Ch4.set_step("done")
	main.start_world()
	await ticks(5)
	for key: String in CASES:
		for windy: bool in [false, true]:
			for mode: String in ["stand", "walk_open", "walk_other"]:
				await probe(key, windy, mode)
	await probe("core", false, "inside_paint")
	await probe("core", false, "outside_paint")
	check_outline()
	print("GALE_PROBE_END ", JSON.stringify(failures))
	if failures.is_empty():
		print("PASS gale_crosswind_paint_and_escape")
	get_tree().quit(0 if failures.is_empty() else 1)


func check_outline() -> void:
	var probe := {"w": 42.0, "src": "crosswind"}
	var radius := BossEffects._lane_warning_half_width(probe)
	var outline := BossEffects._crosswind_warning_outline(470.0, radius)
	var covered := [false, false, false, false]
	for point: Vector2 in outline:
		covered[0] = covered[0] or is_equal_approx(point.x, -29.0)
		covered[1] = covered[1] or is_equal_approx(point.x, 499.0)
		covered[2] = covered[2] or is_equal_approx(point.y, -29.0)
		covered[3] = covered[3] or is_equal_approx(point.y, 29.0)
	if not is_equal_approx(radius, BossEffects._lane_contact_radius(probe)) or covered.has(false):
		failures.append("visual outline does not match crosswind contact extent")
	if not is_equal_approx(BossEffects._lane_warning_half_width({"w": 42.0, "src": "charge"}), 21.0):
		failures.append("other lane warnings must not change")

func probe(key: String, windy: bool, mode: String) -> void:
	main.goto_map("alborz_eyrie", Vector2(80, 570))
	await ticks(4)
	var w: Node = main.world
	var p: CharacterBody2D = main.player
	var b: Node
	for boss_node: Node in get_tree().get_nodes_in_group("bosses"):
		if boss_node.world == w and boss_node.type == "alborzwarden":
			b = boss_node
	var label := "%s/%s/%s" % [key, "gust" if windy else "calm", mode]
	if not is_instance_valid(b) or w.wind_zones.is_empty():
		failures.append(label + ": fixture missing")
		return
	var cfg: Array = CASES[key]
	p.global_position = cfg[0]
	p.joy = Vector2.ZERO
	p.invuln = 0.0
	p.dodge_iframes = 0.0
	p.dodge_cd = 0.0
	p.stamina = 0.0
	Game.hp = Game.max_hp()
	b.global_position += cfg[1] - b.center()
	# Skip the introductory camera, never fabricate a cue or force a hit.
	b.engaged = true
	b.gcd = 0.0
	var gust: WindGust = w.wind_zones[0]["controller"]
	gust.phase = WindGust.Phase.ACTIVE if windy else WindGust.Phase.REST
	gust.remaining_seconds = gust.active_seconds if windy else gust.rest_seconds
	var fx: Node = b.bfx
	var lanes: Array = []
	for _i: int in 6:
		await ticks(1)
		lanes = fx.tele.filter(func(t): return t.get("src") == "crosswind" and t.get("kind") == "lane")
		if not lanes.is_empty():
			break
	if lanes.size() != 3 or b.ph != 1 or b.moves.get("crosswind", 0) != 1:
		failures.append(label + ": cue setup " + str([lanes.size(), b.moves, p.pc(), b.center()]))
		return
	var lane: Dictionary = lanes[1]
	var origin: Vector2 = (lane["pos"] + lane["b"]) * 0.5
	var walk: Vector2 = cfg[2] if mode == "walk_open" else cfg[3]
	var start: Vector2 = p.global_position
	var initial_wind: Vector2 = w.wind_drift(p.global_position)
	var impact_pos: Vector2 = p.pc()
	var ready := false
	var elapsed := 0
	var static_contacts := 0
	var peak_wind := initial_wind.length()
	var inside := true
	var max_hp := Game.hp
	var no_early_hit := true
	for i: int in 70:
		if bool(lane["done"]) or p.dead:
			break
		ready = ready or p.can_dodge()
		var along: float = (p.pc() - origin).dot(walk)
		if mode != "stand" and i >= 12:
			var target := 58.0 if key == "east_shelf" else 48.0
			if mode == "inside_paint":
				target = 25.0
			elif mode == "outside_paint":
				target = 30.0
			p.joy = walk if along < target else Vector2.ZERO
		impact_pos = p.pc()
		inside = lanes.any(func(t): return fx.in_lane(t))
		peak_wind = maxf(peak_wind, w.wind_drift(p.global_position).length())
		await ticks(1)
		for j: int in p.get_slide_collision_count():
			if p.get_slide_collision(j).get_collider() is StaticBody2D:
				static_contacts += 1
				break
		if not bool(lane["done"]) and Game.hp < max_hp:
			no_early_hit = false
		elapsed += 1
	p.joy = Vector2.ZERO
	var damage := float(fx.dmg_by.get("crosswind", 0.0))
	var all_done := lanes.all(func(t): return bool(t["done"]))
	var axis: Vector2 = (lane["b"] - lane["pos"]).normalized()
	var offset: float = absf((impact_pos - origin).dot(axis.orthogonal()))
	print("GALE_CROSSWIND ", JSON.stringify({
		"key": key, "wind": windy, "mode": mode, "ticks": elapsed,
		"initial_wind": initial_wind.length(), "peak_wind": peak_wind,
		"contacts": static_contacts, "distance": impact_pos.distance_to(start - Vector2(0, 12)),
		"offset": offset, "inside": inside, "damage": damage, "dodge_ready": ready,
		"all_resolved": all_done, "early_hit": not no_early_hit,
		"player_pc": [impact_pos.x, impact_pos.y]
	}))
	if not all_done or elapsed < 54 or elapsed > 61 or not no_early_hit or p.dead or ready:
		failures.append(label + ": invalid native impact / timing / no-roll state")
	if mode == "walk_open" and (damage > 0.0 or inside):
		failures.append(label + ": sampled practical open heading failed")
	if mode == "stand" and not windy and damage <= 0.0:
		failures.append(label + ": expected stationary positive-damage control")
	if mode == "walk_other" and key in ["west_pillar", "east_pillar", "east_shelf"] and static_contacts <= 0:
		failures.append(label + ": expected actual pillar/shelf collision")
	if inside != (damage > 0.0):
		failures.append(label + ": sampled lane containment disagrees with reported damage")
	var painted_edge := BossEffects._lane_warning_half_width(lane)
	if mode == "inside_paint" and (offset <= 21.0 or offset >= painted_edge or not is_equal_approx(damage, 9.0)):
		failures.append(label + ": old invisible strip must now be painted, with the same damage")
	if mode == "outside_paint" and (offset <= painted_edge or offset >= painted_edge + 5.0 or damage != 0.0):
		failures.append(label + ": stepping just outside the new painted boundary must be safe")
