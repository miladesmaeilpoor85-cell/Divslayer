class_name FloatTextPool
extends Node2D
## Zero-allocation pooled floating combat text for GL Compatibility mobile targets.
## Replaces per-hit Node2D + Label + Tween allocation with RTL/BiDi-safe Persian formatting
## and anti-overlap staggering for 854x400 screens.

const _PERSIAN_DIGITS: PackedStringArray = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]
const _LRI: String = "\u2066"
const _PDI: String = "\u2069"

@export_range(8, 64) var pool_size: int = 24
@export var drift_distance: float = 28.0
@export var lifetime: float = 0.85
@export var fade_delay: float = 0.45
@export var pop_duration: float = 0.14
@export var stagger_radius: float = 22.0
@export var stagger_step_y: float = 13.0

var _labels: Array[Label] = []
var _active: PackedByteArray = PackedByteArray()
var _elapsed: PackedFloat32Array = PackedFloat32Array()
var _base_pos: PackedVector2Array = PackedVector2Array()
var _start_scale: PackedFloat32Array = PackedFloat32Array()
var _cursor: int = 0
var _active_count: int = 0
var _cached_font: Font = null


func _ready() -> void:
	z_index = 50
	_build_pool()
	set_process(false)


func set_font(font: Font) -> void:
	_cached_font = font
	for lbl: Label in _labels:
		if is_instance_valid(lbl):
			lbl.add_theme_font_override(&"font", _cached_font if _cached_font != null else ThemeDB.fallback_font)


func spawn(
	world_pos: Vector2,
	raw_text: String,
	color: Color = Color.WHITE,
	big: bool = false,
	is_rtl: bool = true,
) -> void:
	if _labels.is_empty():
		_build_pool()

	var idx: int = _acquire_slot()
	var lbl: Label = _labels[idx]
	if not is_instance_valid(lbl):
		return

	var final_pos: Vector2 = _apply_anti_overlap(world_pos)
	final_pos.x += randf_range(-5.0, 5.0)

	lbl.text = format_combat_text(raw_text, is_rtl)
	lbl.text_direction = Control.TEXT_DIRECTION_RTL if is_rtl else Control.TEXT_DIRECTION_LTR
	lbl.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_rtl else Control.LAYOUT_DIRECTION_LTR
	lbl.add_theme_font_size_override(&"font_size", 16 if big else 12)
	lbl.add_theme_color_override(&"font_color", color)
	lbl.position = final_pos - lbl.pivot_offset
	lbl.scale = Vector2.ONE * (1.45 if big else 1.30)
	lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
	lbl.visible = true

	if _active[idx] == 0:
		_active[idx] = 1
		_active_count += 1
	_elapsed[idx] = 0.0
	_base_pos[idx] = final_pos
	_start_scale[idx] = 1.45 if big else 1.30
	set_process(true)


func clear_all() -> void:
	for i: int in range(_labels.size()):
		_active[i] = 0
		_elapsed[i] = 0.0
		if is_instance_valid(_labels[i]):
			_labels[i].visible = false
	_active_count = 0
	set_process(false)


func _process(delta: float) -> void:
	if _active_count <= 0:
		set_process(false)
		return

	var inv_life: float = 1.0 / maxf(lifetime, 0.01)
	var fade_span: float = maxf(lifetime - fade_delay, 0.01)
	var pop_inv: float = 1.0 / maxf(pop_duration, 0.01)

	for i: int in range(_labels.size()):
		if _active[i] == 0:
			continue
		var lbl: Label = _labels[i]
		if not is_instance_valid(lbl):
			_active[i] = 0
			_active_count -= 1
			continue

		var t: float = _elapsed[i] + delta
		_elapsed[i] = t

		if t >= lifetime:
			_active[i] = 0
			_active_count -= 1
			lbl.visible = false
			continue

		var u: float = clampf(t * inv_life, 0.0, 1.0)
		var ease_out_quad: float = 1.0 - (1.0 - u) * (1.0 - u)
		lbl.position = (_base_pos[i] + Vector2(0.0, -drift_distance * ease_out_quad)) - lbl.pivot_offset

		if t < pop_duration:
			var p: float = clampf(t * pop_inv, 0.0, 1.0)
			var s: float = lerpf(_start_scale[i], 1.0, 1.0 - (1.0 - p) * (1.0 - p))
			lbl.scale = Vector2(s, s)
		elif lbl.scale.x != 1.0:
			lbl.scale = Vector2.ONE

		if t > fade_delay:
			lbl.modulate.a = 1.0 - clampf((t - fade_delay) / fade_span, 0.0, 1.0)


func _build_pool() -> void:
	_labels.clear()
	_active.resize(pool_size)
	_elapsed.resize(pool_size)
	_base_pos.resize(pool_size)
	_start_scale.resize(pool_size)

	var font_to_use: Font = _cached_font if _cached_font != null else ThemeDB.fallback_font
	for i: int in range(pool_size):
		var lbl: Label = Label.new()
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size = Vector2(200.0, 24.0)
		lbl.size = Vector2(200.0, 24.0)
		lbl.pivot_offset = Vector2(100.0, 12.0)
		lbl.add_theme_font_override(&"font", font_to_use)
		lbl.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		lbl.add_theme_constant_override(&"outline_size", 4)
		add_child(lbl)

		_labels.append(lbl)
		_active[i] = 0
		_elapsed[i] = 0.0
		_base_pos[i] = Vector2.ZERO
		_start_scale[i] = 1.0


func _acquire_slot() -> int:
	var count: int = _labels.size()
	for step: int in range(count):
		var candidate: int = (_cursor + step) % count
		if _active[candidate] == 0:
			_cursor = (candidate + 1) % count
			return candidate
	var recycled: int = _cursor
	_cursor = (_cursor + 1) % count
	return recycled


func _apply_anti_overlap(origin: Vector2) -> Vector2:
	var adjusted: Vector2 = origin
	var r_sq: float = stagger_radius * stagger_radius
	var bumps: int = 0
	for i: int in range(_labels.size()):
		if _active[i] == 0 or _elapsed[i] > 0.22:
			continue
		if _base_pos[i].distance_squared_to(adjusted) < r_sq:
			bumps += 1
			adjusted.y -= stagger_step_y
			if bumps >= 3:
				break
	return adjusted


static func format_combat_text(raw_text: String, to_persian: bool) -> String:
	if not to_persian:
		return raw_text
	var out: String = ""
	var i: int = 0
	var length: int = raw_text.length()
	while i < length:
		var ch: String = raw_text[i]
		if (ch == "-" or ch == "+") and i + 1 < length and _is_ascii_digit(raw_text[i + 1]):
			var token: String = ch
			i += 1
			while i < length and (_is_ascii_digit(raw_text[i]) or raw_text[i] == "." or raw_text[i] == "%"):
				var d: String = raw_text[i]
				token += _PERSIAN_DIGITS[d.unicode_at(0) - 48] if _is_ascii_digit(d) else d
				i += 1
			out += _LRI + token + _PDI
		elif _is_ascii_digit(ch):
			out += _PERSIAN_DIGITS[ch.unicode_at(0) - 48]
			i += 1
		else:
			out += ch
			i += 1
	return out


static func _is_ascii_digit(ch: String) -> bool:
	var code: int = ch.unicode_at(0)
	return code >= 48 and code <= 57
