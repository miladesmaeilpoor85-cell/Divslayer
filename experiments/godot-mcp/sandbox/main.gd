extends Node2D

var probe_hits: int = 0


func _ready() -> void:
	add_to_group("mcp_watch")
	if not InputMap.has_action("mcp_probe"):
		InputMap.add_action("mcp_probe")


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("mcp_probe"):
		probe_hits += 1


func _mcp_state() -> Dictionary:
	return {
		"probe_hits": probe_hits,
		"position": global_position,
		"scene": "godot-mcp-isolated-sandbox",
	}
