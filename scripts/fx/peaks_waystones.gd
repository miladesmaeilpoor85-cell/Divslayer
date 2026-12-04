extends Node2D
## Static landmarks on the Ashen Peaks route, drawn below the actors.

const SHADOW := Color(0.10, 0.07, 0.08, 0.60)
const ROCK_DARK := Color("#3d383d")
const ROCK_SIDE := Color("#595056")
const ROCK_TOP := Color("#837676")
const ROCK_EDGE := Color("#ada095")
const CARVING := Color("#c1ab96")
const PATINA := Color("#59777a")
const CANOPY := Color("#737284")

var _entry: Vector2
var _shelter: Vector2
var _gate: Vector2
var _configured := false
var _gate_latched := false


func setup(entry: Vector2, shelter: Vector2, gate: Vector2) -> void:
	_entry = entry
	_shelter = shelter
	_gate = gate
	_configured = true
	name = "PeaksWaystones"
	z_index = -3
	queue_redraw()


func set_gate_latched(latched: bool) -> void:
	if _gate_latched == latched:
		return
	_gate_latched = latched
	queue_redraw()


func _draw() -> void:
	if not _configured:
		return
	draw_set_transform(_entry)
	_draw_carved_slab()
	draw_set_transform(_shelter)
	_draw_cairn()
	draw_set_transform(_gate)
	_draw_pavilion()
	draw_set_transform(Vector2.ZERO)


func _face(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _draw_carved_slab() -> void:
	_face([Vector2(-40, 4), Vector2(-30, -10), Vector2(26, -9), Vector2(29, 7),
		Vector2(15, 13), Vector2(-29, 12)], SHADOW)
	_face([Vector2(-40, -8), Vector2(-36, -22), Vector2(17, -25), Vector2(28, -18),
		Vector2(25, 4), Vector2(14, 8), Vector2(-34, 6)], ROCK_DARK)
	_face([Vector2(-40, -8), Vector2(-36, -22), Vector2(-23, -29), Vector2(16, -29),
		Vector2(28, -18), Vector2(20, -3), Vector2(-28, -2)], ROCK_TOP)
	_face([Vector2(-32, -11), Vector2(-28, -20), Vector2(-18, -25), Vector2(13, -25),
		Vector2(21, -19), Vector2(16, -7), Vector2(-23, -6)], ROCK_SIDE)
	draw_line(Vector2(-36, -22), Vector2(-23, -29), ROCK_EDGE, 2.0, true)
	draw_line(Vector2(-23, -29), Vector2(16, -29), ROCK_EDGE, 2.0, true)

	# Original relief of Rostam and the boulder, inspired by Shahnameh, Kay Kavus, section 16.
	# Visual reference: Fitzwilliam, "The King of Mazandaran turns himself into a rock" (no. 35).
	_face([Vector2(-6, -23), Vector2(3, -29), Vector2(13, -27), Vector2(17, -22),
		Vector2(13, -17), Vector2(4, -18), Vector2(-5, -17)], ROCK_DARK)
	_face([Vector2(-4, -24), Vector2(3, -28), Vector2(12, -26), Vector2(15, -22),
		Vector2(10, -20), Vector2(3, -22), Vector2(-5, -20)], CARVING)
	draw_circle(Vector2(-10, -22), 3.5, CARVING, true, -1.0, true)
	_face([Vector2(-14, -18), Vector2(-10, -20), Vector2(-5, -17), Vector2(-2, -11),
		Vector2(-11, -9), Vector2(-17, -11)], CARVING)
	draw_polyline(PackedVector2Array([Vector2(-8, -16), Vector2(1, -16), Vector2(6, -22)]), CARVING, 3.0, true)
	draw_polyline(PackedVector2Array([Vector2(-12, -11), Vector2(-17, -6), Vector2(-23, -6)]), CARVING, 3.1, true)
	draw_polyline(PackedVector2Array([Vector2(-7, -11), Vector2(0, -6), Vector2(6, -6)]), CARVING, 3.1, true)
	draw_line(Vector2(-32, -3), Vector2(14, -4), PATINA, 3.0, true)


func _draw_cairn() -> void:
	_face([Vector2(-26, 5), Vector2(-20, -7), Vector2(21, -6), Vector2(28, 4),
		Vector2(20, 10), Vector2(-18, 11)], SHADOW)
	_face([Vector2(-25, 1), Vector2(-20, -9), Vector2(20, -10), Vector2(25, 0),
		Vector2(19, 7), Vector2(-18, 7)], ROCK_DARK)
	_face([Vector2(-24, -2), Vector2(-18, -10), Vector2(19, -11), Vector2(23, -3),
		Vector2(15, 2), Vector2(-17, 3)], ROCK_TOP)
	_face([Vector2(-16, -7), Vector2(-12, -16), Vector2(12, -19), Vector2(18, -12),
		Vector2(16, -6), Vector2(-10, -3)], ROCK_SIDE)
	_face([Vector2(-14, -11), Vector2(-8, -17), Vector2(12, -19), Vector2(16, -14),
		Vector2(12, -10), Vector2(-9, -8)], PATINA)
	_face([Vector2(-10, -16), Vector2(-6, -23), Vector2(3, -27), Vector2(10, -23),
		Vector2(10, -17), Vector2(2, -14)], ROCK_DARK)
	_face([Vector2(-8, -18), Vector2(-5, -23), Vector2(3, -27), Vector2(9, -23),
		Vector2(6, -19), Vector2(0, -17)], ROCK_EDGE)


func _draw_pavilion() -> void:
	# The paired stone jambs and peaked canopy leave the route legible through the open center.
	_face([Vector2(-46, 6), Vector2(-31, -8), Vector2(25, -9), Vector2(30, 8),
		Vector2(18, 14), Vector2(-36, 15)], SHADOW)
	_face([Vector2(-40, 1), Vector2(-34, -8), Vector2(25, -8), Vector2(29, 2),
		Vector2(25, 7), Vector2(-34, 7)], ROCK_SIDE)
	draw_line(Vector2(-22, 3), Vector2(11, 3), ROCK_EDGE, 2.1, true)
	_face([Vector2(-41, 5), Vector2(-37, -31), Vector2(-26, -32), Vector2(-23, 3),
		Vector2(-29, 8)], ROCK_DARK)
	_face([Vector2(-38, 1), Vector2(-34, -29), Vector2(-29, -29), Vector2(-28, 3)], ROCK_TOP)
	_face([Vector2(14, 3), Vector2(16, -31), Vector2(25, -30), Vector2(30, 5),
		Vector2(24, 9)], ROCK_DARK)
	_face([Vector2(18, 3), Vector2(20, -28), Vector2(24, -26), Vector2(26, 3)], ROCK_TOP)
	_face([Vector2(-44, -30), Vector2(-30, -41), Vector2(-5, -53), Vector2(19, -42),
		Vector2(31, -30), Vector2(25, -22), Vector2(14, -30), Vector2(-5, -36),
		Vector2(-24, -29), Vector2(-36, -23)], ROCK_DARK)
	_face([Vector2(-43, -30), Vector2(-29, -42), Vector2(-5, -53), Vector2(20, -43),
		Vector2(31, -30), Vector2(14, -36), Vector2(-5, -42), Vector2(-25, -35)], CANOPY)
	draw_polyline(PackedVector2Array([Vector2(-43, -30), Vector2(-29, -42), Vector2(-5, -53),
		Vector2(20, -43), Vector2(31, -30)]), ROCK_EDGE, 2.1, true)
	draw_line(Vector2(-5, -51), Vector2(-5, -43), ROCK_EDGE, 2.4, true)
	draw_line(Vector2(-35, -14), Vector2(-29, -16), PATINA, 3.1, true)
	draw_line(Vector2(20, -16), Vector2(24, -13), PATINA, 3.1, true)
	if _gate_latched:
		_face([Vector2(-23, -5), Vector2(15, -5), Vector2(17, -1), Vector2(15, 5),
			Vector2(-23, 5), Vector2(-24, 0)], ROCK_DARK)
		_face([Vector2(-23, -5), Vector2(15, -5), Vector2(17, -1),
			Vector2(-24, -1)], ROCK_EDGE)
		draw_line(Vector2(-23, 1), Vector2(15, 1), CANOPY, 3.0, true)
