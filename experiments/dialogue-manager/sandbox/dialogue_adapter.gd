extends RefCounted
class_name DivslayerDialogueAdapter
## Bridges Dialogue Manager's line/response objects to scripts/dialogue.gd's existing API.
## It deliberately leaves rendering, portrait drawing, typewriter timing, pausing and RTL to the game UI.

signal completed

const PERSIAN_LINES := {
	"TOLL_INTRO": "راهزن‌های اشکبوس صندوقچه‌ام را دزدیده‌اند. آن را از خارزار بازگردان.",
	"TOLL_ACCEPT": "صندوقچه‌ات را پس می‌گیرم.",
	"TOLL_ACCEPTED": "اردوگاه در جنوب جنگل نجواگر است. می‌توانی بجنگی، معامله کنی یا بی‌صدا وارد شوی.",
	"TOLL_LEDGER": "دفتر حساب اشکبوس را پیدا کرده‌ام.",
	"TOLL_LEDGER_REPLY": "حساب‌های خودش نام بازرگانانی را آشکار می‌کند که قصد غارتشان را داشت.",
	"TOLL_DETAILS": "دربارهٔ اشکبوس بیشتر بگو.",
	"TOLL_DETAIL": "او خود را اشکبوسِ کشانی می‌نامد. مراقب جاده است، اما مراقب افراد خودش نیست."
}

const RESPONSE_NOTES := {
	"TOLL_LEDGER": {
		"en": "Find Ashkbus's ledger first.",
		"fa": "برای این گزینه باید دفتر حساب اشکبوس را پیدا کرده باشی."
	}
}

const PERSIAN_CHARACTERS := {
	"Sindokht": "سیندخت"
}

var _resource: DialogueResource
var _dialogue_ui: Node
var _portraits: Dictionary = {}


## Start the resource using the current game's quest dictionary as a read-only condition context.
## Mutations in the dialogue call the game's existing Game.toll_set() method to persist state.
func start(
	dialogue_resource: DialogueResource,
	dialogue_ui: Node,
	cue: String = "start",
	portraits: Dictionary = {}
) -> void:
	if dialogue_resource == null or not is_instance_valid(dialogue_ui):
		push_error("Dialogue adapter requires a resource and a valid dialogue UI.")
		return
	if not dialogue_ui.has_signal("finished") or not dialogue_ui.has_signal("chosen"):
		push_error("Dialogue UI does not expose the expected finished/chosen signals.")
		return

	_resource = dialogue_resource
	_dialogue_ui = dialogue_ui
	_portraits = portraits.duplicate()
	await _show_line(cue)


func _show_line(cue: String) -> void:
	if not is_instance_valid(_dialogue_ui):
		completed.emit()
		return

	var extra_game_states: Array = [{"quest": Game.toll()}]
	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		_resource,
		cue,
		extra_game_states
	)
	if line == null:
		completed.emit()
		return

	var speaker := localized_character(line.character)
	var portrait_sheet := str(_portraits.get(line.character, ""))

	if not line.responses.is_empty():
		_dialogue_ui.connect(
			"chosen",
			_on_choice_selected.bind(line),
			CONNECT_ONE_SHOT
		)
		_dialogue_ui.call(
			"choose",
			speaker,
			localized_line(line),
			response_options(line),
			portrait_sheet
		)
	else:
		_dialogue_ui.connect(
			"finished",
			_on_line_finished.bind(line.next_id),
			CONNECT_ONE_SHOT
		)
		_dialogue_ui.call(
			"open",
			speaker,
			[localized_line(line)],
			portrait_sheet
		)


func _on_line_finished(next_id: String) -> void:
	await _show_line(next_id)


func _on_choice_selected(index: int, source_line: DialogueLine) -> void:
	if index < 0 or index >= source_line.responses.size():
		return

	var response: DialogueResponse = source_line.responses[index]
	if not response.is_allowed:
		return

	await _show_line(response.next_id)


static func localized_line(line: DialogueLine) -> String:
	return Game.t(line.text, str(PERSIAN_LINES.get(line.static_id, "")))


static func localized_character(character: String) -> String:
	return Game.t(character, str(PERSIAN_CHARACTERS.get(character, "")))


## Convert a DialogueLine's responses into the current dialogue.gd option contract.
## Disallowed responses remain visible but disabled. Player-facing notes are keyed by stable response ID,
## because Dialogue Manager v4.2 exposes response tags but not response-note comments at runtime.
static func response_options(line: DialogueLine) -> Array:
	var options: Array = []
	for response: DialogueResponse in line.responses:
		var note := ""
		var note_data: Dictionary = RESPONSE_NOTES.get(response.static_id, {})
		if not note_data.is_empty():
			note = Game.t(str(note_data.get("en", "")), str(note_data.get("fa", "")))
		options.append({
			"label": Game.t(
				response.text,
				str(PERSIAN_LINES.get(response.static_id, ""))
			),
			"ok": response.is_allowed,
			"note": note
		})
	return options
