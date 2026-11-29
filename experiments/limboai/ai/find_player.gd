@tool
extends BTAction
## Stores the first player-group node in the blackboard.

@export var group_name: StringName = &"player"
@export var target_var: StringName = &"target"

func _tick(_delta: float) -> Status:
	var target := agent.get_tree().get_first_node_in_group(group_name) as Node2D
	if not is_instance_valid(target):
		return FAILURE
	blackboard.set_var(target_var, target)
	return SUCCESS
