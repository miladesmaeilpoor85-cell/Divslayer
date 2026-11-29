extends Node
## CI-only observer attached only to the disposable full-project copy.
## It is reachable by the privileged test harness, never by the player proxy.

func _mcp_state() -> Dictionary:
	var main := get_node_or_null("/root/Main")
	if main == null:
		return {"ready": false}

	var player = main.get("player")
	var world = main.get("world")
	if not is_instance_valid(player) or not is_instance_valid(world):
		return {"ready": false}

	var maximum := float(Game.max_hp())
	return {
		"ready": true,
		"class": str(Game.cls),
		"map": str(world.get("key")),
		"hp": float(Game.hp),
		"max_hp": maximum,
		"dead": bool(player.get("dead")),
	}
