class_name QuestLogHud
extends CanvasLayer
## Persian RTL mobile quest tracker and modal quest log HUD for Divslayer (854x400).

signal log_opened
signal log_closed

enum TabMode {
	ACTIVE,
	COMPLETED,
}

const QUEST_CATALOG := preload("res://data/quests/shahnameh_quest_catalog.gd")

const HUD_LAYER: int = 35
const TRACKER_MARGIN_TOP: int = 10
const TRACKER_MARGIN_RIGHT: int = 12
const TRACKER_MIN_WIDTH: float = 176.0
const TRACKER_MAX_WIDTH: float = 256.0
const TRACKER_MIN_HEIGHT: float = 46.0
const MODAL_MARGIN_X: int = 28
const MODAL_MARGIN_Y: int = 18
const TOUCH_MIN_HEIGHT: float = 44.0
const QUEST_ROW_MIN_HEIGHT: float = 48.0
const PERSIAN_DIGITS: PackedStringArray = [
	"۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"
]

@export var hide_tracker_when_empty: bool = false

var _quest_bridge: Node = null
var _active_tab: TabMode = TabMode.ACTIVE
var _selected_quest_key: String = ""
var _objective_progress: Dictionary = {}

var _hud_root: Control
var _tracker_button: Button
var _tracker_title_label: Label
var _tracker_objective_label: Label
var _tracker_count_label: Label

var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _active_tab_button: Button
var _completed_tab_button: Button
var _close_button: Button
var _quest_list_box: VBoxContainer
var _detail_box: VBoxContainer


func _ready() -> void:
	layer = HUD_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud_ui()
	_connect_quest_bridge()
	refresh()


func _exit_tree() -> void:
	_disconnect_quest_bridge()


func _unhandled_input(event: InputEvent) -> void:
	if _modal_backdrop == null or not _modal_backdrop.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_log()
		get_viewport().set_input_as_handled()


func toggle_log() -> void:
	if is_log_open():
		close_log()
		return
	open_log()


func open_log() -> void:
	if _modal_backdrop == null:
		return
	_connect_quest_bridge()
	_modal_backdrop.show()
	_refresh_modal()
	log_opened.emit()


func close_log() -> void:
	if _modal_backdrop == null or not _modal_backdrop.visible:
		return
	_modal_backdrop.hide()
	log_closed.emit()


func is_log_open() -> bool:
	return _modal_backdrop != null and _modal_backdrop.visible


func refresh() -> void:
	_connect_quest_bridge()
	_refresh_tracker()
	if is_log_open():
		_refresh_modal()


static func to_persian_digits(text: String) -> String:
	var result: String = text
	for digit_index: int in range(10):
		result = result.replace(str(digit_index), PERSIAN_DIGITS[digit_index])
	return result


func _connect_quest_bridge() -> void:
	if _quest_bridge != null and is_instance_valid(_quest_bridge):
		return
	_quest_bridge = get_node_or_null("/root/QuestBridge")
	if _quest_bridge == null:
		return
	_safe_connect(_quest_bridge, &"quest_started", _on_quest_started)
	_safe_connect(_quest_bridge, &"objective_updated", _on_objective_updated)
	_safe_connect(_quest_bridge, &"objective_completed", _on_objective_completed)
	_safe_connect(_quest_bridge, &"quest_completed", _on_quest_completed)
	_safe_connect(_quest_bridge, &"state_loaded", _on_state_loaded)


func _disconnect_quest_bridge() -> void:
	if _quest_bridge == null or not is_instance_valid(_quest_bridge):
		_quest_bridge = null
		return
	_safe_disconnect(_quest_bridge, &"quest_started", _on_quest_started)
	_safe_disconnect(_quest_bridge, &"objective_updated", _on_objective_updated)
	_safe_disconnect(_quest_bridge, &"objective_completed", _on_objective_completed)
	_safe_disconnect(_quest_bridge, &"quest_completed", _on_quest_completed)
	_safe_disconnect(_quest_bridge, &"state_loaded", _on_state_loaded)
	_quest_bridge = null


func _safe_connect(target: Node, signal_name: StringName, callable: Callable) -> void:
	if target.has_signal(signal_name) and not target.is_connected(signal_name, callable):
		target.connect(signal_name, callable)


func _safe_disconnect(target: Node, signal_name: StringName, callable: Callable) -> void:
	if target.has_signal(signal_name) and target.is_connected(signal_name, callable):
		target.disconnect(signal_name, callable)


func _build_hud_ui() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	_build_tracker_ui()
	_build_modal_ui()


func _build_tracker_ui() -> void:
	var font_regular: Font = _resolve_regular_font()
	var font_bold: Font = _resolve_bold_font()

	var tracker_anchor: MarginContainer = MarginContainer.new()
	tracker_anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tracker_anchor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tracker_anchor.layout_direction = Control.LAYOUT_DIRECTION_RTL
	tracker_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker_anchor.add_theme_constant_override("margin_top", TRACKER_MARGIN_TOP)
	tracker_anchor.add_theme_constant_override("margin_right", TRACKER_MARGIN_RIGHT)
	_hud_root.add_child(tracker_anchor)

	_tracker_button = Button.new()
	_tracker_button.custom_minimum_size = Vector2(TRACKER_MIN_WIDTH, TRACKER_MIN_HEIGHT)
	_tracker_button.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_tracker_button.focus_mode = Control.FOCUS_NONE
	_tracker_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_tracker_button_styles(_tracker_button)
	_tracker_button.pressed.connect(_on_tracker_pressed)
	tracker_anchor.add_child(_tracker_button)

	var pad: MarginContainer = MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.layout_direction = Control.LAYOUT_DIRECTION_RTL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 5)
	pad.add_theme_constant_override("margin_bottom", 5)
	_tracker_button.add_child(pad)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.layout_direction = Control.LAYOUT_DIRECTION_RTL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	pad.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 6)
	vbox.add_child(top_row)

	_tracker_title_label = _make_rtl_label("", 13, UI.GOLD_HI, font_bold)
	_tracker_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tracker_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tracker_title_label.clip_text = true
	top_row.add_child(_tracker_title_label)

	_tracker_count_label = _make_rtl_label("", 11, UI.MUTED, font_bold)
	_tracker_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_row.add_child(_tracker_count_label)

	_tracker_objective_label = _make_rtl_label("", 11, UI.CREAM, font_regular)
	_tracker_objective_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tracker_objective_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tracker_objective_label.clip_text = true
	vbox.add_child(_tracker_objective_label)


func _build_modal_ui() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.02, 0.015, 0.72)
	_modal_backdrop.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.gui_input.connect(_on_backdrop_gui_input)
	_modal_backdrop.hide()
	_hud_root.add_child(_modal_backdrop)

	var modal_margin: MarginContainer = MarginContainer.new()
	modal_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_margin.layout_direction = Control.LAYOUT_DIRECTION_RTL
	modal_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_margin.add_theme_constant_override("margin_left", MODAL_MARGIN_X)
	modal_margin.add_theme_constant_override("margin_right", MODAL_MARGIN_X)
	modal_margin.add_theme_constant_override("margin_top", MODAL_MARGIN_Y)
	modal_margin.add_theme_constant_override("margin_bottom", MODAL_MARGIN_Y)
	_modal_backdrop.add_child(modal_margin)

	_modal_panel = PanelContainer.new()
	_modal_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_panel.add_theme_stylebox_override(
		"panel", UI.box(Color(UI.INK, 0.97), UI.GOLD, 2.0, 14.0, 14.0, 12.0)
	)
	modal_margin.add_child(_modal_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root_vbox.add_theme_constant_override("separation", 10)
	_modal_panel.add_child(root_vbox)

	root_vbox.add_child(_build_modal_header())
	root_vbox.add_child(_build_modal_body())


func _build_modal_header() -> HBoxContainer:
	var font_bold: Font = _resolve_bold_font()

	var header: HBoxContainer = HBoxContainer.new()
	header.layout_direction = Control.LAYOUT_DIRECTION_RTL
	header.add_theme_constant_override("separation", 8)

	var title_label: Label = _make_rtl_label("دفترچه مأموریت‌ها", 18, UI.GOLD_HI, font_bold)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)

	_active_tab_button = _make_tab_button("فعال", TabMode.ACTIVE)
	header.add_child(_active_tab_button)

	_completed_tab_button = _make_tab_button("تکمیل‌شده", TabMode.COMPLETED)
	header.add_child(_completed_tab_button)

	_close_button = Button.new()
	_close_button.text = "بستن ×"
	_close_button.custom_minimum_size = Vector2(84.0, TOUCH_MIN_HEIGHT)
	_close_button.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_close_button.text_direction = Control.TEXT_DIRECTION_RTL
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.add_theme_font_size_override("font_size", 14)
	if font_bold != null:
		_close_button.add_theme_font_override("font", font_bold)
	_apply_close_button_style(_close_button)
	_close_button.pressed.connect(_on_close_pressed)
	header.add_child(_close_button)

	return header


func _build_modal_body() -> HBoxContainer:
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.layout_direction = Control.LAYOUT_DIRECTION_RTL
	body.add_theme_constant_override("separation", 10)

	var list_panel: PanelContainer = PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(236.0, 0.0)
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_stretch_ratio = 0.37
	list_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	list_panel.add_theme_stylebox_override(
		"panel", UI.box(Color(UI.INK2, 0.65), UI.GOLD_DIM, 1.0, 10.0, 8.0)
	)
	body.add_child(list_panel)

	var list_scroll: ScrollContainer = ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.layout_direction = Control.LAYOUT_DIRECTION_RTL
	list_panel.add_child(list_scroll)

	_quest_list_box = VBoxContainer.new()
	_quest_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_list_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_quest_list_box.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_quest_list_box)

	var detail_panel: PanelContainer = PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 0.63
	detail_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	detail_panel.add_theme_stylebox_override(
		"panel", UI.box(Color(UI.INK2, 0.45), UI.GOLD_DIM, 1.0, 10.0, 12.0)
	)
	body.add_child(detail_panel)

	var detail_scroll: ScrollContainer = ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.layout_direction = Control.LAYOUT_DIRECTION_RTL
	detail_panel.add_child(detail_scroll)

	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_detail_box.add_theme_constant_override("separation", 8)
	detail_scroll.add_child(_detail_box)

	return body


func _refresh_tracker() -> void:
	if _tracker_button == null:
		return
	var active_keys: PackedStringArray = _get_active_quest_keys()
	if not active_keys.is_empty():
		var primary_key: String = active_keys[0]
		var quest: Dictionary = _get_quest_data(primary_key)
		var title_text: String = str(quest.get("title", primary_key))
		var objective_text: String = _get_active_objective_text(primary_key)
		if objective_text.is_empty():
			objective_text = "برای مشاهده جزئیات لمس کنید"
		_tracker_title_label.text = title_text
		_tracker_objective_label.text = to_persian_digits(objective_text)
		_tracker_objective_label.show()
		_tracker_count_label.visible = active_keys.size() > 1
		if active_keys.size() > 1:
			_tracker_count_label.text = "(%s)" % to_persian_digits(str(active_keys.size()))
		_tracker_button.custom_minimum_size = Vector2(TRACKER_MAX_WIDTH, TRACKER_MIN_HEIGHT)
		_tracker_button.show()
		return

	var completed_quests: Array[Dictionary] = _collect_quests_for_tab(TabMode.COMPLETED)
	if hide_tracker_when_empty or completed_quests.is_empty():
		_tracker_button.hide()
		return

	_tracker_title_label.text = "دفترچه مأموریت‌ها"
	_tracker_objective_label.hide()
	_tracker_count_label.hide()
	_tracker_button.custom_minimum_size = Vector2(TRACKER_MIN_WIDTH, TRACKER_MIN_HEIGHT)
	_tracker_button.show()


func _refresh_modal() -> void:
	var active_quests: Array[Dictionary] = _collect_quests_for_tab(TabMode.ACTIVE)
	var completed_quests: Array[Dictionary] = _collect_quests_for_tab(TabMode.COMPLETED)
	_update_tab_buttons(active_quests.size(), completed_quests.size())

	var visible_quests: Array[Dictionary] = (
		active_quests if _active_tab == TabMode.ACTIVE else completed_quests
	)
	_ensure_valid_selection(visible_quests)
	_populate_quest_list(visible_quests)
	_populate_quest_details(visible_quests)


func _update_tab_buttons(active_count: int, completed_count: int) -> void:
	_active_tab_button.text = "فعال (%s)" % to_persian_digits(str(active_count))
	_completed_tab_button.text = "تکمیل‌شده (%s)" % to_persian_digits(str(completed_count))
	_apply_tab_style(_active_tab_button, _active_tab == TabMode.ACTIVE)
	_apply_tab_style(_completed_tab_button, _active_tab == TabMode.COMPLETED)


func _ensure_valid_selection(quests: Array[Dictionary]) -> void:
	if quests.is_empty():
		_selected_quest_key = ""
		return
	for quest: Dictionary in quests:
		if str(quest.get("key", "")) == _selected_quest_key:
			return
	_selected_quest_key = str(quests[0].get("key", ""))


func _populate_quest_list(quests: Array[Dictionary]) -> void:
	_clear_children(_quest_list_box)
	if quests.is_empty():
		var empty_text: String = (
			"مأموریت فعالی در جریان نیست."
			if _active_tab == TabMode.ACTIVE
			else "هنوز مأموریتی تکمیل نشده است."
		)
		var empty_label: Label = _make_rtl_label(
			empty_text, 13, UI.MUTED, _resolve_regular_font()
		)
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_quest_list_box.add_child(empty_label)
		return

	var font_bold: Font = _resolve_bold_font()
	var font_regular: Font = _resolve_regular_font()
	for quest: Dictionary in quests:
		var quest_key: String = str(quest.get("key", ""))
		var is_selected: bool = quest_key == _selected_quest_key
		var row_btn: Button = Button.new()
		row_btn.custom_minimum_size = Vector2(0.0, QUEST_ROW_MIN_HEIGHT)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.layout_direction = Control.LAYOUT_DIRECTION_RTL
		row_btn.text_direction = Control.TEXT_DIRECTION_RTL
		row_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_btn.add_theme_font_size_override("font_size", 13)
		if is_selected and font_bold != null:
			row_btn.add_theme_font_override("font", font_bold)
		elif font_regular != null:
			row_btn.add_theme_font_override("font", font_regular)

		var title_text: String = str(quest.get("title", quest_key))
		var region_text: String = str(quest.get("region", ""))
		if region_text.is_empty():
			row_btn.text = title_text
		else:
			row_btn.text = "%s\n%s" % [title_text, region_text]

		_apply_quest_row_style(row_btn, is_selected)
		row_btn.pressed.connect(_on_quest_selected.bind(quest_key))
		_quest_list_box.add_child(row_btn)


func _populate_quest_details(quests: Array[Dictionary]) -> void:
	_clear_children(_detail_box)
	var quest: Dictionary = _find_quest_by_key(quests, _selected_quest_key)
	if quest.is_empty():
		var placeholder: Label = _make_rtl_label(
			"یک مأموریت را از فهرست انتخاب کنید.", 13, UI.MUTED, _resolve_regular_font()
		)
		placeholder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(placeholder)
		return

	var font_regular: Font = _resolve_regular_font()
	var font_bold: Font = _resolve_bold_font()
	var quest_key: String = str(quest.get("key", ""))

	var title_label: Label = _make_rtl_label(
		str(quest.get("title", quest_key)), 16, UI.GOLD_HI, font_bold
	)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(title_label)

	var meta_text: String = _format_meta_line(quest)
	if not meta_text.is_empty():
		var meta_label: Label = _make_rtl_label(meta_text, 12, UI.MUTED, font_regular)
		meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(meta_label)

	var desc_text: String = str(quest.get("description", ""))
	if not desc_text.is_empty():
		var desc_label: Label = _make_rtl_label(
			to_persian_digits(desc_text), 13, UI.CREAM, font_regular
		)
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(desc_label)

	_append_objectives_section(quest_key, quest)
	_append_rewards_section(quest)


func _append_objectives_section(quest_key: String, quest: Dictionary) -> void:
	var objectives_variant: Variant = quest.get("objectives", [])
	if not (objectives_variant is Array) or objectives_variant.is_empty():
		return

	var font_regular: Font = _resolve_regular_font()
	var font_bold: Font = _resolve_bold_font()
	var header: Label = _make_rtl_label("اهداف مأموریت", 13, UI.GOLD, font_bold)
	_detail_box.add_child(header)

	var is_quest_done: bool = _get_quest_status(quest_key) == "completed"
	var objectives: Array = objectives_variant
	for item: Variant in objectives:
		if not (item is Dictionary):
			continue
		var obj: Dictionary = item
		var obj_id: String = str(obj.get("id", ""))
		var obj_title: String = str(obj.get("title", obj_id))
		var required_count: int = int(obj.get("required_count", 1))
		var completed: bool = is_quest_done or _is_objective_completed(quest_key, obj_id)
		var mark: String = "✓" if completed else "○"
		var row_color: Color = UI.GOOD if completed else UI.CREAM

		var progress_suffix: String = ""
		if required_count > 1:
			var current_count: int = _get_objective_current_count(
				quest_key, obj_id, required_count, completed
			)
			progress_suffix = " (%s/%s)" % [
				to_persian_digits(str(current_count)),
				to_persian_digits(str(required_count)),
			]

		var row_text: String = "%s  %s%s" % [
			mark, to_persian_digits(obj_title), progress_suffix
		]
		var row_label: Label = _make_rtl_label(row_text, 13, row_color, font_regular)
		row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(row_label)


func _append_rewards_section(quest: Dictionary) -> void:
	var rewards_variant: Variant = quest.get("rewards", {})
	if not (rewards_variant is Dictionary):
		return
	var badges: Array[Dictionary] = _build_reward_badges(rewards_variant)
	if badges.is_empty():
		return

	var font_bold: Font = _resolve_bold_font()
	var header: Label = _make_rtl_label("پاداش‌ها", 13, UI.GOLD, font_bold)
	_detail_box.add_child(header)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.layout_direction = Control.LAYOUT_DIRECTION_RTL
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	_detail_box.add_child(flow)

	for badge_data: Dictionary in badges:
		var badge_text: String = str(badge_data.get("text", ""))
		var badge_color: Color = badge_data.get("color", UI.GOLD_HI)
		flow.add_child(_make_reward_badge(badge_text, badge_color))


func _build_reward_badges(rewards: Dictionary) -> Array[Dictionary]:
	var specs: Array[Dictionary] = [
		{"key": "gold", "label": "سکه", "color": UI.GOLD_HI},
		{"key": "xp", "label": "تجربه", "color": UI.XP},
		{"key": "essence", "label": "جوهر", "color": Color(0.75, 0.58, 0.96)},
		{"key": "potions", "label": "معجون جان", "color": UI.HP_HI},
		{"key": "mana_potions", "label": "معجون مانا", "color": UI.XP},
		{"key": "herbs", "label": "گیاه", "color": UI.STAM},
		{"key": "obsidian", "label": "ابسیدین", "color": UI.MUTED},
		{"key": "greater", "label": "معجون اعظم", "color": UI.GOOD},
	]
	var badges: Array[Dictionary] = []
	for spec: Dictionary in specs:
		var field_key: String = str(spec.get("key", ""))
		var amount: int = int(rewards.get(field_key, 0))
		if amount > 0:
			var label_text: String = "%s %s" % [
				to_persian_digits(str(amount)), str(spec.get("label", ""))
			]
			badges.append({"text": label_text, "color": spec.get("color", UI.GOLD_HI)})

	var relic_id: String = str(rewards.get("relic_id", ""))
	if not relic_id.is_empty():
		badges.append({"text": "یادگار: %s" % relic_id, "color": UI.GOLD_HI})
	return badges


func _make_reward_badge(text: String, accent: Color) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(
		"panel", UI.box(Color(UI.INK, 0.9), Color(accent, 0.7), 1.0, 8.0, 8.0)
	)
	var lbl: Label = _make_rtl_label(text, 12, accent, _resolve_bold_font())
	panel.add_child(lbl)
	return panel


func _make_tab_button(title_text: String, mode: TabMode) -> Button:
	var btn: Button = Button.new()
	btn.text = title_text
	btn.custom_minimum_size = Vector2(118.0, TOUCH_MIN_HEIGHT)
	btn.layout_direction = Control.LAYOUT_DIRECTION_RTL
	btn.text_direction = Control.TEXT_DIRECTION_RTL
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	var font_bold: Font = _resolve_bold_font()
	if font_bold != null:
		btn.add_theme_font_override("font", font_bold)
	btn.pressed.connect(_on_tab_selected.bind(mode))
	return btn


func _make_rtl_label(text: String, size: int, color: Color, font: Font) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.layout_direction = Control.LAYOUT_DIRECTION_RTL
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if font != null:
		lbl.add_theme_font_override("font", font)
	return lbl


func _apply_tracker_button_styles(btn: Button) -> void:
	btn.add_theme_stylebox_override(
		"normal", UI.box(Color(UI.INK, 0.88), UI.GOLD, 1.5, 10.0, 0.0)
	)
	btn.add_theme_stylebox_override(
		"hover", UI.box(Color(UI.INK2, 0.94), UI.GOLD_HI, 1.5, 10.0, 0.0)
	)
	btn.add_theme_stylebox_override(
		"pressed", UI.box(Color(UI.INK3, 0.96), UI.GOLD_HI, 2.0, 10.0, 0.0)
	)


func _apply_tab_style(btn: Button, selected: bool) -> void:
	var bg: Color = Color(UI.INK3, 0.95) if selected else Color(UI.INK2, 0.65)
	var border: Color = UI.GOLD_HI if selected else UI.GOLD_DIM
	var fg: Color = UI.GOLD_HI if selected else UI.MUTED
	btn.add_theme_stylebox_override("normal", UI.box(bg, border, 1.5, 8.0, 10.0))
	btn.add_theme_stylebox_override("hover", UI.box(Color(UI.INK3, 0.98), UI.GOLD_HI, 1.5, 8.0, 10.0))
	btn.add_theme_stylebox_override("pressed", UI.box(Color(UI.INK3, 1.0), UI.GOLD_HI, 2.0, 8.0, 10.0))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", UI.GOLD_HI)
	btn.add_theme_color_override("font_pressed_color", UI.GOLD_HI)


func _apply_close_button_style(btn: Button) -> void:
	btn.add_theme_stylebox_override(
		"normal", UI.box(Color(UI.INK2, 0.88), UI.GOLD_DIM, 1.5, 8.0, 10.0)
	)
	btn.add_theme_stylebox_override(
		"hover", UI.box(Color(UI.INK3, 0.96), UI.GOLD_HI, 1.5, 8.0, 10.0)
	)
	btn.add_theme_stylebox_override(
		"pressed", UI.box(Color(UI.INK3, 1.0), UI.GOLD_HI, 2.0, 8.0, 10.0)
	)
	btn.add_theme_color_override("font_color", UI.CREAM)
	btn.add_theme_color_override("font_hover_color", UI.GOLD_HI)


func _apply_quest_row_style(btn: Button, selected: bool) -> void:
	var bg: Color = Color(UI.INK3, 0.95) if selected else Color(UI.INK, 0.65)
	var border: Color = UI.GOLD_HI if selected else Color(UI.GOLD_DIM, 0.5)
	var fg: Color = UI.GOLD_HI if selected else UI.CREAM
	btn.add_theme_stylebox_override("normal", UI.box(bg, border, 1.2, 8.0, 10.0, 8.0))
	btn.add_theme_stylebox_override("hover", UI.box(Color(UI.INK3, 0.96), UI.GOLD, 1.5, 8.0, 10.0, 8.0))
	btn.add_theme_stylebox_override("pressed", UI.box(Color(UI.INK3, 1.0), UI.GOLD_HI, 1.5, 8.0, 10.0, 8.0))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", UI.GOLD_HI)


func _resolve_regular_font() -> Font:
	var font_val: Variant = UI.get(&"font_body")
	if font_val is Font:
		return font_val as Font
	return ThemeDB.fallback_font


func _resolve_bold_font() -> Font:
	var font_val: Variant = UI.get(&"font_bold")
	if font_val is Font:
		return font_val as Font
	return _resolve_regular_font()


func _get_active_quest_keys() -> PackedStringArray:
	if _quest_bridge == null or not is_instance_valid(_quest_bridge):
		return PackedStringArray()
	if _quest_bridge.has_method("get_active_quest_keys"):
		return _quest_bridge.call("get_active_quest_keys")
	return PackedStringArray()


func _get_quest_status(quest_key: String) -> String:
	if _quest_bridge == null or not is_instance_valid(_quest_bridge):
		return "available"
	if _quest_bridge.has_method("get_quest_status"):
		return str(_quest_bridge.call("get_quest_status", quest_key))
	return "available"


func _is_objective_completed(quest_key: String, objective_id: String) -> bool:
	if _quest_bridge == null or not is_instance_valid(_quest_bridge):
		return false
	if _quest_bridge.has_method("is_objective_completed"):
		return bool(_quest_bridge.call("is_objective_completed", quest_key, objective_id))
	return false


func _get_active_objective_text(quest_key: String) -> String:
	if _quest_bridge == null or not is_instance_valid(_quest_bridge):
		return ""
	if _quest_bridge.has_method("get_active_objective_text"):
		return str(_quest_bridge.call("get_active_objective_text", quest_key))
	return ""


func _get_quest_data(quest_key: String) -> Dictionary:
	return QUEST_CATALOG.get_quest(quest_key)


func _collect_quests_for_tab(mode: TabMode) -> Array[Dictionary]:
	var target_status: String = "active" if mode == TabMode.ACTIVE else "completed"
	var matches: Array[Dictionary] = []
	for quest: Dictionary in QUEST_CATALOG.get_all_quests():
		var quest_key: String = str(quest.get("key", ""))
		if _get_quest_status(quest_key) == target_status:
			matches.append(quest)
	return matches


func _find_quest_by_key(quests: Array[Dictionary], quest_key: String) -> Dictionary:
	for quest: Dictionary in quests:
		if str(quest.get("key", "")) == quest_key:
			return quest
	return {}


func _format_meta_line(quest: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var region: String = str(quest.get("region", ""))
	var giver: String = str(quest.get("giver", ""))
	if not region.is_empty():
		parts.append("منطقه: %s" % region)
	if not giver.is_empty():
		parts.append("فرستنده: %s" % giver)
	return "  |  ".join(parts)


func _get_objective_current_count(
	quest_key: String,
	objective_id: String,
	required_count: int,
	completed: bool,
) -> int:
	if completed:
		return required_count
	var cache_key: String = "%s::%s" % [quest_key, objective_id]
	if _objective_progress.has(cache_key):
		return int(_objective_progress[cache_key])
	if _quest_bridge != null and is_instance_valid(_quest_bridge):
		if _quest_bridge.has_method("serialize_state"):
			var snap: Dictionary = _quest_bridge.call("serialize_state")
			var objectives_map: Variant = snap.get("objectives", {})
			if typeof(objectives_map) == TYPE_DICTIONARY:
				var q_bucket: Variant = (objectives_map as Dictionary).get(quest_key, {})
				if typeof(q_bucket) == TYPE_DICTIONARY:
					return clampi(int((q_bucket as Dictionary).get(objective_id, 0)), 0, required_count)
	return 0


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_tracker_pressed() -> void:
	toggle_log()


func _on_close_pressed() -> void:
	close_log()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_log()


func _on_tab_selected(mode: TabMode) -> void:
	_active_tab = mode
	_refresh_modal()


func _on_quest_selected(quest_key: String) -> void:
	_selected_quest_key = quest_key
	_refresh_modal()


func _on_quest_started(quest_key: String) -> void:
	if _selected_quest_key.is_empty():
		_selected_quest_key = quest_key
	refresh()


func _on_objective_updated(
	quest_key: String,
	objective_id: String,
	current_count: int,
	_required_count: int,
) -> void:
	_objective_progress["%s::%s" % [quest_key, objective_id]] = current_count
	refresh()


func _on_objective_completed(_quest_key: String, _objective_id: String) -> void:
	refresh()


func _on_quest_completed(_quest_key: String, _rewards: Dictionary) -> void:
	refresh()


func _on_state_loaded() -> void:
	_objective_progress.clear()
	refresh()
