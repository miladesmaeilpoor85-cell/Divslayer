extends Node
## Bounded first-campaign playtest using the actual quest target, compass exits,
## NPC interaction handlers, and dialogue flow. Navigation is opt-in and does
## not alter production combat, quest state, or character progression rules.

const Agent = preload("res://experiments/offline-agent/godot/offline_agent.gd")
const HERO_CLASS := "warrior"
const CAMPAIGN_LIMIT_SECONDS := 240.0

func _frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame

func _sorted_keys(value: Variant) -> Array:
	if not value is Dictionary:
		return []
	var keys: Array = value.keys()
	keys.sort()
	return keys

func _clear_world_enemies(main: Node) -> void:
	if main == null or main.world == null:
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.world != main.world:
			continue
		enemy.remove_from_group("enemies")
		if enemy.is_in_group("bosses"):
			enemy.remove_from_group("bosses")
		enemy.queue_free()
	await _frames(3)

func _release_qa_audio_resources() -> void:
	# Stop callbacks before clearing pooled arrays; mirrors the proven Trial QA teardown.
	Music.set_process(false)
	Music._exit_tree()
	for audio_player in Sfx.players:
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			Sfx.remove_child(audio_player)
			audio_player.queue_free()
	Sfx.players.clear()
	if is_instance_valid(Sfx.step_player):
		Sfx.step_player.stop()
		Sfx.step_player.stream = null
		Sfx.remove_child(Sfx.step_player)
		Sfx.step_player.queue_free()
	Sfx.step_player = null
	Sfx.files.clear()
	Sfx.streams.clear()
	for audio_player in Music.voices + Music.decks:
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			Music.remove_child(audio_player)
			audio_player.queue_free()
	for audio_player in Music.amb.values():
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
			Music.remove_child(audio_player)
			audio_player.queue_free()
	Music.voices.clear()
	Music.decks.clear()
	Music.amb.clear()
	Music.notes.clear()
	Music.loops.clear()
	Music._tracks.clear()
	Music.amb_file.clear()

func run(main: Node) -> void:
	await get_tree().process_frame
	Game.new_game(HERO_CLASS)
	Game.testing = true
	Game.test_hp = -1.0
	Game.test_atk = -1.0
	main.start_world()
	await _frames(6)

	var hero: Node = main.player
	var reconnect_death: bool = hero.died.is_connected(main._on_died)
	if reconnect_death:
		hero.died.disconnect(main._on_died)

	var agent: Node = Agent.new()
	agent.name = "OfflineCampaignPlayerAgent"
	hero.add_child(agent)
	agent.start(hero, CAMPAIGN_LIMIT_SECONDS, "campaign/campaign-chapter1", true, true)
	while agent.active:
		await get_tree().process_frame

	# Preserve the actual boss-fight result, then run a second, bounded session
	# that returns to Zal, receives the q1 reward, and accepts q2. A new agent
	# instance prevents the first boss-seen flag from terminating the turn-in.
	var boss_phase_summary: Dictionary = agent.last_summary.duplicate(true)
	var boss_phase_trace := str(agent.session_dir).path_join("events.jsonl")
	var boss_phase_elapsed := float(agent.elapsed)
	var turnin_gold_before := int(Game.state.get("gold", 0))
	var turnin_attempted := false
	var turnin_success := false
	var turnin_trace := ""
	if str(boss_phase_summary.get("finish_reason", "")) == "boss_defeated" and Game.q(1) == "complete" and not hero.dead:
		turnin_attempted = true
		agent.queue_free()
		await _frames(3)
		agent = Agent.new()
		agent.name = "OfflineCampaignTurnInAgent"
		hero.add_child(agent)
		agent.start(hero, 120.0, "campaign/campaign-chapter1-turnin", true)
		while agent.active:
			if Game.q(1) == "done" and Game.q(2) == "active" and not get_tree().paused and not main.hud.dialogue.visible:
				agent._finish("quest_turnin_q2_started")
				break
			await get_tree().process_frame
		turnin_trace = str(agent.session_dir).path_join("events.jsonl")
		turnin_success = (
			Game.q(1) == "done"
			and Game.q(2) == "active"
			and not get_tree().paused
			and not main.hud.dialogue.visible
			and int(Game.state.get("gold", 0)) >= turnin_gold_before + 100
			and not hero.dead
		)

	if reconnect_death and is_instance_valid(hero) and not hero.died.is_connected(main._on_died):
		hero.died.connect(main._on_died)
	var state: Dictionary = Game.state
	var trace_path := turnin_trace if turnin_attempted else boss_phase_trace
	var trace_paths: Array[String] = [boss_phase_trace]
	if turnin_attempted and turnin_trace != boss_phase_trace:
		trace_paths.append(turnin_trace)
	var action_counts: Dictionary = {}
	var reason_counts: Dictionary = {}
	var map_sequence: Array = []
	var last_decisions: Array = []
	var decision_count := 0
	for session_trace in trace_paths:
		if not FileAccess.file_exists(session_trace):
			continue
		for line in FileAccess.get_file_as_string(session_trace).split("\n", false):
			var event: Variant = JSON.parse_string(line)
			if not event is Dictionary or str(event.get("event", "")) != "decision":
				continue
			decision_count += 1
			var action: Dictionary = event.get("action", {})
			var action_type := str(action.get("type", "none"))
			var reason := str(action.get("reason", ""))
			action_counts[action_type] = int(action_counts.get(action_type, 0)) + 1
			reason_counts[reason] = int(reason_counts.get(reason, 0)) + 1
			var observation: Dictionary = event.get("observation", {})
			var nav: Dictionary = observation.get("navigation", {})
			var map_name := str(nav.get("current_map", ""))
			if map_name != "" and (map_sequence.is_empty() or map_sequence[-1] != map_name):
				map_sequence.append(map_name)
			last_decisions.append({
				"t": float(event.get("t", 0.0)),
				"map": map_name,
				"player": event.get("result", {}).get("player_position", []),
				"target_map": str(nav.get("target_map", "")),
				"target_kind": str(nav.get("target_kind", "")),
				"target": [float(nav.get("target_x", 0.0)), float(nav.get("target_y", 0.0))],
				"waypoint": [float(nav.get("waypoint_x", 0.0)), float(nav.get("waypoint_y", 0.0))],
				"action": action_type,
				"reason": reason
			})
			if last_decisions.size() > 30:
				last_decisions.pop_front()
	var target: Dictionary = Game.quest_target()
	var target_report := {}
	if not target.is_empty():
		var target_pos: Vector2 = target.get("pos", Vector2.ZERO)
		target_report = {
			"map": str(target.get("map", "")),
			"kind": str(target.get("kind", "")),
			"x": target_pos.x,
			"y": target_pos.y
		}
	var report := {
		"schema_version": 1,
		"mode": "bounded_quest_aware_campaign_playtest",
		"class": HERO_CLASS,
		"engine": Engine.get_version_info(),
		"finish_reason": agent.finish_reason,
		"boss_phase_finish_reason": str(boss_phase_summary.get("finish_reason", "")),
		"elapsed_seconds": boss_phase_elapsed + float(agent.elapsed),
		"player_dead": bool(hero.dead),
		"player_hp": float(Game.hp),
		"player_max_hp": float(Game.max_hp()),
		"level": Game.lvl(),
		"weapon_tier": int(state.get("weapon", 0)),
		"armor_tier": int(state.get("armor", 0)),
		"gold": int(state.get("gold", 0)),
		"potions": int(state.get("potions", 0)),
		"visited_maps": _sorted_keys(state.get("visited", {})),
		"defeated_bosses": _sorted_keys(state.get("defeated", {})),
		"q1_state": Game.q(1),
		"q1_step": Game.quest_step("q1"),
		"q2_state": Game.q(2),
		"q2_step": Game.quest_step("q2"),
		"q3_state": Game.q(3),
		"q3_step": Game.quest_step("q3"),
		"tutorial_step": Game.Tut.step(),
		"tutorial_active": Game.Tut.active(),
		"chapter2_step": Game.Ch2.step(),
		"chapter3_step": Game.Ch3.step(),
		"chapter4_step": Game.Ch4.step(),
		"objective": Game.objective(),
		"next_target": target_report,
		"agent_summary": agent.last_summary.duplicate(true),
		"boss_phase_summary": boss_phase_summary,
		"turnin_attempted": turnin_attempted,
		"turnin_success": turnin_success,
		"turnin_gold_gain": int(Game.state.get("gold", 0)) - turnin_gold_before,
		"campaign_success": str(boss_phase_summary.get("finish_reason", "")) == "boss_defeated" and turnin_success,
		"boss_phase_trace": boss_phase_trace,
		"turnin_trace": turnin_trace,
		"trace_paths": trace_paths,
		"decision_count": decision_count,
		"action_counts": action_counts,
		"reason_counts": reason_counts,
		"map_sequence": map_sequence,
		"last_decisions": last_decisions,
		"trace_path": trace_path,
		"limitations": [
			"Bounded Chapter I playtest: Arzhang defeat, Zal turn-in, and q2 activation; not full-campaign completion.",
			"Uses structured Godot runtime state, not screenshot-based visual perception.",
			"QA A* uses a coarse 32px collision grid and authored static walls/exits; dynamic obstacle recovery needs further testing.",
			"One Warrior campaign journey only; other classes, side quests, and optional content require separate journeys."
		]
	}
	var workspace := OS.get_environment("GITHUB_WORKSPACE")
	if workspace != "":
		var output_dir := workspace.path_join("artifacts/offline-agent/campaign")
		DirAccess.make_dir_recursive_absolute(output_dir)
		var output := FileAccess.open(output_dir.path_join("campaign-summary.json"), FileAccess.WRITE)
		if output != null:
			output.store_string(JSON.stringify(report, "\t"))
			output.close()
	print("OFFLINE_AGENT_CAMPAIGN_RESULT " + JSON.stringify(report))

	Game.testing = false
	get_tree().paused = false
	await _clear_world_enemies(main)
	if is_instance_valid(agent):
		agent.queue_free()
	if is_instance_valid(main.world):
		main.world.exits_armed = false
		main.world.queue_free()
		main.world = null
	if is_instance_valid(main.hud):
		main.hud.queue_free()
		main.hud = null
	if is_instance_valid(hero):
		hero.queue_free()
	main.player = null
	await _frames(3)
	_release_qa_audio_resources()
	await _frames(3)
	get_tree().quit(0 if bool(report.get("campaign_success", false)) else 1)
