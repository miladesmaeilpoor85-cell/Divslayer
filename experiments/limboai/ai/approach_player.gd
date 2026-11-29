@tool
extends BTAction
## Pursues the target until the enemy reaches its stopping distance.

@export var target_var: StringName = &"target"
@export_range(20.0, 400.0, 5.0) var speed: float = 145.0
@export_range(16.0, 180.0, 4.0) var stop_distance: float = 92.0

func _tick(delta: float) -> Status:
	var target := blackboard.get_var(target_var, null) as Node2D
	if not is_instance_valid(target) or not is_instance_valid(agent):
		return FAILURE
	var distance := agent.global_position.distance_to(target.global_position)
	if distance <= stop_distance:
		return SUCCESS
	agent.global_position = agent.global_position.move_toward(
		target.global_position,
		speed * maxf(delta, 0.0)
	)
	return RUNNING
