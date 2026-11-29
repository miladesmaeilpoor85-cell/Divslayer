extends SceneTree

var failures: Array[String] = []
var checks: Dictionary = {}
const DialogueAdapter = preload("res://experiments/dialogue-manager/dialogue_adapter.gd")

func _initialize() -> void:
	call_deferred("_run")

func check(label: String, condition: bool, detail = null) -> void:
	checks[label] = condition if detail == null else {"ok": condition, "detail": detail}
	if not condition:
		failures.append(label)
		printerr("FAIL " + label + ("" if detail == null else ": " + str(detail)))
	else:
		print("PASS " + label)

func _run() -> void:
	var manager_script = load("res://addons/dialogue_manager/dialogue_manager.gd")
	check("dialogue_manager_runtime_source_found", manager_script != null)
	if manager_script == null:
		_finish()
		return

	var manager: Node = manager_script.new()
	root.add_child(manager)
	await process_frame

	var source := FileAccess.get_file_as_string("res://experiments/dialogue-manager/thornwood_toll.dialogue")
	check("side_quest_script_read", not source.is_empty())
	var resource = manager.create_resource_from_text(source)
	check("dialogue_resource_compiled", resource != null and not resource.lines.is_empty())
	if resource == null:
		_finish()
		return

	Game.new_game("warrior")
	Game.lang = "en"
	Game.state["toll"] = {"st": "none", "how": "", "ledger": false, "truce": false, "fight_started": false}
	var offer = await manager.get_next_dialogue_line(resource, "start")
	check("none_state_selects_offer", offer != null and offer.character == "Sindokht")
	check("offer_has_three_choices", offer != null and offer.responses.size() == 3,
		offer.responses.size() if offer != null else -1)
	if offer == null or offer.responses.size() < 2:
		_finish()
		return

	var payload = DialogueAdapter.to_dialogue_payload(offer)
	check("adapter_preserves_portrait", payload.get("portrait", "") == "sindokht")
	check("adapter_preserves_english_text", payload.get("text", "").begins_with("A word before"))
	check("adapter_maps_response_text", payload.responses.size() == 3 and payload.responses[1].label == "I will recover your strongbox.")

	var accept_response: DialogueResponse = offer.responses[1]
	var accepted_line = await manager.get_next_dialogue_line(resource, accept_response.next_id)
	check("accept_mutation_updates_real_game_state", Game.toll_st() == "active", Game.toll_st())
	check("accept_branch_returns_dialogue", accepted_line != null and accepted_line.text.begins_with("Then go carefully"))

	var active_line = await manager.get_next_dialogue_line(resource, "start")
	check("active_state_selects_active_dialogue", active_line != null and active_line.text.begins_with("The strongbox is still"))
	check("ledger_choice_starts_disabled", active_line != null and active_line.responses.size() == 3
		and not active_line.responses[1].is_allowed)
	var disabled_payload = DialogueAdapter.to_dialogue_payload(active_line)
	check("adapter_keeps_disabled_choice", disabled_payload.responses.size() == 3
		and disabled_payload.responses[1].ok == false)

	Game.state["toll"]["ledger"] = true
	var ledger_line = await manager.get_next_dialogue_line(resource, "start")
	check("ledger_condition_unlocks_choice", ledger_line != null
		and ledger_line.responses.size() == 3 and ledger_line.responses[1].is_allowed)

	Game.lang = "fa"
	var fa_payload = DialogueAdapter.to_dialogue_payload(ledger_line)
	check("persian_speaker_and_line_translation",
		fa_payload.speaker == "سیندخت" and fa_payload.text.begins_with("صندوقچه هنوز"))
	check("persian_response_translation",
		fa_payload.responses.size() == 3 and fa_payload.responses[0].label == "دوباره بگو کجا باید بروم.")

	manager.queue_free()
	await process_frame
	_finish()

func _finish() -> void:
	print("DIALOGUE_MANAGER_EXPERIMENT_JSON " + JSON.stringify({"fails": failures, "checks": checks}))
	quit(1 if not failures.is_empty() else 0)
