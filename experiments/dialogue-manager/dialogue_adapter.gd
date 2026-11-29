extends RefCounted
class_name DivslayerDialogueAdapter
## Maps Dialogue Manager's stateless line/response objects onto Divslayer's existing
## portrait-aware dialogue Control. This adapter does not own quest state or UI state.

static func to_dialogue_payload(line: DialogueLine) -> Dictionary:
	var fa_text := line.get_tag_value("fa")
	var speaker_fa := "سیندخت" if line.character == "Sindokht" else ""
	var responses: Array[Dictionary] = []

	for response: DialogueResponse in line.responses:
		var label := Game.t(response.text, response.get_tag_value("fa"))
		var note := response.get_tag_value("note")
		if not response.is_allowed and note == "":
			note = Game.t("Unavailable", "در دسترس نیست")
		responses.append({
			"label": label,
			"ok": response.is_allowed,
			"note": note
		})

	return {
		"speaker": Game.t(line.character, speaker_fa),
		"text": Game.t(line.text, fa_text),
		"portrait": line.get_tag_value("portrait"),
		"responses": responses
	}


static func open_line(dialogue_ui: Control, line: DialogueLine, fallback_portrait := "") -> void:
	var payload := to_dialogue_payload(line)
	var portrait: String = payload.portrait if payload.portrait != "" else fallback_portrait
	if line.responses.is_empty():
		dialogue_ui.open(payload.speaker, [payload.text], portrait)
	else:
		dialogue_ui.choose(payload.speaker, payload.text, payload.responses, portrait)
