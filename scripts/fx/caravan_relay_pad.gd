extends Node2D
## A visual-only destination/scale mat. It neither blocks nor authorizes
## interactions: the relay controller and player distance own that state.
## Mode-specific floor glyphs (up / scales / down / completed) also differ in shape.

var mode := "inactive"
var variant := "provisions"

func _ready() -> void:
	z_index = -2
	queue_redraw()

func set_mode(value: String) -> void:
	mode = value
	queue_redraw()

func set_variant(value: String) -> void:
	variant = value
	queue_redraw()

func _draw() -> void:
	var active := mode != "inactive"
	var alpha := 1.0 if active else 0.42
	var ink := Color(0.84, 0.72, 0.48, alpha * 0.95)
	if mode == "weigh":
		ink = Color(0.65, 0.84, 0.86, alpha * 0.95)
	elif mode == "destination" or mode == "delivered":
		ink = Color(0.73, 0.86, 0.63, alpha * 0.95)
	var outer := PackedVector2Array([
		Vector2(-21,-22),Vector2(21,-22),Vector2(28,-15),Vector2(28,11),
		Vector2(21,18),Vector2(-21,18),Vector2(-28,11),Vector2(-28,-15)
	])
	draw_colored_polygon(outer, Color(0.16, 0.13, 0.10, alpha * 0.34))
	var closed := outer.duplicate()
	closed.append(outer[0])
	draw_polyline(closed, Color(0.13, 0.10, 0.07, alpha * 0.70), 3.0, true)
	draw_polyline(closed, ink, 1.35, true)
	# Four short inlaid corners provide readability on busy background without
	# making the pad look like a solid wall.
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var p := Vector2(21.0*x, 16.0*y - 2)
			draw_polyline(PackedVector2Array([p+Vector2(-5*x,0),p,p+Vector2(0,-5*y)]), ink, 2.0, true)
	match mode:
		"source":
			_draw_arrow(Vector2(0,-2), true, ink)
		"weigh":
			_draw_scale(ink)
		"destination":
			_draw_arrow(Vector2(0,-2), false, ink)
		"delivered":
			draw_polyline(PackedVector2Array([Vector2(-9,6),Vector2(-2,13),Vector2(10,1)]),ink,2.4,true)
		_:
			# Quiet inactive marker, no action arrow.
			draw_circle(Vector2(0,-2),3.0,ink,false,1.3,true)

func _draw_arrow(c: Vector2, up: bool, ink: Color) -> void:
	var d := -1.0 if up else 1.0
	draw_line(c+Vector2(0,-8*d),c+Vector2(0,8*d),ink,2.0,true)
	draw_polyline(PackedVector2Array([c+Vector2(-6,2*d),c+Vector2(0,8*d),c+Vector2(6,2*d)]),ink,2.0,true)
	draw_line(c+Vector2(-8,-11*d),c+Vector2(8,-11*d),ink,1.3,true)

func _draw_scale(ink: Color) -> void:
	draw_line(Vector2(0,-12),Vector2(0,9),ink,2.0,true)
	draw_line(Vector2(-8,9),Vector2(8,9),ink,2.0,true)
	draw_line(Vector2(-12,-7),Vector2(12,-7),ink,1.7,true)
	for x in [-10.0,10.0]:
		draw_polyline(PackedVector2Array([Vector2(x,-7),Vector2(x-5,3),Vector2(x+5,3),Vector2(x,-7)]),ink,1.3,true)
