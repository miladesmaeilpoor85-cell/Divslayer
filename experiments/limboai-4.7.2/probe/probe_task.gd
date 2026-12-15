@tool
extends BTAction
## Minimal GDScript custom task used by the LimboAI compatibility probe.

func _tick(_delta: float) -> Status:
	agent.set_meta("limboai_action_ran", true)
	return SUCCESS
