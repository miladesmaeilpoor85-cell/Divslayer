extends Node
## Headless unit & integration tests for DivslayerDialogueBalloon:
## RTL/BiDi layout enforcement, mobile touch response sizing (854x400),
## typewriter skip, DialogueResource playback, and clean dialogue_closed signal.

const BalloonScript = preload("res://scripts/ui/divslayer_dialogue_balloon.gd")
const SCOUT_DIALOGUE_PATH := "res://data/dialogues/alborz_scout_intro.dialogue"

var main: Node
var failures: Array[String] = []


func _check(label: String, ok: bool, details: Variant = null) -> void:
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if details == null else " " + str(details)))


func run(m: Node) -> void:
	main = m
	await get_tree().process_frame

	var balloon: DivslayerDialogueBalloon = BalloonScript.new()
	add_child(balloon)
	await get_tree().process_frame

	_check(
		"balloon_layer_and_rtl_layout",
		balloon.layer == 50
			and balloon._root_control != null
			and balloon._root_control.layout_direction == Control.LAYOUT_DIRECTION_RTL
			and balloon._character_label.text_direction == Control.TEXT_DIRECTION_RTL
			and balloon._dialogue_label.text_direction == Control.TEXT_DIRECTION_RTL
			and balloon._continue_hint.text_direction == Control.TEXT_DIRECTION_RTL,
		{
			"layer": balloon.layer,
			"char_dir": balloon._character_label.text_direction,
			"dlg_dir": balloon._dialogue_label.text_direction,
		},
	)

	_check(
		"balloon_initially_hidden",
		not balloon._balloon_panel.visible and not balloon.is_waiting_for_input,
	)

	var closed_state := {"count": 0}
	balloon.dialogue_closed.connect(func(): closed_state["count"] += 1)

	var res: Resource = ResourceLoader.load(SCOUT_DIALOGUE_PATH)
	_check("load_alborz_scout_dialogue", res != null and res is DialogueResource, SCOUT_DIALOGUE_PATH)

	if res is DialogueResource:
		await balloon.start(res as DialogueResource, "")
		await get_tree().process_frame

		_check(
			"start_shows_panel_and_typing",
			balloon._balloon_panel.visible
				and is_instance_valid(balloon.dialogue_line)
				and not balloon._dialogue_label.text.is_empty(),
			{"line_id": balloon.dialogue_line.id if is_instance_valid(balloon.dialogue_line) else ""},
		)

		balloon._finish_typing()
		_check(
			"finish_typing_reveals_all_characters",
			not balloon._is_typing and balloon._dialogue_label.visible_characters == -1,
		)

		var guard := 0
		while is_instance_valid(balloon.dialogue_line) and balloon._responses_box.get_child_count() == 0 and guard < 20:
			guard += 1
			await balloon.next(balloon.dialogue_line.next_id)
			await get_tree().process_frame
			if is_instance_valid(balloon) and is_instance_valid(balloon.dialogue_line):
				balloon._finish_typing()

		if balloon._responses_box.get_child_count() > 0:
			var first_btn: Button = balloon._responses_box.get_child(0) as Button
			_check(
				"mobile_touch_response_button_rtl_and_size",
				first_btn != null
					and first_btn.custom_minimum_size.y >= BalloonScript.MIN_RESPONSE_HEIGHT
					and first_btn.layout_direction == Control.LAYOUT_DIRECTION_RTL
					and first_btn.text_direction == Control.TEXT_DIRECTION_RTL
					and first_btn.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART,
				{"min_h": first_btn.custom_minimum_size.y if first_btn else 0.0},
			)
			first_btn.pressed.emit()
			await get_tree().process_frame

		guard = 0
		while is_instance_valid(balloon) and is_instance_valid(balloon.dialogue_line) and guard < 25:
			guard += 1
			if balloon._responses_box.get_child_count() > 0:
				var btn: Button = balloon._responses_box.get_child(0) as Button
				btn.pressed.emit()
			else:
				await balloon.next(balloon.dialogue_line.next_id)
			await get_tree().process_frame
			if is_instance_valid(balloon) and is_instance_valid(balloon.dialogue_line):
				balloon._finish_typing()

		_check(
			"dialogue_closes_cleanly_and_emits_signal",
			closed_state["count"] >= 1,
			{"closed_count": closed_state["count"]},
		)

	var summary := {
		"suite": "test_divslayer_dialogue_balloon",
		"failure_count": failures.size(),
		"failures": failures,
	}
	print("DIALOGUE_BALLOON_TEST_JSON=" + JSON.stringify(summary))
	get_tree().quit(1 if not failures.is_empty() else 0)
