extends Node
## Disposable-only MCP visual smoke test: live player and unmodified Anvilward.
## This scene is never used by the normal game entry point.

const MainScript = preload("res://scripts/main.gd")

func _ready() -> void:
	call_deferred("_start_combat_scene")

func _frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame

func _start_combat_scene() -> void:
	var main := Node.new()
	main.name = "Main"
	main.set_script(MainScript)
	add_child(main)
	await _frames(2)

	Game.testing = true
	main.call("_on_start", "warrior", false)
	await _frames(2)
	main.call("goto_map", "trial", Vector2(420.0, 520.0))
	await _frames(4)

	var world: Node = main.get("world")
	if world == null or not is_instance_valid(world):
		push_error("MCP_COMBAT_SCENE_FAILED: main world did not start")
		return

	var trial: Node = world.get("trial")
	if trial != null:
		trial.set("active", false)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy.get("world") == world:
			enemy.remove_from_group("enemies")
			if enemy.is_in_group("bosses"):
				enemy.remove_from_group("bosses")
			enemy.queue_free()
	await _frames(2)

	var player_node: Node2D = main.get("player") as Node2D
	if player_node == null or not is_instance_valid(player_node):
		push_error("MCP_COMBAT_SCENE_FAILED: live player did not start")
		return
	# Start from a fresh hero baseline and give the unmodified boss visible approach space.
	Game.hp = Game.max_hp()
	Game.mp = Game.max_mp()
	var boss: Node2D = world.call("spawn_enemy", "anvilward", Vector2(610.0, 520.0)) as Node2D
	if boss == null or not is_instance_valid(boss):
		push_error("MCP_COMBAT_SCENE_FAILED: Anvilward did not spawn")
		return
	boss.name = "QA_Anvilward"
	boss.set("engaged", true)
	main.call("_on_engage", boss)
	print("MCP_COMBAT_SCENE_READY " + JSON.stringify({
		"map": world.get("key"),
		"player_class": Game.cls,
		"player_position": [player_node.global_position.x, player_node.global_position.y],
		"boss": boss.get("type"),
		"boss_position": [boss.global_position.x, boss.global_position.y],
		"boss_hp": boss.get("hp"),
		"boss_max_hp": boss.get("max_hp")
	}))
	# Give the bounded input smoke test a brief readable opening; no combat values change.
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(boss):
		boss.set("engaged", true)
		print("MCP_COMBAT_SCENE_ENGAGED Anvilward")
