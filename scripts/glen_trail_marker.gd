extends Node2D
## A permanent, non-interactive waymark independent of quest progression.
## The two direction arrows are geometry, not bidi text, so they cannot
## reverse when switching to Persian.
@onready var panel: PanelContainer = $RoutePlaque
@onready var east: Label = $RoutePlaque/Routes/East/Caption
@onready var west: Label = $RoutePlaque/Routes/West/Caption

func _ready() -> void:
	panel.add_theme_stylebox_override("panel", UI.box(Color(0.10, 0.075, 0.05, 0.96), UI.GOLD, 1, 6, 6))
	for label in [east, west]:
		label.add_theme_font_override("font", UI.font_bold)
	$RoutePlaque/Routes/East/Arrow.draw.connect(_draw_arrow.bind($RoutePlaque/Routes/East/Arrow, true))
	$RoutePlaque/Routes/West/Arrow.draw.connect(_draw_arrow.bind($RoutePlaque/Routes/West/Arrow, false))
	Game.lang_changed.connect(_refresh_locale)
	_refresh_locale()

func _refresh_locale() -> void:
	east.text = Game.t("Stone Sluice Storehouse (optional)", "انبار آب‌بند سنگی (اختیاری)")
	west.text = Game.t("Forest return", "بازگشت به جنگل")
	for label in [east, west]:
		label.text_direction = Control.TEXT_DIRECTION_RTL if Game.lang == "fa" else Control.TEXT_DIRECTION_LTR
	# Fit exactly to both localized rows; set the centered plaque above
	# the painted post. The map scene owns position/children.
	panel.reset_size()
	panel.position = Vector2(-panel.size.x * 0.5, -panel.size.y - 47.0)

func _draw_arrow(area: Control, right: bool) -> void:
	var c := area.size * 0.5
	var d := 1.0 if right else -1.0
	var col := UI.GOLD_HI
	area.draw_line(c + Vector2(-7.0 * d, 0), c + Vector2(6.0 * d, 0), col, 2.0, true)
	area.draw_colored_polygon(PackedVector2Array([
		c + Vector2(8.0 * d, 0),
		c + Vector2(2.0 * d, -5.0),
		c + Vector2(2.0 * d, 5.0),
	]), col)
