extends Node
## Disposable full-project test of the adapter against the actual Game autoload and scripts/dialogue.gd.
## The workflow stages Dialogue Manager temporarily; no production project settings are committed.

var results: Dictionary = {}
var failures: Array[String] = []
var _adapter_done := false
var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		failures.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func _on_adapter_completed() -> void:
	_adapter_done = true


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

	var adapter = adapter_script.new()
	adapter.completed.connect(_on_adapter_completed, CONNECT_ONE_SHOT)
	await adapter.start(resource, main.hud.dialogue, "start", {"Sindokht": "merchant"})
	await frames(4)

	var dialogue = main.hud.dialogue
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
	check("ledger_choice_disabled", (buttons[1] as Button).disabled)
	check("disabled_choice_explains_requirement", (buttons[1] as Button).text.find("دفتر حساب") >= 0, (buttons[1] as Button).text)
	check("dialogue_pauses_game", get_tree().paused)

	# Trigger the same Button.pressed signal used by touch/mouse input.
	# This validates the actual UI signal connection, but not a physical touchscreen event.
	dialogue._block_until = 0
	(buttons[0] as Button).pressed.emit()
	await frames(8)

	check("selected_choice_updates_real_quest_state", Game.toll_st() == "active", Game.toll())
	check("follow_up_uses_real_dialogue_control", dialogue.visible and not dialogue.choosing())
	check("follow_up_is_persian", dialogue.text_l.text.find("اردوگاه در جنوب جنگل نجواگر") >= 0, dialogue.text_l.text)
	check("game_remains_paused_during_follow_up", get_tree().paused)

	# Advance the final line through the same public UI method used by the game.
	dialogue._block_until = 0
	dialogue.skip_typing()
	dialogue.advance()
	await frames(8)

	check("adapter_reaches_dialogue_end", _adapter_done)
	check("dialogue_closes_and_unpauses", not dialogue.visible and not get_tree().paused)
	check("quest_state_remains_saved_in_game_session", Game.toll_st() == "active")
	_finish()


func _finish() -> void:
	printerr("DIALOGUE_MANAGER_FULL_GAME_UI_JSON " + JSON.stringify({
		"passed": results.size() - failures.size(),
		"failed": failures.size(),
		"failures": failures,
		"results": results,
	}))
	get_tree().paused = false
	get_tree().quit(1 if not failures.is_empty() else 0)
