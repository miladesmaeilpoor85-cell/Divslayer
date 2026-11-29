extends SceneTree
## Headless integration smoke test for the pinned Dialogue Manager runtime and Divslayer adapter.

const Adapter = preload("res://dialogue_adapter.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, condition: bool, info: String = "") -> void:
	if condition:
		print("PASS " + label)
	else:
		var detail := "FAIL " + label
		if info != "":
			detail += " — " + info
		push_error(detail)
		failures.append(label)


func _run() -> void:
	Game.reset_for_test()
	var source := FileAccess.get_file_as_string("res://toll_prototype.dialogue")
	_check("prototype_dialogue_file_readable", not source.is_empty())
	if source.is_empty():
		quit(1)
		return

	var generated: Resource = DialogueManager.create_resource_from_text(source)
	var resource := generated as DialogueResource
	_check("dialogue_dsl_compiles", resource != null)
	if resource == null:
		quit(1)
		return

	var quest_state: Dictionary = Game.toll()
	var extra_states: Array = [{"quest": quest_state}]
	var intro: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, "start", extra_states
	)
	_check("opening_line_has_speaker", intro != null and intro.character == "Sindokht")
	_check("opening_line_has_static_id", intro != null and intro.static_id == "TOLL_INTRO")
	_check("opening_line_has_three_choices", intro != null and intro.responses.size() == 3)

	var options := Adapter.response_options(intro)
	_check("adapter_preserves_all_choices", options.size() == 3)
	_check("ledger_choice_starts_disabled", options.size() == 3 and not bool(options[1].get("ok", true)))
	_check(
		"disabled_choice_has_player_facing_note",
		options.size() == 3 and str(options[1].get("note", "")).find("دفتر حساب") >= 0
	)

	Game.lang = "fa"
	_check(
		"opening_line_uses_game_t_for_persian",
		Adapter.localized_line(intro) == "راهزن‌های اشکبوس صندوقچه‌ام را دزدیده‌اند. آن را از خارزار بازگردان."
	)
	_check("speaker_name_uses_game_t_for_persian", Adapter.localized_character("Sindokht") == "سیندخت")
	var fa_options := Adapter.response_options(intro)
	_check("choice_label_uses_game_t_for_persian", str(fa_options[0].get("label", "")) == "صندوقچه‌ات را پس می‌گیرم.")

	Game.lang = "en"
	var detail_response: DialogueResponse = intro.responses[2]
	var detail_line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, detail_response.next_id, extra_states
	)
	_check("details_branch_reaches_its_line", detail_line != null and detail_line.static_id == "TOLL_DETAIL")
	var loop_line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, detail_line.next_id, extra_states
	)
	_check("details_branch_returns_to_start", loop_line != null and loop_line.static_id == "TOLL_INTRO")

	quest_state["ledger"] = true
	var ledger_intro: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, "start", extra_states
	)
	_check(
		"ledger_condition_unlocks_response",
		ledger_intro != null and ledger_intro.responses.size() == 3 and ledger_intro.responses[1].is_allowed
	)

	Game.reset_for_test()
	quest_state = Game.toll()
	extra_states = [{"quest": quest_state}]
	intro = await DialogueManager.get_next_dialogue_line(resource, "start", extra_states)
	var accept_response: DialogueResponse = intro.responses[0]
	var accepted_line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, accept_response.next_id, extra_states
	)
	_check("accept_branch_persists_existing_quest_state", Game.toll().get("st", "") == "active")
	_check("accept_branch_uses_existing_save_hook", Game.save_count == 1)
	_check(
		"accept_branch_displays_follow_up_line",
		accepted_line != null and accepted_line.static_id == "TOLL_ACCEPTED"
	)
	var end_line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, accepted_line.next_id, extra_states
	)
	_check("accepted_branch_ends_cleanly", end_line == null)

	print("DIALOGUE_MANAGER_EXPERIMENT_JSON " + JSON.stringify({
		"failures": failures,
		"passed": 15 - failures.size(),
		"failed": failures.size()
	}))
	quit(1 if not failures.is_empty() else 0)
