extends Node
## CI-only bootstrap. This file is copied into a disposable Divslayer clone by GitHub Actions.
## The model-facing player gateway never exposes this script, its file, or its internal setup calls.

func _ready() -> void:
	call_deferred("_boot_disposable_session")

func _boot_disposable_session() -> void:
	for _i in range(8):
		await get_tree().process_frame

	var hero_class := OS.get_environment("DIVSLAYER_AGENT_CLASS").to_lower()
	if hero_class not in ["warrior", "mage", "rogue", "paladin"]:
		push_error("DIVSLAYER_AGENT_CLASS is not an approved player class")
		return

	var stage := OS.get_environment("DIVSLAYER_AGENT_STAGE").to_lower()
	if stage not in ["forest", "village", "boss"]:
		push_error("DIVSLAYER_AGENT_STAGE is not an approved scenario")
		return

	var main := get_tree().root.get_node_or_null("Main")
	if main == null or not main.has_method("_on_start"):
		push_error("Could not locate Divslayer's main game controller")
		return

	# Scenario setup belongs to the runner, not the agent. From this point on
	# the agent receives only screenshots, sanitized visible observations and
	# bounded real keyboard events through the MCP player proxy.
	main.call("_on_start", hero_class, false)
	await get_tree().process_frame
	await get_tree().process_frame

	match stage:
		"forest":
			# Mage starts in the quiet eastern clearing, away from the first slime spawn.
			# Its low starting HP made the previous 70px spawn distance an immediate death.
			var forest_spawn := Vector2(1000, 700) if hero_class == "mage" else Vector2(230, 220)
			main.call("goto_map", "forest", forest_spawn)
		"village":
			pass
		"boss":
			Game.set_q(1, "active")
			Game.set_quest_step("q1", "boss_ready")
			main.call("goto_map", "dungeon", Vector2(715, 670))

	await get_tree().process_frame
	queue_free()
