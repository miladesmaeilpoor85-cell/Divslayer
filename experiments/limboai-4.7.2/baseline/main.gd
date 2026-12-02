extends Node

func _ready() -> void:
	print("LIMBOAI_BASELINE_OK godot=4.7.2")
	await get_tree().create_timer(20.0).timeout
	get_tree().quit(0)
