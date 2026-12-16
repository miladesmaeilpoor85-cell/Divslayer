extends Node
## Verify native map routing and volume settings for the crypt-only ambience.
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(ok: bool, label: String, extra: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(extra))

func visit(main: Node, key: String, at: Vector2) -> void:
	main.goto_map(key, at)
	for foe in get_tree().get_nodes_in_group("enemies"):
		foe.queue_free()
	await frames(16)

func run(main: Node) -> void:
	await frames(2)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", true)
	Game.set_setting("music", true)
	Game.set_setting("svol", 1)
	Game.set_setting("mvol", 1)
	main.start_world()
	await frames(5)
	main.quiet_until = main.clock + 100.0
	var crypt := Music.amb.get("crypt_cave") as AudioStreamPlayer
	var other := Music.amb.get("cave") as AudioStreamPlayer
	if not crypt or not other:
		check(false, "crypt_and_shared_stream_players_exist")
		get_tree().quit(1)
		return
	await visit(main, "dungeon", Vector2(220, 680))
	await frames(170)
	check(main.world.key == "dungeon" and Music._amb_want["crypt_cave"]
		and not Music._amb_want["cave"], "crypt_only_selects_original_recording")
	check(crypt.playing and crypt.bus == "Ambience" and absf(crypt.volume_db) < 0.1
		and crypt.stream is AudioStreamOggVorbis and crypt.stream.loop
		and absf(crypt.stream.get_length() - 94.30975) < 0.08, "original_loops_on_native_bus_at_unchanged_gain",
		crypt.stream.get_length())
	check(Music.playing == "dungeon" and Sfx.has_sound("door") and Sfx.has_sound("step_stone"),
		"score_door_and_stone_step_preserved")
	Game.set_setting("sound", false)
	await frames(142)
	check(not crypt.playing, "sound_off_fades_then_stops_new_loop")
	Game.set_setting("sound", true)
	await frames(165)
	check(crypt.playing and absf(crypt.volume_db) < 0.1, "sound_on_restores_new_loop")
	await visit(main, "forest", Vector2(220, 430))
	await frames(140)
	check(not Music._amb_want["crypt_cave"] and not crypt.playing, "loop_stops_on_exit_to_forest")
	await visit(main, "sanctum", Vector2(132, 450))
	await frames(150)
	check(main.world.key == "sanctum" and not Music._amb_want["crypt_cave"] and not crypt.playing
		and Music._amb_want["cave"] and other.playing and absf(other.stream.get_length() - 48.0) < 0.08,
		"other_cave_map_keeps_existing_48_second_loop", other.stream.get_length())
	await visit(main, "dungeon", Vector2(220, 680))
	await frames(140)
	check(crypt.playing and not other.playing, "reentry_restarts_only_the_crypt_loop")
	get_tree().quit(1 if failures else 0)
