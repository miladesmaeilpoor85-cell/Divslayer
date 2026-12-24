extends Node2D
## Presentation of the optional Forge heat circuit. Game owns the saved
## reservoir levels, gates and transaction; this scene has no puzzle copy.
const VALVES := [Vector2(480,800),Vector2(620,800),Vector2(760,800)]
const CONSOLE := Vector2(660,690)
var world: Node
var _labels: Array[Label] = []
var _console: Label
var _gate := false
var _display: Node2D

func setup(w: Node) -> void:
	world = w
	_display = get_node("HeatDisplay") as Node2D
	_display.draw.connect(_draw_heat)
	for i in 3:
		var label := Label.new()
		label.position = VALVES[i] + Vector2(-47,26)
		label.size = Vector2(94,16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UI.font_bold)
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_outline_color", Color(0.06,0.04,0.02))
		label.add_theme_constant_override("outline_size", 3)
		_display.add_child(label)
		_labels.append(label)
	_console = Label.new()
	_console.position = CONSOLE + Vector2(-78,24)
	_console.size = Vector2(156,16)
	_console.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_console.add_theme_font_override("font",UI.font_bold)
	_console.add_theme_font_size_override("font_size",12)
	_console.add_theme_color_override("font_outline_color",Color(0.06,0.04,0.02))
	_console.add_theme_constant_override("outline_size",3)
	_display.add_child(_console)
	Game.stats_changed.connect(refresh)
	Game.lang_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var now := Game.bellows_open()
	var changed := now != _gate
	_gate = now
	visible = _gate
	var levels: Array = Game.bellows_heat()
	var names: Array = ["A","B","C"] if Game.lang!="fa" else ["الف","ب","پ"]
	for i in 3:
		_labels[i].text = "%s  %s/4" % [names[i],Game.num(levels[i])] if Game.lang!="fa" else "%s  %s/۴" % [names[i],Game.num(levels[i])]
		_labels[i].add_theme_color_override("font_color",Color8(199,244,181) if levels[i]==2 else Color8(255,222,160))
	# At the console the far valve labels may be off-screen/behind HUD.
	# Always provide the compact local numeric readout as well.
	_console.text = Game.t("A%d B%d C%d | aim 2" % [levels[0],levels[1],levels[2]], "الف %s ب %s پ %s | هدف ۲" % [Game.num(levels[0]),Game.num(levels[1]),Game.num(levels[2])])
	if Game.bellows_solved():
		_console.text = Game.t("2 / 2 / 2 | claim", "۲ / ۲ / ۲ | پاداش")
	if Game.bellows_claimed():
		_console.text = Game.t("2 / 2 / 2 | settled", "۲ / ۲ / ۲ | تکمیل شد")
	_display.queue_redraw()
	if changed and _gate and not Game.bellows_claimed():
		world.tip("three_bellows", "Optional: balance the Three Bellows in the southern forge. Each valve moves one unit to the next chamber; aim for two in each.", "کار اختیاری: سه دمِ آهنگری در بخش جنوبی را متعادل کن؛ هر شیر یک واحد به مخزن بعدی می‌فرستد؛ هدف دو واحد در هر مخزن است.")
	if changed and is_instance_valid(world.ysort):
		world._refresh_quest_points()

## Keep translated meter text away from touch controls and make the live
## gauges real obstacles for the existing mobile clue-label placement.
func _fits_label(rect: Rect2, safe: Rect2, blockers: Array[Rect2]) -> bool:
	if not safe.encloses(rect):
		return false
	for blocker in blockers:
		if blocker.intersects(rect):
			return false
	return true

func layout_gauges(touch_blockers: Array[Rect2], safe: Rect2) -> Array[Rect2]:
	var obstacles: Array[Rect2] = []
	if not visible:
		return obstacles
	# Count cells are always world geometry, even when a far-off label
	# cannot be read; reserve their exact projected strip for NamePlates.
	var xf:=_display.get_global_transform_with_canvas()
	for p: Vector2 in VALVES:
		var cells: Rect2=xf*Rect2(p+Vector2(-31,9),Vector2(61,10))
		if safe.intersects(cells):
			obstacles.append(cells)
	for label: Label in _labels:
		var screen_rect: Rect2=label.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,label.size)
		label.visible=_fits_label(screen_rect,safe,touch_blockers)
		if label.visible:
			obstacles.append(screen_rect)
	# On narrow screens the long bilingual console text can touch the
	# left/right input disc. Prefer a small horizontal displacement at
	# the same physical station rather than hiding a nearby readout.
	var forbidden: Array[Rect2]=touch_blockers.duplicate()
	forbidden.append_array(obstacles)
	var console_preferred := CONSOLE+Vector2(-_console.size.x*0.5,24)
	var found := false
	for offset: Vector2 in [Vector2.ZERO,Vector2(-20,0),Vector2(20,0),Vector2(-40,0),Vector2(40,0),Vector2(0,-14),Vector2(0,-82)]:
		_console.position=console_preferred+offset
		var r: Rect2=_console.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,_console.size)
		if _fits_label(r,safe,forbidden):
			obstacles.append(r)
			found=true
			break
	_console.visible=found
	return obstacles

func _process(_dt: float) -> void:
	# Fight clear/restore can happen without stats_changed on that frame.
	if Game.bellows_open() != _gate:
		refresh()

func _draw_heat() -> void:
	var levels: Array = Game.bellows_heat()
	for i in 3:
		var p: Vector2 = VALVES[i]
		var ink := Color8(167,223,148,220) if levels[i]==2 else Color8(240,156,61,225)
		# Four square heat cells: quantity reads by shape, not just color.
		for j in 4:
			var r := Rect2(p + Vector2(-31+j*16,9),Vector2(13,10))
			_display.draw_rect(r,Color8(29,25,24,235))
			if j < int(levels[i]):
				_display.draw_rect(r.grow(-1),ink)
			_display.draw_rect(r,Color8(223,192,133,220),false,1.0)
		# Distinct flow directions follow the actual physical circuit.
		var a: Vector2 = p + Vector2(0,20)
		var b: Vector2 = VALVES[(i+1)%3] + Vector2(0,20)
		if i<2:
			var at := a.lerp(b,0.5)
			_display.draw_colored_polygon(PackedVector2Array([at+Vector2(-7,-5),at+Vector2(7,0),at+Vector2(-7,5)]),Color8(226,181,103,230))
		else:
			var at := a.lerp(b,0.5)+Vector2(-70,25)
			_display.draw_colored_polygon(PackedVector2Array([at+Vector2(7,-5),at+Vector2(-7,0),at+Vector2(7,5)]),Color8(226,181,103,230))
	var col := Color8(172,223,143,225) if Game.bellows_solved() else Color8(213,161,80,170)
	_display.draw_arc(CONSOLE,20.0,0.0,TAU,32,col,2.0,true)
	if Game.bellows_claimed():
		_display.draw_line(CONSOLE+Vector2(-9,0),CONSOLE+Vector2(-2,7),col,3.0,true)
		_display.draw_line(CONSOLE+Vector2(-2,7),CONSOLE+Vector2(11,-9),col,3.0,true)
