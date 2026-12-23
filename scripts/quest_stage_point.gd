extends Node2D
## A scene-authored shared-map mission point. The scene owns its position,
## glyph, label and touch affordance. Game owns availability, progression
## and saves; this presentation component holds no duplicate quest state.

const Fx = preload("res://scripts/fx/fx.gd")

@export var stage_map_key := ""
@export var stage_point_id := ""
@export var stage_key := ""
@export var stage_kind := ""

func prepare_stage(map_key: String, point: Dictionary) -> bool:
	var point_id := str(point.get("id", ""))
	var expected := Vector2(float(point.get("x", 0)), float(point.get("y", 0)))
	if stage_map_key != map_key or stage_point_id != point_id or stage_kind != str(point.get("kind", "")) or stage_key.is_empty() or not position.is_equal_approx(expected):
		return false
	var glyph := get_node_or_null("QuestGlyph") as Node2D
	var label := get_node_or_null("NamePlate") as Label
	var hint := get_node_or_null("TalkHint") as Node2D
	if glyph == null or label == null or hint == null or label.text != str(point.get("title_en", point_id)):
		return false
	add_to_group("quest_points")
	add_to_group("npcs")
	set_meta("id", "quest_point")
	set_meta("point_id", point_id)
	set_meta("name_en", str(point.get("title_en", "Story clue")))
	set_meta("title_fa", str(point.get("title_fa", "نشانهٔ داستانی")))
	set_meta("map_key", map_key)
	set_meta("stage_key", stage_key)
	glyph.draw.connect(_draw_wolf_trail_point.bind(glyph, point_id) if stage_kind == "hom_wolf_trail" else _draw_quest_point.bind(glyph))
	label.text = Game.t(str(point.get("title_en", point_id)), str(point.get("title_fa", point_id)))
	label.add_theme_font_override("font", UI.font_bold)
	label.add_theme_stylebox_override("normal", UI.box(Color(0.06, 0.04, 0.03, 0.55), Color(UI.GOLD, 0.35), 1, 7, 6))
	label.reset_size()
	label.position = Vector2(-label.size.x * 0.5, -62)
	hint.draw.connect(_draw_talk_hint.bind(hint))
	Fx.shadow_for(self, 22, 12, 0.28)
	return true

func _draw_talk_hint(h: Node2D) -> void:
	h.draw_circle(Vector2(0, 1.5), 9.5, Color(0, 0, 0, 0.45))
	h.draw_circle(Vector2.ZERO, 9.0, Color(0.98, 0.94, 0.84))
	h.draw_colored_polygon(PackedVector2Array([Vector2(-3, 7), Vector2(3, 7), Vector2(-4, 12)]), Color(0.98, 0.94, 0.84))
	for i in 3:
		h.draw_circle(Vector2(-4 + i * 4, 0), 1.3, Color(0.3, 0.2, 0.1))

func _draw_quest_point(glyph: Node2D) -> void:
	var pulse := 0.8 + 0.2 * sin(Time.get_ticks_msec() / 280.0)
	glyph.draw_circle(Vector2(0, 1.5), 12.0, Color(0, 0, 0, 0.4))
	glyph.draw_circle(Vector2.ZERO, 10.5, Color(0.14, 0.09, 0.05, 0.95))
	glyph.draw_arc(Vector2.ZERO, 10.5, 0.0, TAU, 32, Color(UI.GOLD, pulse), 2.0, true)
	glyph.draw_colored_polygon(PackedVector2Array([Vector2(0, -6), Vector2(5, 0), Vector2(0, 6), Vector2(-5, 0)]), Color(UI.GOLD_HI, pulse))

## The choice reads in shape and text even in reduced FX or monochrome.
func _draw_wolf_trail_point(glyph: Node2D, id: String) -> void:
	var ink := Color8(235, 238, 222)
	glyph.draw_circle(Vector2.ZERO, 12.0, Color8(35, 41, 46, 235))
	if id == "hom_bank_cairn":
		for row in 3:
			var width := 15.0 - 4.0 * float(row)
			glyph.draw_rect(Rect2(-width * 0.5, 6.0 - 5.0 * row, width, 3.0), ink)
		return
	glyph.draw_circle(Vector2(0, 3), 4.8, ink, true, -1.0, true)
	for x in [-6.0, -2.0, 2.0, 6.0]:
		var y := -3.0 - (1.0 if absf(x) < 3.0 else 0.0)
		glyph.draw_circle(Vector2(x, y), 1.75, ink, true, -1.0, true)
		if id == "hom_tracks_fresh":
			glyph.draw_line(Vector2(x, y - 1.0), Vector2(x, y - 4.0), ink, 1.1, true)
