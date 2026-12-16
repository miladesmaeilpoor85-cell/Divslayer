extends Node2D
## Mobile-optimized Alborz wind cues using a 1-draw-call CanvasItem shader + Tween transitions.
## Eliminates per-frame CanvasItem queue_redraw() churn while preserving shelter overlays and headless safety.

const WIND_SHADER: Shader = preload("res://shaders/alborz_wind_parallax.gdshader")
const ACTIVE_COLOR: Color = Color(0.74, 0.84, 0.92, 1.0)
const WARNING_COLOR: Color = Color(1.0, 0.82, 0.55, 1.0)
const TRANSITION_SEC: float = 0.25

var host: Node2D
var _zone_rects: Array[ColorRect] = []
var _last_phases: Array[int] = []
var _last_zone_count: int = -1


func setup(world: Node2D) -> void:
	host = world
	name = "WindVisual"
	z_index = -2
	_rebuild_zone_overlays()
	queue_redraw()


func _process(_delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var zones: Array = host.wind_zones
	if zones.size() != _last_zone_count:
		_rebuild_zone_overlays()
		queue_redraw()
	for i: int in range(zones.size()):
		var controller: Variant = zones[i]["controller"]
		var phase: int = int(controller.phase)
		if i < _last_phases.size() and _last_phases[i] != phase:
			_last_phases[i] = phase
			_apply_zone_phase(i, controller, true)


func _rebuild_zone_overlays() -> void:
	for rect: ColorRect in _zone_rects:
		if is_instance_valid(rect):
			rect.queue_free()
	_zone_rects.clear()
	_last_phases.clear()
	if host == null or not is_instance_valid(host):
		_last_zone_count = 0
		return
	var zones: Array = host.wind_zones
	_last_zone_count = zones.size()
	for i: int in range(zones.size()):
		var area: Rect2 = zones[i]["rect"]
		var controller: Variant = zones[i]["controller"]
		var rect: ColorRect = ColorRect.new()
		rect.name = "WindZoneOverlay_%d" % i
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.position = area.position
		rect.size = area.size
		rect.color = Color(1.0, 1.0, 1.0, 1.0)
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = WIND_SHADER
		rect.material = mat
		add_child(rect)
		_zone_rects.append(rect)
		_last_phases.append(int(controller.phase))
		_apply_zone_phase(i, controller, false)


func _apply_zone_phase(index: int, controller: Variant, animate: bool) -> void:
	if index < 0 or index >= _zone_rects.size():
		return
	var rect: ColorRect = _zone_rects[index]
	var mat: ShaderMaterial = rect.material as ShaderMaterial
	if mat == null:
		return
	var active: bool = bool(controller.is_active())
	var warning: bool = int(controller.phase) == 0
	var target_alpha: float = 0.28 if active else (0.34 if warning else 0.0)
	var target_speed: float = 3.6 if active else (1.3 if warning else 0.2)
	var target_color: Color = ACTIVE_COLOR if active else WARNING_COLOR
	mat.set_shader_parameter("wind_dir", controller.direction)
	mat.set_shader_parameter("streak_color", target_color)
	if animate and is_inside_tree():
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("wind_alpha", v), float(mat.get_shader_parameter("wind_alpha")), target_alpha, TRANSITION_SEC)
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("wind_speed", v), float(mat.get_shader_parameter("wind_speed")), target_speed, TRANSITION_SEC)
	else:
		mat.set_shader_parameter("wind_alpha", target_alpha)
		mat.set_shader_parameter("wind_speed", target_speed)


func _draw() -> void:
	# Static shelter outlines drawn only once when wind zones change (zero per-frame redraw).
	if host == null or not is_instance_valid(host):
		return
	for zone in host.wind_zones:
		for shelter in zone["shelters"]:
			var safe: Rect2 = shelter
			draw_rect(safe, Color(0.92, 0.78, 0.49, 0.045), true)
			draw_rect(safe, Color(0.92, 0.78, 0.49, 0.18), false, 1.2, true)
