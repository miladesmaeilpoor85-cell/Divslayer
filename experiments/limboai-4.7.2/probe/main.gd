extends Node2D

const ProbeTask = preload("res://probe_task.gd")

func _ready() -> void:
	var required_classes := [
		"BTPlayer",
		"BehaviorTree",
		"BTSequence",
		"BTAction",
		"Blackboard"
	]
	var missing: Array[String] = []
	for required_class in required_classes:
		if not ClassDB.class_exists(required_class):
			missing.append(required_class)
	if not missing.is_empty():
		push_error("LIMBOAI_PROBE_MISSING_CLASSES " + ",".join(missing))
		return

	var agent := Node2D.new()
	agent.name = "ProbeAgent"
	agent.set_meta("limboai_action_ran", false)
	add_child(agent)

	var tree := BehaviorTree.new()
	var root := BTSequence.new()
	root.add_child(ProbeTask.new())
	tree.set_root_task(root)

	var player := BTPlayer.new()
	player.name = "BTPlayer"
	player.agent_node = NodePath("..")
	player.set_scene_root_hint(self)
	player.update_mode = BTPlayer.MANUAL
	player.behavior_tree = tree
	agent.add_child(player)
	player.restart()
	player.update(0.016)

	if not bool(agent.get_meta("limboai_action_ran", false)):
		push_error("LIMBOAI_PROBE_TASK_DID_NOT_RUN")
		return

	print("LIMBOAI_PROBE_OK version=1.8.1 godot=4.7.2 action=executed")
	# Keep the Android app alive long enough for adb/logcat to observe the marker.
	await get_tree().create_timer(20.0).timeout
	get_tree().quit(0)
