extends Node
## Disposable full-project test of the adapter against the actual Game autoload and scripts/dialogue.gd.
## Choice signals are invoked directly for deterministic adapter/UI integration coverage.
## This does not claim physical touch or Android device validation.

var results: Dictionary = {}
var failures: Array[String] = []
var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func touch_at(position: Vector2) -> void:
	# Inject the same screen-touch event class delivered by mobile input.
	# This is a virtual viewport event, not a physical Android-device test.
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await frames(2)


func select_button(button: Button, dialogue: Control) -> void:
	dialogue._block_until = 0
	var rect := button.get_global_rect()
	check("choice_button_has_nonzero_hit_area", rect.size.x > 0.0 and rect.size.y >= 40.0, rect)
	# Exercise the actual viewport -> Control._gui_input -> Button.pressed path.
	await touch_at(rect.get_center())
	await frames(6)


func advance_dialogue_line(dialogue: Control) -> void:
	# Use the same public UI methods used by the existing deterministic story test harness.
	dialogue._block_until = 0
	dialogue.skip_typing()
	dialogue.advance()
	await frames(8)


func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		failures.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	await frames(1)

	Game.new_game("warrior")
	Game.lang = "fa"
	main.start_world()
	await frames(5)

	check("real_game_hud_created", main.hud != null and main.hud.dialogue != null)
	if main.hud == null or main.hud.dialogue == null:
		_finish()
		return

	var manager = Engine.get_singleton("DialogueManager")
	check("dialogue_manager_loaded_into_disposable_full_game", manager != null)
	if manager == null:
		_finish()
		return

	var source := FileAccess.get_file_as_string("res://experiments/dialogue-manager/sandbox/toll_prototype.dialogue")
	check("prototype_dsl_loaded_from_experiment", not source.is_empty())
	if source.is_empty():
		_finish()
		return

	var resource = manager.create_resource_from_text(source)
	check("prototype_dsl_compiles_in_full_game_context", resource != null)
	if resource == null:
		_finish()
		return

	Game.toll_set("none")
	var adapter_script = load("res://experiments/dialogue-manager/sandbox/dialogue_adapter.gd")
	check("adapter_script_loads_in_full_project", adapter_script != null)
	if adapter_script == null:
		_finish()
		return

	var dialogue = main.hud.dialogue
	var adapter = adapter_script.new()
	var adapter_done := [false]
	adapter.completed.connect(func(): adapter_done[0] = true, CONNECT_ONE_SHOT)
	await adapter.start(resource, dialogue, "start", {"Sindokht": "merchant"})
	await frames(4)

	check("adapter_opens_real_dialogue_control", dialogue.visible and dialogue.choosing())
	check("persian_speaker_label", dialogue.name_l.text == "سیندخت", dialogue.name_l.text)
	check("persian_dialogue_text", dialogue.text_l.text.find("راهزن‌های اشکبوس") >= 0, dialogue.text_l.text)
	check("dialogue_panel_uses_rtl", dialogue.panel.layout_direction == Control.LAYOUT_DIRECTION_RTL)
	check("dialogue_text_uses_rtl", dialogue.text_l.text_direction == Control.TEXT_DIRECTION_RTL)
	check("portrait_sheet_is_sindokht", dialogue.look == "merchant" and dialogue.portrait.sheet == "merchant")
	check("painted_portrait_loaded", dialogue.portrait.visible and dialogue.portrait._tex != null)
	check("portrait_faces_toward_persian_text", dialogue.portrait.mirror)
	check("choice_panel_uses_rtl", dialogue._choice_box.layout_direction == Control.LAYOUT_DIRECTION_RTL)

	var buttons: Array = dialogue._choice_box.get_children()
	check("three_real_choice_buttons", buttons.size() == 3, buttons.size())
	if buttons.size() != 3:
		_finish()
		return
	check("first_choice_enabled", not (buttons[0] as Button).disabled)
	check("ledger_choice_disabled_without_ledger", (buttons[1] as Button).disabled)
	check("disabled_choice_explains_requirement", (buttons[1] as Button).text.find("دفتر حساب") >= 0, (buttons[1] as Button).text)
	check("details_choice_enabled", not (buttons[2] as Button).disabled)
	check("dialogue_pauses_game", get_tree().paused)

	await select_button(buttons[0] as Button, dialogue)
	check("selected_choice_updates_real_quest_state", Game.toll_st() == "active", Game.toll())
	check("follow_up_uses_real_dialogue_control", dialogue.visible and not dialogue.choosing())
	check("follow_up_is_persian", dialogue.text_l.text.find("اردوگاه در جنوب جنگل نجواگر") >= 0, dialogue.text_l.text)
	check("game_remains_paused_during_follow_up", get_tree().paused)

	# Verify the existing save schema without touching the player's real user://save.json.
	var test_save_path := "user://dialogue-manager-toll-test.json"
	var save_document := {
		"v": 2,
		"cls": Game.cls,
		"state": Game.state.duplicate(true),
		"hp": Game.hp,
		"mp": Game.mp
	}
	var saved_ok := Game.write_safe(test_save_path, JSON.stringify(save_document))
	var saved = Game.read_game_save(test_save_path) if saved_ok else null
	var saved_state: Dictionary = saved.get("state", {}) if typeof(saved) == TYPE_DICTIONARY else {}
	var saved_toll: Dictionary = saved_state.get("toll", {})
	check("quest_state_serializes_with_existing_save_schema", saved_ok)
	check("quest_acceptance_survives_save_round_trip", saved_toll.get("st", "") == "active", saved_toll)
	for suffix in ["", ".tmp", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path + suffix))

	await advance_dialogue_line(dialogue)
	check("first_adapter_reaches_dialogue_end", adapter_done[0])
	check("dialogue_closes_and_unpauses", not dialogue.visible and not get_tree().paused)
	check("quest_state_remains_active_after_dialogue_end", Game.toll_st() == "active")

	# Changing the real quest ledger flag must enable the conditional Dialogue Manager response.
	Game.toll()["ledger"] = true
	var ledger_adapter = adapter_script.new()
	var ledger_done := [false]
	ledger_adapter.completed.connect(func(): ledger_done[0] = true, CONNECT_ONE_SHOT)
	await ledger_adapter.start(resource, dialogue, "start", {"Sindokht": "merchant"})
	await frames(4)
	var ledger_buttons: Array = dialogue._choice_box.get_children()
	check("ledger_choice_enabled_after_real_game_state_change", ledger_buttons.size() == 3 and not (ledger_buttons[1] as Button).disabled)
	if ledger_buttons.size() == 3 and not (ledger_buttons[1] as Button).disabled:
		await select_button(ledger_buttons[1] as Button, dialogue)
		check("ledger_branch_uses_real_dialogue_control", dialogue.visible and not dialogue.choosing())
		check("ledger_branch_is_persian", dialogue.text_l.text.find("حساب‌های خودش نام بازرگانانی") >= 0, dialogue.text_l.text)
		await advance_dialogue_line(dialogue)
		check("ledger_branch_completes", ledger_done[0])
	else:
		check("ledger_branch_completes", false, "Conditional response was not enabled")

	# The details response must follow its branch and return to the start cue.
	var details_adapter = adapter_script.new()
	var details_done := [false]
	details_adapter.completed.connect(func(): details_done[0] = true, CONNECT_ONE_SHOT)
	await details_adapter.start(resource, dialogue, "start", {"Sindokht": "merchant"})
	await frames(4)
	var details_buttons: Array = dialogue._choice_box.get_children()
	check("details_branch_choice_exists", details_buttons.size() == 3)
	if details_buttons.size() == 3:
		await select_button(details_buttons[2] as Button, dialogue)
		check("details_branch_uses_persian_text", dialogue.visible and dialogue.text_l.text.find("او خود را اشکبوسِ کشانی می‌نامد") >= 0, dialogue.text_l.text)
		await advance_dialogue_line(dialogue)
		check("details_branch_returns_to_start_choices", dialogue.visible and dialogue.choosing())
		check("details_loop_does_not_complete_early", not details_done[0])
	else:
		check("details_branch_returns_to_start_choices", false, "Opening choices were not rendered")

	dialogue.visible = false
	get_tree().paused = false
	_finish()


func _finish() -> void:
	printerr("DIALOGUE_MANAGER_FULL_GAME_UI_JSON " + JSON.stringify({
		"passed": results.size() - failures.size(),
		"failed": failures.size(),
		"failures": failures,
		"results": results,
		"virtual_screen_touch_input_verified": true,
		"physical_touch_verified": false
	}))
	get_tree().paused = false
	get_tree().quit(1 if not failures.is_empty() else 0)
