extends Node
## Real Godot runtime smoke playtest. Uses the real player and an unmodified Anvil Warden.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run(main: Node) -> void:
	await get_tree().process_frame
	Game.new_game("warrior")
	Game.testing = true
	main.start_world()
	await _frames(4)
	main.goto_map("trial", Vector2(420.0, 520.0))
	await _frames(4)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy.world == main.world:
			enemy.remove_from_group("enemies")
			if enemy.is_in_group("bosses"):
				enemy.remove_from_group("bosses")
			enemy.queue_free()
	await _frames(2)

	var boss: Node = main.world.spawn_enemy("anvilward", Vector2(560.0, 520.0))
	boss.engaged = true
	var agent: Node = Agent.new()
	agent.name = "OfflinePlayerAgent"
	main.player.add_child(agent)
	agent.start(main.player, 15.0)
	var watchdog := get_tree().create_timer(25.0, true, false, true)
	watchdog.timeout.connect(func():
		if agent.active:
			agent._finish("runner_watchdog")
	)

	while agent.active:
		await get_tree().process_frame

	print("OFFLINE_AGENT_PLAYTEST_FINISHED " + agent.finish_reason)
	get_tree().quit(0 if agent.finish_reason in ["boss_defeated", "player_dead", "time_limit", "runner_watchdog"] else 1)
