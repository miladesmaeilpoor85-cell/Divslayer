extends Node
## Runs the isolated Dialogue Manager and Divslayer adapter checks as the sandbox main scene.
## Using a project scene (rather than --script) ensures project autoloads are actually initialized.

const Adapter = preload("res://dialogue_adapter.gd")

var failures: Array[String] = []
var passed_count: int = 0


class MockDialogueUI extends Node:
	signal finished
	signal chosen(index: int)

	var last_method: String = ""
	var last_speaker: String = ""
	var last_lines: Array = []
	var last_options: Array = []
	var last_portrait: String = ""

	func open(who: String, lines: Array, portrait := "") -> void:
		last_method = "open"
		last_speaker = who
		last_lines = lines.duplicate()
		last_portrait = portrait

	func choose(who: String, text: String, options: Array, portrait := "") -> void:
		last_method = "choose"
		last_speaker = who
		last_lines = [text]
		last_options = options.duplicate(true)
		last_portrait = portrait


func _ready() -> void:
	call_deferred("_run")


func _check(label: String, condition: bool, info: String = "") -> void:
	if condition:
		passed_count += 1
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
		get_tree().quit(1)
		return

	var generated: Resource = DialogueManager.create_resource_from_text(source)
	var resource := generated as DialogueResource
	_check("dialogue_dsl_compiles", resource != null)
	if resource == null:
		get_tree().quit(1)
		return

	var quest_state: Dictionary = Game.toll()
	var extra_states: Array = [{"quest": quest_state}]
	var intro: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, "start", extra_states
	)
	_check("opening_line_has_speaker", intro != null and intro.character == "Sindokht")
	_check("opening_line_has_static_id", intro != null and intro.static_id == "TOLL_INTRO")
	_check("opening_line_has_three_choices", intro != null and intro.responses.size() == 3)

	var options: Array = Adapter.response_options(intro)
	_check("adapter_preserves_all_choices", options.size() == 3)
	_check("ledger_choice_starts_disabled", options.size() == 3 and not bool(options[1].get("ok", true)))
	_check(
		"disabled_choice_has_player_facing_note",
		options.size() == 3 and str(options[1].get("note", "")).find("ledger") >= 0
	)

	Game.lang = "fa"
	_check(
		"opening_line_uses_game_t_for_persian",
		Adapter.localized_line(intro) == "راهزن‌های اشکبوس صندوقچه‌ام را دزدیده‌اند. آن را از خارزار بازگردان."
	)
	_check("speaker_name_uses_game_t_for_persian", Adapter.localized_character("Sindokht") == "سیندخت")
	var fa_options: Array = Adapter.response_options(intro)
	_check("choice_label_uses_game_t_for_persian", str(fa_options[0].get("label", "")) == "صندوقچه‌ات را پس می‌گیرم.")
	_check(
		"disabled_choice_note_uses_game_t_for_persian",
		fa_options.size() == 3 and str(fa_options[1].get("note", "")).find("دفتر حساب") >= 0
	)

	Game.lang = "en"
	var detail_response: DialogueResponse = intro.responses[2]
	var detail_line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, detail_response.next_id, extra_states
	)
	_check("details_branch_reaches_its_line", detail_line != null and detail_line.static_id == "TOLL_DETAIL")
	if detail_line != null:
		var loop_line: DialogueLine = await DialogueManager.get_next_dialogue_line(
			resource, detail_line.next_id, extra_states
		)
		_check("details_branch_returns_to_start", loop_line != null and loop_line.static_id == "TOLL_INTRO")
	else:
		_check("details_branch_returns_to_start", false, "details branch returned no line")

	quest_state["ledger"] = true
	var ledger_intro: DialogueLine = await DialogueManager.get_next_dialogue_line(
		resource, "start", extra_states
	)
	_check(
		"ledger_condition_unlocks_response",
		ledger_intro != null and ledger_intro.responses.size() == 3 and ledger_intro.responses[1].is_allowed
	)

	# Exercise the real adapter's signal wiring against a minimal stand-in for dialogue.gd.
	Game.reset_for_test()
	quest_state = Game.toll()
	var ui := MockDialogueUI.new()
	get_tree().root.add_child(ui)
	var adapter = Adapter.new()
	await adapter.start(resource, ui, "start", {"Sindokht": "merchant"})
	_check("adapter_opens_existing_choice_ui", ui.last_method == "choose")
	_check("adapter_preserves_portrait_argument", ui.last_portrait == "merchant")
	_check("adapter_supplies_all_three_choice_options", ui.last_options.size() == 3)
	ui.chosen.emit(0)
	for i in 5:
		await get_tree().process_frame
	_check("selected_response_mutates_existing_quest_state", Game.toll().get("st", "") == "active")
	_check("selected_response_uses_existing_save_hook", Game.save_count == 1)
	_check(
		"adapter_returns_to_existing_line_ui",
		ui.last_method == "open" and not ui.last_lines.is_empty()
	)
	if ui.last_method == "open" and not ui.last_lines.is_empty():
		_check(
			"adapter_displays_expected_follow_up",
			str(ui.last_lines[0]).find("The camp lies south") >= 0
		)
	else:
		_check("adapter_displays_expected_follow_up", false, "no follow-up line reached the mock UI")

	print("DIALOGUE_MANAGER_EXPERIMENT_JSON " + JSON.stringify({
		"passed": passed_count,
		"failed": failures.size(),
		"failures": failures
	}))
	get_tree().quit(1 if not failures.is_empty() else 0)
