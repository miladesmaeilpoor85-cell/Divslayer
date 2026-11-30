extends Node
## Four-class runtime matrix against the unmodified Anvil Warden in Trial.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")
const CLASSES := ["warrior", "mage", "rogue", "paladin"]

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _clear_trial_enemies(main: Node) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy.world == main.world:
			enemy.remove_from_group("enemies")
			if enemy.is_in_group("bosses"):
				enemy.remove_from_group("bosses")
			enemy.queue_free()
	await _frames(2)

func _release_qa_audio_resources() -> void:
	# Sfx and Music autoloads cache every recorded/synthesised stream and keep
	# pooled AudioStreamPlayers alive. This QA process exits immediately after
	# the matrix, so explicitly stop and release those references first.
	# Stop the autoload callback before clearing its pooled decks; otherwise
	# _process() can index the emptied array during the final teardown frames.
	Music.set_process(false)
	Music._exit_tree()
	for player in Sfx.players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
			Sfx.remove_child(player)
			player.queue_free()
	Sfx.players.clear()
	if is_instance_valid(Sfx.step_player):
		Sfx.step_player.stop()
		Sfx.step_player.stream = null
		Sfx.remove_child(Sfx.step_player)
		Sfx.step_player.queue_free()
	Sfx.step_player = null
	Sfx.files.clear()
	Sfx.streams.clear()
	for player in Music.voices + Music.decks:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
			Music.remove_child(player)
			player.queue_free()
	for player in Music.amb.values():
		if is_instance_valid(player):
			player.stop()
			player.stream = null
			Music.remove_child(player)
			player.queue_free()
	Music.voices.clear()
	Music.decks.clear()
	Music.amb.clear()
	Music.notes.clear()
	Music.loops.clear()
	Music._tracks.clear()
	Music.amb_file.clear()

func _run_class(main: Node, hero_class: String) -> Dictionary:
	Game.new_game(hero_class)
	Game.testing = true
	main.player.revive()
	main.player.refresh_look()
	main.goto_map("trial", Vector2(420.0, 520.0))
	await _frames(4)
	await _clear_trial_enemies(main)

	var boss: Node = main.world.spawn_enemy("anvilward", Vector2(560.0, 520.0))
	boss.engaged = true

	# Reset only QA telemetry/cooldowns between independent class attempts.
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
	agent.name = "OfflinePlayerAgent"
	hero.add_child(agent)
	agent.start(hero, 35.0, hero_class)

	while agent.active:
		await get_tree().process_frame

	var result: Dictionary = agent.last_summary.duplicate(true)
	result["finish_reason"] = agent.finish_reason
	print("OFFLINE_AGENT_CLASS_RESULT " + JSON.stringify(result))
	agent.queue_free()
	await get_tree().process_frame
	return result

func run(main: Node) -> void:
	await get_tree().process_frame
	Game.new_game("warrior")
	Game.testing = true
	main.start_world()
	await _frames(4)

	var results: Array = []
	var all_defeated := true
	for hero_class in CLASSES:
		var result: Dictionary = await _run_class(main, hero_class)
		results.append(result)
		if str(result.get("finish_reason", "")) != "boss_defeated":
			all_defeated = false

	print("OFFLINE_AGENT_CLASS_MATRIX " + JSON.stringify({"classes": results, "all_defeated": all_defeated}))
	# Release the final boss and its spawned adds before quitting so the runtime
	# teardown can flush queued nodes and expose any remaining resource leaks.
	await _clear_trial_enemies(main)
	Game.testing = false
	_release_qa_audio_resources()
	await _frames(3)
	get_tree().quit(0 if all_defeated else 1)
