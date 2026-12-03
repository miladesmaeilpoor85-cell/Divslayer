extends Node
## Exercise real map exits, status effects and the Shadowfen story encounter in the running game.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(label: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + label + " " + str(detail))

func walk_to_exit(direction: Vector2, limit := 90) -> void:
	var start_map: String = main.world.key
	main.player.joy = direction
	for i in limit:
		if main.switching or main.world.key != start_map:
			break
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(55)

func keep_only(type: String) -> Node:
	var chosen: Node
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.type == type:
			chosen = foe
		else:
			foe.queue_free()
	return chosen

func exit_center(destination: String) -> Vector2:
	for door in get_tree().get_nodes_in_group("exits"):
		if door.get_parent() == main.world and door.get_meta("to", "") == destination:
			return door.get_meta("rect").get_center()
	return Vector2.INF

# Map JSON stores an arrival as the top-left of the player's 26 x 34 body.
# This covers base-map geometry; the live tests below cover scripted behavior too.
func check_base_map_arrivals() -> void:
	var maps := {}
	for file in DirAccess.get_files_at("res://data/Maps"):
		if not file.ends_with(".json"):
			continue
		var record = JSON.parse_string(FileAccess.get_file_as_string("res://data/Maps/" + file))
		if record is Dictionary and record.get("data") is Dictionary:
			maps[file.get_basename()] = record["data"]
	var doors := 0
	var collisions := []
	for source in maps:
		for door in maps[source].get("exits", []):
			doors += 1
			var target: String = door["to"]
			var body := Rect2(float(door["spawnX"]), float(door["spawnY"]), 26.0, 34.0)
			if not maps.has(target):
				collisions.append([source, target, "missing map"])
				continue
			var neighbor: Dictionary = maps[target]
			var bounds := Rect2(0.0, 0.0, float(neighbor["w"]), float(neighbor["h"]))
			if not bounds.encloses(body):
				collisions.append([source, target, "outside bounds"])
			for group in ["walls", "hazards", "exits"]:
				for zone in neighbor.get(group, []):
					var rect := Rect2(float(zone["x"]), float(zone["y"]), float(zone["w"]), float(zone["h"]))
					if body.intersects(rect):
						collisions.append([source, target, group])
	check("authored_arrivals_clear_base_map_walls_hazards_and_other_exits",
		maps.size() >= 22 and doors >= 41 and collisions.is_empty(), [maps.size(), doors, collisions])

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	var guard := 0
	while d.visible and guard < 20:
		d.skip_typing()
		d._block_until = 0
		d.advance()
		guard += 1
	await frames(2)

func tap_npc(expected_id: String) -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	var npc: Node = main.player.near_npc
	if button.is_empty() or not is_instance_valid(npc) or str(npc.get_meta("id", "")) != expected_id:
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	return main.hud.dialogue.visible

func verify_shadowfen_preparation_is_optional() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	var previous_lang: String = Game.lang
	for locale in ["en", "fa"]:
		Game.state = previous.duplicate(true)
		Game.lang = locale
		Game.set_q(1, "done")
		Game.set_q(2, "done")
		Game.set_q(3, "not_started")
		Game.brann_set("anvil")
		Game.state["defeated"] = {"boss": true, "boss2": true}
		Game.state["miri_met"] = false
		var zal_pos: Vector2 = Game.quest_target().get("pos", Vector2(443, 334))
		main.goto_map("village", zal_pos + Vector2(0, 24))
		await frames(6)
		var opened := await tap_npc("elder")
		var lines: Array = main.hud.dialogue.lines if opened else []
		var brief: String = str(lines.back()) if not lines.is_empty() else ""
		check("zal_separates_shadowfen_hunt_from_optional_brewing_" + locale, opened
			and brief.begins_with(Game.t("Hunt the Sorceress", "زنِ جادو را شکار کن"))
			and brief.contains(Game.t("If you'd like to brew", "اگر خواستی"))
			and brief.contains(Game.t("Rudabeh", "رودابه"))
			and brief.contains(Game.t("Simorgh", "سیمرغ")), brief)
		await finish_dialogue()
		check("shadowfen_hud_and_compass_work_without_meeting_rudabeh_" + locale,
			Game.q(3) == "active" and not bool(Game.state.get("miri_met", false))
			and main.hud.quest_l.text == Game.objective() and Game.quest_target().get("map") == "shadowfen"
			and Game.compass_point("peaks").get("to") == "shadowfen", Game.quest_target())
	Game.state = previous
	Game.lang = previous_lang
	Game.save_game()

func run(m: Node) -> void:
	main = m
	check_base_map_arrivals()
	await get_tree().process_frame
	Game.new_game("warrior")
	Game.lang = "fa"
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "active")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true}
	main.start_world()
	await frames(6)
	await verify_shadowfen_preparation_is_optional()
	main.goto_map("peaks", Vector2(70, 660))
	keep_only("")
	await frames(45)
	check("shadowfen_compass_points_at_live_west_door", Game.compass_point("peaks").get("to") == "shadowfen"
		and Game.compass_point("peaks").get("pos") == exit_center("shadowfen"))
	await walk_to_exit(Vector2.LEFT)
	check("walking_west_reaches_shadowfen", main.world.key == "shadowfen", main.world.key)
	if main.world.key == "shadowfen":
		var boss := keep_only("matriarch")
		check("sorceress_is_present", is_instance_valid(boss))
		if is_instance_valid(boss):
			# Stay just beyond her fight trigger, but within her old dive range.
			boss.global_position = Vector2(660, 200)
			main.player.global_position = Vector2(1040, 187)
			var start: Vector2 = boss.global_position
			await frames(48)
			check("no_ambush_before_the_boss_intro", not boss.engaged and not boss.cloaked
				and boss.get("moves").is_empty() and boss.global_position.is_equal_approx(start),
				[boss.engaged, boss.cloaked, boss.get("moves"), start.distance_to(boss.global_position)])
			main.player.joy = Vector2.LEFT
			await frames(60)
			main.player.joy = Vector2.ZERO
			check("walking_into_range_starts_the_localized_intro",
				boss.engaged and main.hud.intro.on and main.hud.intro.name_l.text == Game.boss_name("matriarch"),
				[boss.engaged, main.hud.intro.on])
			if main.hud.intro.on:
				main.hud.intro.finish()
			# Isolate the real final-hit/quest signal, not a balance test.
			boss.hp = 1.0
			boss.inv = 0.0
			boss._set_hidden(false)
			boss.hurt(9999.0, false, Vector2.RIGHT)
			await frames(8)
			check("sorceress_victory_routes_to_zal", Game.q(3) == "complete"
				and Game.compass_point("shadowfen").get("to") == "peaks"
				and Game.compass_point("peaks").get("to") == "forest")

	# Chapter II checkpoint: enter the Sanctum by walking through its compass door.
	Game.set_q(3, "done")
	Game.state["defeated"]["matriarch"] = true
	Game.Ch2.set_step("keeper")
	main.player.revive()
	main.goto_map("peaks", Vector2(560, 77))
	keep_only("")
	await frames(45)
	check("sorush_compass_points_at_live_north_door", Game.compass_point("peaks").get("to") == "sanctum"
		and Game.compass_point("peaks").get("pos") == exit_center("sanctum"))
	await walk_to_exit(Vector2.UP)
	check("walking_north_reaches_sanctum", main.world.key == "sanctum", main.world.key)
	if main.world.key == "sanctum":
		var feet: Vector2 = main.player.global_position
		check("arrival_does_not_apply_freeze", not main.world.on_ice(main.player.body_rect())
			and not main.player.statuses.has("freeze"), [feet, main.player.statuses.has("freeze")])
		check("sanctum_arrival_is_next_to_its_return_door",
			feet.distance_to(exit_center("peaks")) <= 85.0, feet)
		# The entry protection comes from the authored position, not ice immunity.
		main.player.global_position = Vector2(560, 940)
		await frames(4)
		check("original_ice_patch_still_slows_when_entered", main.player.statuses.has("freeze"))
		main.player.revive()
		main.player.global_position = feet
		keep_only("")
		await frames(4)
		var home := exit_center("peaks") + Vector2(0, 17)
		await walk_to_exit((home - feet).normalized())
		check("walking_back_reaches_original_peaks_door", main.world.key == "peaks"
			and main.player.global_position.distance_to(exit_center("sanctum")) <= 85.0,
			[main.world.key, main.player.global_position])
	get_tree().quit(1 if failures else 0)
