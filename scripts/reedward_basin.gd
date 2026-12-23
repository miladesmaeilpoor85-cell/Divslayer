extends Node2D
## Two timed poison channels. One clock drives the physical hazard and its
## visual warning; crossings are witnessed during real player movement.
const LANES := [Rect2(380,120,100,760), Rect2(720,120,100,760)]
const WARD := Vector2(1080,500)
const SAFE_TIME := 4.5
const WARN_TIME := 1.0
const ACTIVE_TIME := 1.5
const CYCLE := SAFE_TIME + WARN_TIME + ACTIVE_TIME
const FIRST_OFFSETS := [0.0, 1.5]

var world: Node
var clock := 0.0
var phases := ["safe", "safe"]
var crossed := [false, false]
var _started := [false, false]
var _inside := [false, false]
var _ticks := [0.0, 0.0]
var _previous := Vector2.INF
var _saved_state: Dictionary
var _labels: Array[Label] = []
var _redraw := 0.0

func setup(w: Node) -> void:
	world = w
	_saved_state = Game.state
	z_index = -5
	for i in LANES.size():
		for y in [245.0, 500.0, 755.0]:
			var label := Label.new()
			label.position = Vector2(LANES[i].position.x, y - 10.0)
			label.size = Vector2(100, 20)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_override("font", UI.font_bold)
			label.add_theme_font_size_override("font_size", 12)
			label.add_theme_color_override("font_outline_color", Color(0.02,0.07,0.06))
			label.add_theme_constant_override("outline_size", 4)
			add_child(label)
			_labels.append(label)
	Game.lang_changed.connect(_refresh_visual)
	refresh_seal()

func lane_phase(i: int) -> String:
	if Game.reedward_sealed():
		return "sealed"
	var t := fposmod(clock + FIRST_OFFSETS[i], CYCLE)
	if t < SAFE_TIME:
		return "safe"
	if t < SAFE_TIME + WARN_TIME:
		return "warning"
	return "active"

func refresh_seal() -> void:
	for i in LANES.size():
		phases[i] = lane_phase(i)
	_refresh_visual()

func _refresh_visual() -> void:
	for i in LANES.size():
		var p: String = phases[i]
		var caption := Game.t("CROSS", "عبور کن")
		var ink := Color8(223,249,210)
		match p:
			"warning":
				caption = Game.t("WAIT", "صبر کن")
				ink = Color8(255,218,122)
			"active":
				caption = Game.t("POISON", "زهر")
				ink = Color8(255,204,238)
			"sealed":
				caption = Game.t("SEALED", "مهر شد")
		for n in range(i*3,i*3+3):
			_labels[n].text = caption
			_labels[n].add_theme_color_override("font_color",ink)
	queue_redraw()

func advance(dt: float) -> void:
	if not is_same(_saved_state, Game.state):
		_saved_state = Game.state
		clock = 0.0
		_previous = Vector2.INF
		crossed = [false,false]
		_started = [false,false]
		_inside = [false,false]
		_ticks = [0.0,0.0]
		_refresh_visual()
	var hero := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or hero.world != world or hero.dead:
		_previous = Vector2.INF
		return
	if Game.reedward_sealed():
		if phases[0] != "sealed":
			refresh_seal()
		return
	clock += dt
	var changed := false
	for i in LANES.size():
		var next := lane_phase(i)
		if next != phases[i]:
			phases[i] = next
			_ticks[i] = 0.0
			changed = true
	# This sample is taken after the preceding native movement tick.
	var feet: Vector2 = hero.global_position
	if _previous != Vector2.INF and _previous.distance_to(feet) > 48.0:
		# A forced relocation / injected position cannot mint a crossing.
		_started = [false,false]
		_inside = [false,false]
		crossed = [false,false]
		changed = true
	for i in LANES.size():
		var r: Rect2 = LANES[i]
		if feet.x <= r.position.x - 13.0:
			_started[i] = true
			_inside[i] = false
		elif _started[i] and r.has_point(feet):
			_inside[i] = true
		elif _started[i] and _inside[i] and feet.x >= r.end.x + 13.0:
			if not crossed[i]:
				crossed[i] = true
				Game.stats_changed.emit()
			_started[i] = false
			_inside[i] = false
	_previous = feet
	_redraw += dt
	if changed:
		_refresh_visual()
	elif _redraw >= 0.1:
		queue_redraw()
	_redraw = fmod(_redraw,0.1)

func hazard_hits(body: Rect2, dt: float) -> Array:
	var result := []
	if Game.reedward_sealed():
		return result
	for i in LANES.size():
		_ticks[i] = maxf(0.0, float(_ticks[i]) - dt)
		if phases[i] == "active" and _ticks[i] <= 0.0 and body.intersects(LANES[i]):
			_ticks[i] = 1.0
			result.append("poison")
	return result

func hazard_at(feet: Vector2) -> String:
	for i in LANES.size():
		if phases[i] == "active" and not Game.reedward_sealed() and LANES[i].has_point(feet):
			return "poison"
	return ""

func has_west_approach(i: int) -> bool:
	return _started[i]

func can_seal(hero: Node) -> bool:
	return is_instance_valid(hero) and not hero.dead and hero.world == world and hero.global_position.distance_to(WARD) < 52.0 and crossed[0] and crossed[1] and not Game.reedward_sealed()

func _draw() -> void:
	for i in LANES.size():
		var r: Rect2 = LANES[i]
		var p: String = phases[i]
		var edge := Color8(168,223,164,205)
		var fill := Color8(65,118,83,42)
		if p == "warning":
			edge = Color8(255,195,66,235)
			fill = Color8(173,101,28,95)
		elif p == "active":
			edge = Color8(232,130,210,245)
			fill = Color8(123,44,124,145)
		elif p == "sealed":
			edge = Color8(112,188,167,155)
			fill = Color8(58,99,96,24)
		draw_rect(r,fill)
		draw_rect(r,edge,false,2.0)
		# Distinct geometries remain readable without relying solely on hue.
		for y in range(int(r.position.y)+18,int(r.end.y)-10,38):
			if p == "active":
				draw_line(Vector2(r.position.x+22,y-6),Vector2(r.end.x-22,y+6),edge,2.0,true)
				draw_line(Vector2(r.position.x+22,y+6),Vector2(r.end.x-22,y-6),edge,2.0,true)
			elif p == "warning":
				draw_line(Vector2(r.position.x+12,y+7),Vector2(r.position.x+28,y-7),edge,2.0,true)
				draw_line(Vector2(r.end.x-28,y+7),Vector2(r.end.x-12,y-7),edge,2.0,true)
			else:
				draw_line(Vector2(r.position.x+14,y),Vector2(r.position.x+25,y),edge,2.0,true)
				draw_line(Vector2(r.end.x-25,y),Vector2(r.end.x-14,y),edge,2.0,true)
		var t := fposmod(clock + FIRST_OFFSETS[i],CYCLE)
		var fraction := (SAFE_TIME-t)/SAFE_TIME if p == "safe" else ((SAFE_TIME+WARN_TIME-t)/WARN_TIME if p == "warning" else (CYCLE-t)/ACTIVE_TIME)
		if p != "sealed":
			for yy in [260.0,515.0,770.0]:
				draw_rect(Rect2(r.position.x+18,yy,64,3),Color(0.04,0.09,0.07,0.85))
				draw_rect(Rect2(r.position.x+18,yy,64*clampf(fraction,0.0,1.0),3),edge)
	var ward_col := Color8(105,220,174,225) if Game.reedward_sealed() else Color8(224,192,110,220)
	draw_arc(WARD,28.0,0.0,TAU,32,ward_col,3.0,true)
	if Game.reedward_sealed():
		draw_line(WARD+Vector2(-12,0),WARD+Vector2(-3,10),ward_col,4.0,true)
		draw_line(WARD+Vector2(-3,10),WARD+Vector2(14,-12),ward_col,4.0,true)
