class_name DivslayerDialogueBalloon
extends CanvasLayer
## Persian RTL mobile dialogue balloon for godot_dialogue_manager (v4.2.0) in Divslayer (854x400).

signal dialogue_closed

const MIN_RESPONSE_HEIGHT: float = 52.0
const PANEL_MARGIN_X: int = 18
const PANEL_MARGIN_BOTTOM: int = 14
const PANEL_MIN_HEIGHT: float = 128.0
const CHARS_PER_SECOND: float = 42.0

@export var dialogue_resource: DialogueResource
@export var start_from_cue: String = ""
@export var auto_start: bool = false
@export var will_block_other_input: bool = true

var temporary_game_states: Array = []
var is_waiting_for_input: bool = false
var will_hide_balloon: bool = false
var locals: Dictionary = {}
var dialogue_line: DialogueLine

var _root_control: Control
var _balloon_panel: PanelContainer
var _character_label: Label
var _dialogue_label: RichTextLabel
var _responses_box: VBoxContainer
var _continue_hint: Label
var _mutation_cooldown: Timer
var _typing_progress: float = 0.0
var _is_typing: bool = false


func _ready() -> void:
	layer = 50
	_build_mobile_rtl_ui()
	_mutation_cooldown = Timer.new()
	_mutation_cooldown.one_shot = true
	_mutation_cooldown.timeout.connect(_on_mutation_cooldown_timeout)
	add_child(_mutation_cooldown)

	var dm: Object = _get_dialogue_manager()
	if dm != null and dm.has_signal("mutated"):
		dm.connect("mutated", _on_mutated)

	_balloon_panel.hide()
	if auto_start and is_instance_valid(dialogue_resource):
		start(dialogue_resource, start_from_cue)


func _process(delta: float) -> void:
	if not _is_typing:
		return
	var total_chars: int = _dialogue_label.get_total_character_count()
	if total_chars <= 0:
		_finish_typing()
		return
	_typing_progress += delta * CHARS_PER_SECOND
	var visible_count: int = mini(int(_typing_progress), total_chars)
	_dialogue_label.visible_characters = visible_count
	if visible_count >= total_chars:
		_finish_typing()


func _unhandled_input(_event: InputEvent) -> void:
	if will_block_other_input and _balloon_panel.visible:
		get_viewport().set_input_as_handled()


func start(
	with_dialogue_resource: DialogueResource = null,
	cue: String = "",
	extra_game_states: Array = []
) -> void:
	temporary_game_states = [self] + extra_game_states
	is_waiting_for_input = false
	if is_instance_valid(with_dialogue_resource):
		dialogue_resource = with_dialogue_resource
	if not cue.is_empty():
		start_from_cue = cue
	if not is_instance_valid(dialogue_resource):
		return
	var next_line: DialogueLine = await dialogue_resource.get_next_dialogue_line(
		start_from_cue, temporary_game_states
	)
	_apply_dialogue_line(next_line)
	show()


func next(next_id: String) -> void:
	if not is_instance_valid(dialogue_resource):
		return
	var next_line: DialogueLine = await dialogue_resource.get_next_dialogue_line(
		next_id, temporary_game_states
	)
	_apply_dialogue_line(next_line)


func _build_mobile_rtl_ui() -> void:
	var font_regular: Font = _resolve_regular_font()
	var font_bold: Font = _resolve_bold_font()

	_root_control = Control.new()
	_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_control.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_root_control.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_control.gui_input.connect(_on_balloon_gui_input)
	add_child(_root_control)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.layout_direction = Control.LAYOUT_DIRECTION_RTL
	margin.add_theme_constant_override("margin_left", PANEL_MARGIN_X)
	margin.add_theme_constant_override("margin_right", PANEL_MARGIN_X)
	margin.add_theme_constant_override("margin_bottom", PANEL_MARGIN_BOTTOM)
	margin.add_theme_constant_override("margin_top", 8)
	_root_control.add_child(margin)

	_balloon_panel = PanelContainer.new()
	_balloon_panel.custom_minimum_size = Vector2(0.0, PANEL_MIN_HEIGHT)
	_balloon_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_balloon_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_balloon_panel.gui_input.connect(_on_balloon_gui_input)
	margin.add_child(_balloon_panel)

	var content_box: VBoxContainer = VBoxContainer.new()
	content_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	content_box.add_theme_constant_override("separation", 8)
	_balloon_panel.add_child(content_box)

	_character_label = Label.new()
	_character_label.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_character_label.text_direction = Control.TEXT_DIRECTION_RTL
	_character_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_character_label.add_theme_font_size_override("font_size", 16)
	_character_label.add_theme_color_override("font_color", UI.GOLD_HI)
	if font_bold != null:
		_character_label.add_theme_font_override("font", font_bold)
	content_box.add_child(_character_label)

	_dialogue_label = RichTextLabel.new()
	_dialogue_label.bbcode_enabled = true
	_dialogue_label.fit_content = true
	_dialogue_label.scroll_active = false
	_dialogue_label.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_dialogue_label.text_direction = Control.TEXT_DIRECTION_RTL
	_dialogue_label.custom_minimum_size = Vector2(0.0, 44.0)
	_dialogue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_label.add_theme_font_size_override("normal_font_size", 15)
	_dialogue_label.add_theme_color_override("default_color", UI.CREAM)
	if font_regular != null:
		_dialogue_label.add_theme_font_override("normal_font", font_regular)
	if font_bold != null:
		_dialogue_label.add_theme_font_override("bold_font", font_bold)
	content_box.add_child(_dialogue_label)

	_responses_box = VBoxContainer.new()
	_responses_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_responses_box.add_theme_constant_override("separation", 8)
	_responses_box.hide()
	content_box.add_child(_responses_box)

	_continue_hint = Label.new()
	_continue_hint.text = "برای ادامه لمس کنید ◀"
	_continue_hint.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_continue_hint.text_direction = Control.TEXT_DIRECTION_RTL
	_continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_continue_hint.add_theme_font_size_override("font_size", 12)
	_continue_hint.add_theme_color_override("font_color", UI.MUTED)
	if font_regular != null:
		_continue_hint.add_theme_font_override("font", font_regular)
	_continue_hint.hide()
	content_box.add_child(_continue_hint)


func _apply_dialogue_line(line: DialogueLine) -> void:
	_mutation_cooldown.stop()
	is_waiting_for_input = false
	dialogue_line = line

	if not is_instance_valid(dialogue_line):
		dialogue_closed.emit()
		if owner == null:
			queue_free()
		else:
			hide()
		return

	_clear_responses()
	_continue_hint.hide()

	var speaker: String = tr(dialogue_line.character, "dialogue")
	_character_label.visible = not speaker.is_empty()
	_character_label.text = speaker

	_dialogue_label.text = dialogue_line.text
	_dialogue_label.visible_characters = 0
	_typing_progress = 0.0
	_is_typing = true
	_balloon_panel.show()

	if dialogue_line.text.is_empty():
		_finish_typing()


func _finish_typing() -> void:
	_is_typing = false
	_dialogue_label.visible_characters = -1
	if not is_instance_valid(dialogue_line):
		return

	var allowed_responses: Array[DialogueResponse] = _collect_allowed_responses()
	if not allowed_responses.is_empty():
		_populate_responses(allowed_responses)
		return

	is_waiting_for_input = true
	_continue_hint.show()


func _collect_allowed_responses() -> Array[DialogueResponse]:
	var result: Array[DialogueResponse] = []
	for item in dialogue_line.responses:
		if item is DialogueResponse and item.is_allowed:
			result.append(item)
	return result


func _populate_responses(responses: Array[DialogueResponse]) -> void:
	var font_regular: Font = _resolve_regular_font()
	for response in responses:
		var btn: Button = Button.new()
		btn.text = response.text
		btn.custom_minimum_size = Vector2(0.0, MIN_RESPONSE_HEIGHT)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.layout_direction = Control.LAYOUT_DIRECTION_RTL
		btn.text_direction = Control.TEXT_DIRECTION_RTL
		btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 15)
		if font_regular != null:
			btn.add_theme_font_override("font", font_regular)
		btn.pressed.connect(_on_response_selected.bind(response.next_id))
		_responses_box.add_child(btn)
	_responses_box.show()


func _clear_responses() -> void:
	for child in _responses_box.get_children():
		child.queue_free()
	_responses_box.hide()


func _on_response_selected(next_id: String) -> void:
	_clear_responses()
	next(next_id)


func _on_balloon_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return

	get_viewport().set_input_as_handled()
	if _is_typing:
		_finish_typing()
		return
	if is_waiting_for_input and is_instance_valid(dialogue_line):
		is_waiting_for_input = false
		next(dialogue_line.next_id)


func _on_mutated(_mutation: Dictionary) -> void:
	is_waiting_for_input = false
	will_hide_balloon = true
	_mutation_cooldown.start(0.1)


func _on_mutation_cooldown_timeout() -> void:
	if will_hide_balloon:
		will_hide_balloon = false
		_balloon_panel.hide()


func _get_dialogue_manager() -> Object:
	if Engine.has_singleton("DialogueManager"):
		return Engine.get_singleton("DialogueManager")
	return get_node_or_null("/root/DialogueManager")


func _resolve_regular_font() -> Font:
	var regular_variant: Variant = UI.get("font_regular")
	if regular_variant is Font:
		return regular_variant
	return UI.font_body


func _resolve_bold_font() -> Font:
	if UI.font_bold != null:
		return UI.font_bold
	return _resolve_regular_font()
