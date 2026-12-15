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
	"TOLL_DETAIL": "او خود را اشکبوسِ کشانی می‌نامد. مراقب جاده است، اما مراقب افراد خودش نیست.",
	"TOLL_PARLEY_PROMPT": "راه خروج ساده است: دویست سکه بده و صندوقچه را با خودت ببر.",
	"TOLL_PARLEY_PAY": "باج را بپرداز (۲۰۰ سکه)",
	"TOLL_PARLEY_FAME": "از سرداب برایش بگو",
	"TOLL_PARLEY_OATH": "رحم پیشنهاد کن، با سوگند به اخگر",
	"TOLL_PARLEY_HAND": "نشان دست خاکستر را نشان بده",
	"TOLL_PARLEY_DRAGON": "اژدهایی از شعله احضار کن (۶ مانا)",
	"TOLL_PARLEY_LEDGER": "دفتر حساب اشکبوس را پیش رویش بگذار",
	"TOLL_PARLEY_FIGHT": "با راهزن‌ها بجنگ"
}

const RESPONSE_NOTES := {
	"TOLL_LEDGER": {
		"en": "Find Ashkbus's ledger first.",
		"fa": "برای این گزینه باید دفتر حساب اشکبوس را پیدا کرده باشی."
	},
	"TOLL_PARLEY_PAY": {
		"en": "You need 200 gold.",
		"fa": "برای این معامله ۲۰۰ سکه لازم داری."
	},
	"TOLL_PARLEY_FAME": {
		"en": "Defeat Arzhang first.",
		"fa": "پیش از این باید ارژنگ دیو را شکست داده باشی."
	},
	"TOLL_PARLEY_DRAGON": {
		"en": "You need 6 mana.",
		"fa": "برای احضار اژدها دست‌کم ۶ مانا لازم داری."
	}
}

const PERSIAN_CHARACTERS := {
	"Sindokht": "سیندخت",
	"Ashkbus": "اشکبوسِ کشانی"
}

var _resource: DialogueResource
var _dialogue_ui: Node
var _portraits: Dictionary = {}
var _response_handler: Callable = Callable()


## Start the resource using the current game's quest dictionary as a read-only condition context.
## Mutations in the dialogue call the game's existing Game.toll_set() method to persist state.
func start(
	dialogue_resource: DialogueResource,
	dialogue_ui: Node,
	cue: String = "start",
	portraits: Dictionary = {},
	response_handler: Callable = Callable()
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
	_response_handler = response_handler
	await _show_line(cue)


func _show_line(cue: String) -> void:
	if not is_instance_valid(_dialogue_ui):
		completed.emit()
		return

	var quest_state: Dictionary = Game.toll() if Game.has_method("toll") else {}
	var hero_class := str(Game.get("cls")) if Game.get("cls") != null else "warrior"
	var hero_mana := float(Game.get("mp")) if Game.get("mp") != null else 0.0
	var boss_defeated := bool(Game.call("is_defeated", "boss")) if Game.has_method("is_defeated") else false
	var hero_gold := 0
	if Game.get("state") is Dictionary:
		hero_gold = int(Game.get("state").get("gold", 0))
	var extra_game_states: Array = [{
		"quest": quest_state,
		"hero": {
			"hero_class": hero_class,
			"gold": hero_gold,
			"mp": hero_mana,
			"boss_defeated": boss_defeated
		}
	}]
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

	var responses := visible_responses(source_line)
	if index < 0 or index >= responses.size():
		return

	var response: DialogueResponse = responses[index]
	if not response.is_allowed:
		return

	if response.static_id.begins_with("TOLL_PARLEY_"):
		if not _response_handler.is_valid():
			push_error("Parley response requires the existing game resolver.")
			return
		var route_id := response.static_id.trim_prefix("TOLL_PARLEY_").to_lower()
		_response_handler.call(route_id)
		completed.emit()
		return

	await _show_line(response.next_id)


static func localized_line(line: DialogueLine) -> String:
	return Game.t(line.text, str(PERSIAN_LINES.get(line.static_id, "")))


static func localized_character(character: String) -> String:
	return Game.t(character, str(PERSIAN_CHARACTERS.get(character, "")))


## Convert a DialogueLine's responses into the current dialogue.gd option contract.
## Disallowed responses remain visible but disabled. Player-facing notes are keyed by stable response ID,
## because Dialogue Manager v4.2 exposes response tags but not response-note comments at runtime.
static func visible_responses(line: DialogueLine) -> Array:
	var visible: Array = []
	var hero_class := str(Game.get("cls")) if Game.get("cls") != null else "warrior"
	for response: DialogueResponse in line.responses:
		# Hide class-only options for incompatible classes, but keep the Mage dragon
		# option visible and disabled when the character lacks the required mana.
		if response.static_id == "TOLL_PARLEY_OATH" and hero_class != "paladin":
			continue
		if response.static_id == "TOLL_PARLEY_HAND" and hero_class != "rogue":
			continue
		if response.static_id == "TOLL_PARLEY_DRAGON" and hero_class != "mage":
			continue
		visible.append(response)
	return visible


static func response_options(line: DialogueLine) -> Array:
	var options: Array = []
	for response: DialogueResponse in visible_responses(line):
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
