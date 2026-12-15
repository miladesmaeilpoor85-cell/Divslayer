extends Node
## Exploratory no-API class scout against each existing story-boss map.
## Uses the bosses' normal map spawns and the progression levels/gear from bosstest.gd.
## This is a diagnostic survey, not a full-campaign acceptance test.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")
const BOSSES := [
	{"type": "boss", "map": "dungeon", "spawn": Vector2(850, 650), "level": 4, "weapon": 1, "armor": 0},
	{"type": "boss2", "map": "peaks", "spawn": Vector2(560, 120), "level": 7, "weapon": 2, "armor": 1},
	{"type": "matriarch", "map": "shadowfen", "spawn": Vector2(660, 120), "level": 9, "weapon": 3, "armor": 2},
	{"type": "arbiter", "map": "sanctum", "spawn": Vector2(600, 140), "level": 12, "weapon": 4, "armor": 2},
	{"type": "glaciertitan", "map": "frostvale", "spawn": Vector2(1138, 488), "level": 13, "weapon": 5, "armor": 4},
	{"type": "ancientwyrm", "map": "wyrmhollow", "spawn": Vector2(615, 825), "level": 15, "weapon": 6, "armor": 5},
	{"type": "zahhak", "map": "zahhakcave", "spawn": Vector2(570, 698), "level": 18, "weapon": 6, "armor": 5},
]
var hero_class := "warrior"
# The Paladin needs roughly 110–130 seconds for some story bosses. The Rogue
# Arbiter scout survived at 107/118 HP and left only 414/16505 boss HP after
# 150 seconds; allow a bounded 180-second attempt so the final ranged cooldown
# cycle can resolve without treating near-defeat as a policy failure.
const BOSS_TIME_LIMIT := 180.0

func _frames(count: int) -> void:
	for _i in range(count):
		await get_tree().physics_frame

func _clear_world_enemies(main: Node, keep: Node = null) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy == keep or enemy.world != main.world:
			continue
		enemy.remove_from_group("enemies")
		if enemy.is_in_group("bosses"):
			enemy.remove_from_group("bosses")
		enemy.queue_free()
	await _frames(2)

func _release_qa_audio_resources() -> void:
	# Mirror the proven Trial-matrix cleanup. Music's callback must stop before
	# its pooled arrays are cleared; all players release their stream references.
	Music.set_process(false)
	Music._exit_tree()
	for audio_player in Sfx.players:
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			Sfx.remove_child(audio_player)
			audio_player.queue_free()
	Sfx.players.clear()
	if is_instance_valid(Sfx.step_player):
		Sfx.step_player.stop()
		Sfx.step_player.stream = null
		Sfx.remove_child(Sfx.step_player)
		Sfx.step_player.queue_free()
	Sfx.step_player = null
	Sfx.files.clear()
	Sfx.streams.clear()
	for audio_player in Music.voices + Music.decks:
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			Music.remove_child(audio_player)
			audio_player.queue_free()
	for audio_player in Music.amb.values():
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			Music.remove_child(audio_player)
			audio_player.queue_free()
	Music.voices.clear()
	Music.decks.clear()
	Music.amb.clear()
	Music.notes.clear()
	Music.loops.clear()
	Music._tracks.clear()
	Music.amb_file.clear()

func _run_boss(main: Node, spec: Dictionary) -> Dictionary:
	var boss_type := str(spec.type)
	Game.new_game(hero_class)
	Game.testing = true
	Game.test_hp = -1.0
	Game.test_atk = -1.0
	Game.state["level"] = int(spec.level)
	Game.state["weapon"] = int(spec.weapon)
	Game.state["armor"] = int(spec.armor)
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	Game.v18()["seen"][boss_type] = true
	if boss_type == "zahhak":
		Game.Ch3.st()["banner"] = true

	main.player.revive()
	main.player.refresh_look()
	# Match the genuine story-boss arena setup used by tests/bosstest.gd.
	var player_feet: Vector2 = spec.spawn + Vector2(-187.0, 114.0)
	main.goto_map(str(spec.map), player_feet)
	await _frames(6)

	var boss: Node = null
	for candidate in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(candidate) and candidate.world == main.world and str(candidate.type) == boss_type:
			boss = candidate
			break
	if boss == null:
		return {
			"boss": boss_type, "map": str(spec.map), "class": hero_class,
			"level": int(spec.level), "finish_reason": "boss_not_found",
			"boss_defeated": false, "player_dead": bool(main.player.dead)
		}

	await _clear_world_enemies(main, boss)
	boss.engaged = false
	main._on_engage(boss)
	await _frames(2)

	var hero: Node = main.player
	hero.dead = false
	hero.atk_cd = 0.0
	hero.dodge_cd = 0.0
	hero.invuln = 0.0
	hero.dodge_iframes = 0.0
	hero.joy = Vector2.ZERO
	hero.hold_block = false
	hero.block_end()
	hero.stamina = Game.max_stamina()
	hero.damage_taken = 0.0
	hero.swings = 0
	hero.hits_landed = 0
	hero.rolls_n = 0
	hero.blocks = 0
	hero.parries = 0

	var agent: Node = Agent.new()
	agent.name = "OfflinePlayerAgent_" + boss_type
	hero.add_child(agent)
	agent.start(hero, BOSS_TIME_LIMIT, "story_" + boss_type)
	while agent.active:
		await get_tree().process_frame

	var result: Dictionary = agent.last_summary.duplicate(true)
	result["boss"] = boss_type
	result["level"] = int(spec.level)
	result["finish_reason"] = agent.finish_reason
	result["boss_defeated"] = agent.finish_reason == "boss_defeated"
	print("OFFLINE_AGENT_STORY_BOSS " + JSON.stringify(result))
	agent.queue_free()
	await get_tree().process_frame
	return result

func run(main: Node) -> void:
	await get_tree().process_frame
	var requested_class := OS.get_environment("DIVSLAYER_STORY_SCOUT_CLASS").strip_edges().to_lower()
	if requested_class.is_empty():
		requested_class = "warrior"
	if not ["warrior", "mage", "rogue", "paladin"].has(requested_class):
		push_error("Unsupported DIVSLAYER_STORY_SCOUT_CLASS: " + requested_class)
		get_tree().quit(2)
		return
	hero_class = requested_class
	Game.new_game(hero_class)
	Game.testing = true
	main.start_world()
	await _frames(6)

	# Prevent the normal death dialog from pausing the diagnostic sequence.
	# Dead runs are recorded and the next boss starts with a fresh hero profile.
	var reconnect_death: bool = main.player.died.is_connected(main._on_died)
	if reconnect_death:
		main.player.died.disconnect(main._on_died)

	var results: Array = []
	for spec in BOSSES:
		var result: Dictionary = await _run_boss(main, spec)
		results.append(result)
		if main.player.dead:
			main.player.revive()
		await _clear_world_enemies(main)
		Game.fight = {}
		get_tree().paused = false
		await _frames(2)

	if reconnect_death and not main.player.died.is_connected(main._on_died):
		main.player.died.connect(main._on_died)
	var defeated := 0
	for result in results:
		if bool(result.get("boss_defeated", false)):
			defeated += 1
	var report := {
		"schema_version": 1,
		"mode": "exploratory_story_boss_scout",
		"class": hero_class,
		"engine": Engine.get_version_info(),
		"bosses_tested": results.size(),
		"bosses_defeated": defeated,
		"all_defeated": defeated == results.size(),
		"results": results,
		"limitations": [
			"One controlled attempt per story boss for the selected class; the workflow runs separate scouts for Warrior, Mage, Rogue and Paladin.",
			"Uses structured Godot runtime state, not screenshot-based visual perception.",
			"Does not test map exploration, quest choices, shops, inventory progression, or full campaign completion."
		]
	}
	var workspace := OS.get_environment("GITHUB_WORKSPACE")
	if workspace != "":
		var output_dir := workspace.path_join("artifacts/offline-agent")
		DirAccess.make_dir_recursive_absolute(output_dir)
		var report_file := FileAccess.open(output_dir.path_join("story-boss-scout-%s.json" % hero_class), FileAccess.WRITE)
		if report_file != null:
			report_file.store_string(JSON.stringify(report, "\t"))
			report_file.close()
	print("OFFLINE_AGENT_STORY_BOSS_MATRIX " + JSON.stringify({
		"bosses_tested": report.bosses_tested,
		"bosses_defeated": report.bosses_defeated,
		"all_defeated": report.all_defeated,
		"results": results
	}))
	Game.testing = false
	get_tree().paused = false
	# Free the last live world/hero and HUD, then flush deferred deletions.
	if is_instance_valid(main.world):
		main.world.queue_free()
		main.world = null
	if is_instance_valid(main.hud):
		main.hud.queue_free()
		main.hud = null
	main.player = null
	await _frames(3)
	_release_qa_audio_resources()
	await _frames(3)
	get_tree().quit(0 if report.all_defeated else 1)
