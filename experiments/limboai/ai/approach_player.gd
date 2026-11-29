extends Node2D
## Method invoked by the built-in LimboAI BTCallMethod task on each BT tick.

@export var speed: float = 145.0
@export var stop_distance: float = 92.0

func approach_player(delta: float) -> void:
	var target: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(target):
		return
	var distance: float = global_position.distance_to(target.global_position)
	if distance > stop_distance:
		global_position = global_position.move_toward(
			target.global_position,
			speed * maxf(delta, 0.0)
		)
