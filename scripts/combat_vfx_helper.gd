class_name CombatVfxHelper
extends RefCounted

static var _hitstop_depth: int = 0
static var _saved_time_scale: float = 1.0


static func trigger_hit_flash(
	target: CanvasItem,
	duration: float = 0.08,
	amount: float = 1.0,
) -> void:
	if not is_instance_valid(target):
		return
	var mat: ShaderMaterial = target.material as ShaderMaterial
	if mat == null:
		return
	var tree: SceneTree = target.get_tree()
	if tree == null:
		return
	mat.set_shader_parameter(&"flash_amount", clampf(amount, 0.0, 1.0))
	var timer: SceneTreeTimer = tree.create_timer(duration, true, false, true)
	await timer.timeout
	if is_instance_valid(target) and is_instance_valid(mat):
		mat.set_shader_parameter(&"flash_amount", 0.0)


static func trigger_hitstop(
	tree: SceneTree,
	duration: float = 0.05,
	time_scale: float = 0.05,
) -> void:
	if tree == null or duration <= 0.0:
		return
	if _hitstop_depth == 0:
		_saved_time_scale = Engine.time_scale
	_hitstop_depth += 1
	Engine.time_scale = clampf(time_scale, 0.0, 1.0)
	var timer: SceneTreeTimer = tree.create_timer(duration, true, false, true)
	await timer.timeout
	_hitstop_depth = maxi(_hitstop_depth - 1, 0)
	if _hitstop_depth == 0:
		Engine.time_scale = _saved_time_scale


static func play_ember_dissolve(
	target: CanvasItem,
	duration: float = 0.45,
) -> Tween:
	if not is_instance_valid(target):
		return null
	var mat: ShaderMaterial = target.material as ShaderMaterial
	if mat == null:
		return null
	mat.set_shader_parameter(&"progress", 0.0)
	var tween: Tween = target.create_tween()
	var safe_duration: float = maxf(duration, 0.01)
	tween.tween_property(mat, "shader_parameter/progress", 1.0, safe_duration)
	return tween
