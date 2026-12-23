extends "res://tests/questpointtest.gd"
## Native ground binding and actual static hazard/body separation plus real
## walking along the new strip. Enemies removed to isolate terrain fairness.
const BOARDWALK := [
	Vector3(128.000, 527.000, 3.755),
	Vector3(140.745, 527.835, 3.741),
	Vector3(153.491, 528.667, 3.728),
	Vector3(166.236, 529.496, 3.717),
	Vector3(178.979, 530.366, 4.596),
	Vector3(191.707, 531.423, 4.287),
	Vector3(204.464, 531.999, 0.252),
	Vector3(217.236, 531.923, -0.705),
	Vector3(230.007, 531.693, -1.345),
	Vector3(242.774, 531.331, -1.885),
	Vector3(255.530, 530.735, -6.267),
	Vector3(268.022, 528.148, -15.870),
	Vector3(280.183, 524.246, -18.692),
	Vector3(292.354, 520.379, -15.537),
	Vector3(304.868, 517.902, -6.381),
	Vector3(317.574, 516.600, -5.347),
	Vector3(330.300, 515.513, -4.437),
	Vector3(343.041, 514.614, -3.655),
	Vector3(355.792, 513.875, -3.002),
	Vector3(368.549, 513.267, -2.478),
	Vector3(381.312, 512.767, -1.976),
	Vector3(394.079, 512.378, -1.546),
	Vector3(406.847, 512.063, -1.321),
	Vector3(419.616, 511.774, -1.301),
	Vector3(432.385, 511.467, -1.487),
	Vector3(445.152, 511.096, -1.877),
	Vector3(457.916, 510.624, -2.339),
	Vector3(470.676, 510.064, -2.667),
	Vector3(483.434, 509.445, -2.863),
	Vector3(496.190, 508.798, -2.925),
	Vector3(508.946, 508.151, -2.854),
	Vector3(521.699, 507.445, -3.642),
	Vector3(534.442, 506.585, -3.934),
	Vector3(547.188, 505.759, -3.330),
	Vector3(559.946, 505.168, -1.824),
	Vector3(572.717, 505.004, 0.156),
	Vector3(585.489, 505.117, 0.843),
	Vector3(598.259, 505.374, 1.449),
	Vector3(611.025, 505.757, 1.975),
	Vector3(623.788, 506.248, 2.420),
	Vector3(636.548, 506.829, 2.785),
	Vector3(649.279, 507.808, 6.949),
	Vector3(661.884, 509.851, 11.213),
	Vector3(674.341, 512.667, 14.028),
	Vector3(686.685, 515.946, 15.513),
	Vector3(698.979, 519.409, 15.749),
	Vector3(711.295, 522.791, 14.750),
	Vector3(723.642, 526.059, 15.996),
	Vector3(735.857, 529.790, 17.682),
	Vector3(748.017, 533.697, 17.665),
	Vector3(760.234, 537.420, 15.941),
	Vector3(772.608, 540.578, 12.363),
	Vector3(785.175, 542.851, 9.359),
	Vector3(797.781, 544.905, 9.033),
	Vector3(810.411, 546.809, 7.993),
	Vector3(823.083, 548.403, 6.224),
	Vector3(835.805, 549.522, 3.702),
	Vector3(848.567, 549.995, 0.416),
	Vector3(861.340, 550.000, 0.000),
	Vector3(874.112, 550.000, 0.000),
	Vector3(886.884, 550.000, 0.000),
	Vector3(899.657, 550.000, 0.000),
	Vector3(912.429, 550.000, 0.000),
	Vector3(925.201, 550.145, 1.643),
	Vector3(937.958, 550.751, 3.821),
	Vector3(950.682, 551.856, 6.123),
	Vector3(963.223, 553.987, 24.702),
	Vector3(973.332, 561.710, 43.003),
	Vector3(982.562, 570.530, 47.547),
	Vector3(990.775, 580.310, 51.009),
	Vector3(999.061, 590.027, 46.565),
	Vector3(1007.977, 599.171, 45.599),
	Vector3(1017.061, 608.149, 43.233),
	Vector3(1026.768, 616.441, 36.895),
	Vector3(1037.561, 623.250, 29.458),
	Vector3(1048.862, 629.198, 26.044),
	Vector3(1060.499, 634.459, 22.615),
	Vector3(1072.427, 639.019, 19.248),
	Vector3(1084.599, 642.885, 16.027),
	Vector3(1096.904, 646.307, 15.038),
	Vector3(1109.279, 649.470, 13.534),
	Vector3(1121.747, 652.239, 11.398),
	Vector3(1134.322, 654.468, 8.589),
	Vector3(1147.000, 656.000, 5.072)
]

func clear_static_ticks() -> void:
	for h in main.world.hazards:
		h["tick"] = 0.0

func walk_lane(points: Array[Vector2]) -> Array:
	var slide_count := 0
	for target in points:
		var reached := false
		for i in 180:
			var delta: Vector2 = target - main.player.global_position
			if delta.length() < 5.0:
				reached = true
				break
			main.player.joy = delta.normalized()
			await frames(1)
			slide_count += main.player.get_slide_collision_count()
		if not reached:
			main.player.joy = Vector2.ZERO
			return [false, slide_count, main.player.global_position]
	main.player.joy = Vector2.ZERO
	return [true, slide_count, main.player.global_position]


func exact_shadowfen_hazards(world: Node) -> bool:
	var original: Array[Rect2] = [Rect2(200,200,120,70), Rect2(520,220,120,70), Rect2(780,200,120,70), Rect2(280,560,140,80), Rect2(540,540,120,80), Rect2(820,600,140,80), Rect2(200,860,160,80), Rect2(480,880,160,80), Rect2(800,880,160,80)]
	var extension: Array[Rect2] = [Rect2(120,1510,100,85), Rect2(500,1580,130,75), Rect2(1080,1520,90,90), Rect2(650,1840,100,80)]
	var actual: Array[Rect2] = []
	for h: Dictionary in world.hazards:
		if str(h.get("type", "")) != "poison":
			return false
		actual.append(h["rect"])
	return actual == original + extension

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(12)
	for cls in ["warrior", "mage", "rogue", "paladin"]:
		Game.new_game(cls)
		Game.Tut.skip()
		main.player.revive()
		main.goto_map("shadowfen", Vector2(180, 531))
		await frames(45)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.queue_free()
		await frames(2)
		var ground: Sprite2D = main.world.get_node("Ground")
		check("registered_ground_" + cls,
			ground.visible and ground.texture.resource_path == "res://assets/art/Maps/shadowfen_boardwalk_ground.webp"
			and ground.texture.get_size() == Vector2(2400, 2000) and ground.scale == Vector2(0.5, 0.5))
		check("original_hazard_count_" + cls, exact_shadowfen_hazards(main.world))
		main.player.global_position = Vector2(940, 610) # original planks at this exact point
		clear_static_ticks()
		check("legacy_plank_triggered_poison_" + cls, main.world.hazard_hits(main.player.body_rect(), 0.0).has("poison"))
		var hits := 0
		var sample_count := 0
		var safe_route: Array[Vector2] = []
		for slat: Vector3 in BOARDWALK:
			var center := Vector2(slat.x, slat.y)
			var perpendicular := Vector2.UP.rotated(deg_to_rad(slat.z))
			for off in [-14.0, -7.0, 0.0, 7.0, 14.0]:
				main.player.global_position = center + perpendicular * off
				clear_static_ticks()
				if not main.world.hazard_hits(main.player.body_rect(), 0.0).is_empty() or main.world.wall_hit(main.player.body_rect()):
					hits += 1
				sample_count += 1
			# Physical walk avoids triggering the intentional exits at each endpoint.
			if center.x >= 168.0 and center.x <= 1110.0:
				safe_route.append(center)
		check("all_native_body_samples_safe_" + cls, hits == 0 and sample_count == BOARDWALK.size() * 5, [hits, sample_count])
		main.player.global_position = safe_route[0]
		Game.hp = Game.max_hp()
		main.player.invuln = 0.0
		await frames(2)
		var start_hp: float = Game.hp
		var walked := await walk_lane(safe_route)
		safe_route.reverse()
		var returned := await walk_lane(safe_route)
		check("real_movement_no_wall_or_poison_" + cls, walked[0] and returned[0] and walked[1] == 0 and returned[1] == 0 and Game.hp == start_hp, [walked, returned, start_hp, Game.hp])
	check("expected_native_cases", results.size() == 20)
	printerr("SHADOWFEN_BOARDWALK_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
