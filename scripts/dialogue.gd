extends Control
## Conversation box: the speaker's framed portrait and name, text that types itself out,
## a page counter and a bouncing "continue" arrow. Tap once to show the whole line, again for the next.
## Pauses the world while open.

signal finished
signal chosen(i: int)           # (v0.9) an answer was picked from the choice list
var conversation_serial := 0

const Portrait = preload("res://scripts/ui/portrait.gd")

var lines: Array = []
var idx := 0
var speaker := ""
var look := ""                  # villager sheet for the portrait ("elder", "smith", …)
var panel: PanelContainer
var portrait: Control
var name_tab: PanelContainer
var name_l: Label
var page_badge: TextureRect
const PAGE_MARKS = preload("res://assets/art/UI/hom-journal-marks.png")
const PAGE_MARK_SIZE := 48
var _page_mark_ids := PackedInt32Array()
var text_l: Label
var hint_l: Label               # page counter "2 / 5"
var arrow: Control
var _block_until := 0
var _choice_box: VBoxContainer
var _choice_scroll: ScrollContainer
var _choice_finger := -1
var _choice_touch_start := Vector2.ZERO
var _choice_touch_scroll := 0
var _choice_touch_dragged := false
var _chars := 0.0
const CPS := 55.0               # characters per second

static func panel_style() -> StyleBoxFlat:
	return UI.box(Color(UI.INK, 0.96), UI.GOLD, 2, 14, 16, 10)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.25)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style())
	panel.anchor_left = 0.06
	panel.anchor_right = 0.94
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	# The text's minimum height grows when a long localized prompt wraps.
	# Keep the entire box above its bottom inset rather than extending below
	# the display (including the irreversible New Game+ warning).
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_top = -132
	panel.offset_bottom = -12
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	portrait = Portrait.new()
	portrait.square = true
	portrait.custom_minimum_size = Vector2(98, 98)    # (v0.28) 88 -> 98 for the painted portraits; the panel's inner height is ~100
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	text_l = UI.label("", 16, UI.CREAM)
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_l.custom_minimum_size = Vector2(0, 64)
	col.add_child(text_l)
	hint_l = UI.label("", 11, UI.MUTED)
	col.add_child(hint_l)
	# the name sits on a tab across the panel's top edge
	name_tab = PanelContainer.new()
	name_tab.add_theme_stylebox_override("panel", UI.box(Color(0.24, 0.17, 0.09, 1), UI.GOLD, 2, 9, 12, 4))
	name_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_tab)
	name_l = UI.label("", 14, UI.GOLD_HI)
	name_l.add_theme_font_override("font", UI.font_bold)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_tab.add_child(name_row)
	page_badge = TextureRect.new()
	page_badge.custom_minimum_size = Vector2(26, 26)
	page_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	page_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marks := AtlasTexture.new()
	marks.atlas = PAGE_MARKS
	marks.region = Rect2(0, 0, PAGE_MARK_SIZE, PAGE_MARK_SIZE)
	marks.filter_clip = true
	page_badge.texture = marks
	page_badge.hide()
	name_row.add_child(page_badge)
	name_row.add_child(name_l)
	arrow = Control.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.size = Vector2(16, 12)
	arrow.draw.connect(_draw_arrow)
	add_child(arrow)
	# Container minimum sizes settle after localization and a safe-area/scale
	# change. Keep the name tab and scrollable choices attached to the actual
	# grown panel, not the original 132-pixel anchor.
	panel.item_rect_changed.connect(_place_tab)

func open(who: String, ls: Array, sheet := "", page_ids := PackedInt32Array()) -> void:
	if ls.is_empty():
		return
	conversation_serial += 1
	_choice_finger = -1
	if _choice_scroll:
		_choice_scroll.hide()
	speaker = who
	look = sheet
	lines = ls
	_page_mark_ids = page_ids if page_ids.size() == ls.size() else PackedInt32Array()
	idx = 0
	visible = true
	get_tree().paused = true
	_block_until = Time.get_ticks_msec() + 250
	portrait.visible = sheet != ""
	if sheet != "" and portrait.show_art(sheet):
		pass                                   # (v0.28) a painted portrait
	elif sheet.begins_with("hero:"):
		# (v0.24) Rostam, Siavash, Gordafarid: "hero:<sheet>:<look>"
		var hs: PackedStringArray = sheet.substr(5).split(":")
		portrait.show_sheet("heroes", hs[0], hs[1] if hs.size() > 1 else "")
	elif sheet != "":
		portrait.show_sheet("npcs", sheet)
	# (v0.26, the critic: "his body is a shade, his portrait is alive") Jamshid's face is as pale as he stands in Zabol
	if portrait.face:
		# (v0.28) his painted portrait is a shade already: no tint on it
		portrait.face.modulate = Color(0.78, 0.9, 1.0, 0.72) if sheet == "brann" and portrait.art_facing == 0 else Color.WHITE
	_render()
	Sfx.play("talk")

func _render() -> void:
	var fa := Game.lang == "fa"
	var dir := Control.LAYOUT_DIRECTION_RTL if fa else Control.LAYOUT_DIRECTION_LTR
	panel.layout_direction = dir
	# (v0.28) a painted face turns toward the text: the portrait sits on the right in Persian, on the left in English
	portrait.mirror = portrait.art_facing == (1 if fa else -1)
	portrait.face.queue_redraw()
	text_l.text_direction = Control.TEXT_DIRECTION_RTL if fa else Control.TEXT_DIRECTION_LTR
	# (v0.27, UX: "every Persian line starts at the far left, away from the portrait") inside an RTL panel a Label's
	# LEFT/RIGHT already mean start/end: the line starts next to the portrait, the page count sits at the end
	text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_l.text = speaker
	text_l.text = str(lines[idx])
	var page_id := _page_mark_ids[idx] if idx < _page_mark_ids.size() else 0
	page_badge.visible = page_id >= 1 and page_id <= 3
	name_tab.layout_direction = dir if page_badge.visible else Control.LAYOUT_DIRECTION_INHERITED
	if page_badge.visible:
		(page_badge.texture as AtlasTexture).region = Rect2((page_id - 1) * PAGE_MARK_SIZE, 0,
			PAGE_MARK_SIZE, PAGE_MARK_SIZE)
	_chars = 0.0
	text_l.visible_characters = 0
	hint_l.text = Game.num("%d / %d" % [idx + 1, lines.size()]) if lines.size() > 1 else ""
	await get_tree().process_frame
	_place_tab()

func _place_tab() -> void:
	name_tab.reset_size()
	var pr := panel.get_rect()
	var x: float = pr.end.x - name_tab.size.x - 24.0 if Game.lang == "fa" else pr.position.x + 24.0
	name_tab.position = Vector2(x, pr.position.y - name_tab.size.y * 0.6)
	_layout_choices()

func _process(dt: float) -> void:
	if not visible:
		return
	var total := text_l.get_total_character_count()
	if _chars < total:
		_chars += dt * CPS
		text_l.visible_characters = int(_chars)
	else:
		text_l.visible_characters = -1
	var pr := panel.get_rect()
	var bob := 2.5 * sin(Time.get_ticks_msec() / 160.0)
	var fa := Game.lang == "fa"
	var ax: float = pr.position.x + 20.0 if fa else pr.end.x - 36.0
	if not hint_l.text.is_empty():
		# The page count and arrow share the trailing edge in both layouts.
		# Keep the entire arrow just inside the page count, not over its digits.
		var count_rect := get_global_transform().affine_inverse() * hint_l.get_global_rect()
		var count_width := hint_l.get_minimum_size().x
		ax = count_rect.position.x + count_width + 8.0 if fa else count_rect.end.x - count_width - arrow.size.x - 8.0
	arrow.position = Vector2(ax, pr.end.y - 22.0 + bob)
	# Choice menus must not show a continue arrow that cannot be used.
	arrow.visible = not choosing() and typing_done()
	arrow.queue_redraw()

func typing_done() -> bool:
	return text_l.visible_characters == -1 or text_l.visible_characters >= text_l.get_total_character_count()

func _draw_arrow() -> void:
	arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(16, 0), Vector2(8, 10)]), UI.GOLD_HI)

## the speaker says one line and the hero picks an answer. options: [{label, ok (bool), note}] -> emits chosen(i)
func choose(who: String, text: String, options: Array, sheet := "") -> void:
	open(who, [text], sheet)
	_chars = 99999.0
	text_l.visible_characters = -1
	if _choice_box == null:
		_choice_scroll = ScrollContainer.new()
		_choice_scroll.name = "DialogueChoices"
		_choice_scroll.anchor_left = 0.06
		_choice_scroll.anchor_right = 0.94
		_choice_scroll.anchor_top = 1.0
		_choice_scroll.anchor_bottom = 1.0
		_choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_choice_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		_choice_scroll.follow_focus = true
		_choice_scroll.scroll_deadzone = 10
		add_child(_choice_scroll)
		_choice_box = VBoxContainer.new()
		_choice_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_choice_box.add_theme_constant_override("separation", 5)
		_choice_scroll.add_child(_choice_box)
		resized.connect(_layout_choices)
	for c in _choice_box.get_children():
		_choice_box.remove_child(c)
		c.queue_free()
	_choice_scroll.layout_direction = Control.LAYOUT_DIRECTION_RTL if Game.lang == "fa" else Control.LAYOUT_DIRECTION_LTR
	for i in options.size():
		var o: Dictionary = options[i]
		var b := Button.new()
		var ok: bool = bool(o.get("ok", true))
		b.text = str(o.get("label", "")) + ("" if ok or str(o.get("note", "")) == "" else "  —  " + str(o["note"]))
		b.disabled = not ok
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("normal", UI.box(Color(UI.INK, 0.96), UI.GOLD if ok else Color(UI.MUTED, 0.5), 2, 10, 12, 6))
		b.add_theme_stylebox_override("hover", UI.box(Color(0.25, 0.18, 0.1, 0.98), UI.GOLD_HI, 2, 10, 12, 6))
		b.add_theme_stylebox_override("pressed", UI.box(Color(0.35, 0.25, 0.12, 1.0), UI.GOLD_HI, 2, 10, 12, 6))
		b.add_theme_stylebox_override("disabled", UI.box(Color(0.08, 0.06, 0.05, 0.9), Color(UI.MUTED, 0.5), 1, 10, 12, 6))
		b.add_theme_color_override("font_color", UI.CREAM)
		b.add_theme_color_override("font_disabled_color", UI.MUTED)
		b.pressed.connect(_pick.bind(i))
		_choice_box.add_child(b)
	_choice_scroll.show()
	_layout_choices()
	_choice_scroll.set_deferred("scroll_vertical", 0)
	arrow.visible = false

## Preserve the touch-target size. Only a list that cannot fit above the prompt scrolls.
func _layout_choices() -> void:
	if not choosing():
		return
	var bottom := minf(size.y - 164.0, name_tab.position.y - 6.0)
	var height := minf(_choice_box.get_combined_minimum_size().y, maxf(0.0, bottom - 8.0))
	_choice_scroll.offset_top = bottom - height - size.y
	_choice_scroll.offset_bottom = bottom - size.y

func _pick(i: int) -> void:
	if Time.get_ticks_msec() < _block_until:
		return
	_choice_scroll.hide()
	visible = false
	get_tree().paused = false
	Sfx.play("ui")
	chosen.emit(i)

func choosing() -> bool:
	return _choice_scroll != null and _choice_scroll.visible

func advance() -> void:
	if choosing():
		return
	if Time.get_ticks_msec() < _block_until:
		return
	_block_until = Time.get_ticks_msec() + 160
	if not typing_done():
		_chars = 99999.0
		text_l.visible_characters = -1
		return
	idx += 1
	if idx >= lines.size():
		visible = false
		get_tree().paused = false
		finished.emit()
		return
	Sfx.play("talk")
	_render()

## tests and scripted scenes: jump straight to the next line
func skip_typing() -> void:
	_chars = 99999.0
	text_l.visible_characters = -1

## Godot 4.7.2 ScrollContainer drags through mouse input; a choice Button can consume
## the emulated press. Own the native finger gesture only while choices overflow.
func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or not choosing() or not _choice_scroll.get_v_scroll_bar().visible:
		_choice_finger = -1
		return
	if not (ev is InputEventMouse or ev is InputEventScreenTouch or ev is InputEventScreenDrag):
		return
	var local: Vector2 = _choice_scroll.get_global_transform_with_canvas().affine_inverse() * ev.position
	var inside := Rect2(Vector2.ZERO, _choice_scroll.size).has_point(local)
	if ev.device == InputEvent.DEVICE_ID_EMULATION:
		# Touch-generated mouse events precede their native touch counterparts.
		if ev is InputEventMouse and (inside or _choice_finger >= 0):
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and inside:
			if _choice_finger < 0:
				_choice_finger = ev.index
				_choice_touch_start = local
				_choice_touch_scroll = _choice_scroll.scroll_vertical
				_choice_touch_dragged = false
			get_viewport().set_input_as_handled()
		elif not ev.pressed and ev.index == _choice_finger:
			_choice_finger = -1
			get_viewport().set_input_as_handled()
			if ev.canceled or _choice_touch_dragged or not inside or local.distance_to(_choice_touch_start) > _choice_scroll.scroll_deadzone:
				return
			var bar := _choice_scroll.get_v_scroll_bar()
			var press: Vector2 = _choice_scroll.get_global_transform_with_canvas() * _choice_touch_start
			if _choice_view_hit(bar, ev.position) or _choice_view_hit(bar, press):
				return
			for i in _choice_box.get_child_count():
				var row := _choice_box.get_child(i) as Button
				if not row.disabled and _choice_view_hit(row, ev.position) and _choice_view_hit(row, press):
					_pick(i)
					return
	elif ev is InputEventScreenDrag and ev.index == _choice_finger:
		var offset := local - _choice_touch_start
		if offset.length() > _choice_scroll.scroll_deadzone:
			_choice_touch_dragged = true
		if _choice_touch_dragged:
			_choice_scroll.scroll_vertical = _choice_touch_scroll - roundi(offset.y)
		get_viewport().set_input_as_handled()

func _choice_view_hit(control: Control, point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, control.size).has_point(control.get_global_transform_with_canvas().affine_inverse() * point)

func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventScreenTouch and ev.pressed) or (
		ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	):
		advance()
		accept_event()

func _unhandled_input(ev: InputEvent) -> void:
	if visible and (ev.is_action_pressed("attack") or ev.is_action_pressed("interact")):
		advance()
		get_viewport().set_input_as_handled()
