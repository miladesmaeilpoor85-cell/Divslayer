class_name ShaderWarmup
extends Node2D
## Submits small GL Compatibility draw calls for two boot/menu frames in graphical mode.
## First-use stutter and actual compilation timing must be checked on the target GPU.

const SHADER_PATHS: PackedStringArray = [
	"res://shaders/divslayer_combat_sprite.gdshader",
	"res://shaders/divslayer_dissolve_ember.gdshader",
	"res://shaders/divslayer_foliage_wind.gdshader",
	"res://shaders/alborz_wind_parallax.gdshader",
]

var _frames_left: int = 2


static func run(parent: Node) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	if parent.get_node_or_null("ShaderWarmup") != null:
		return
	var node := ShaderWarmup.new()
	node.name = "ShaderWarmup"
	parent.add_child(node)


func _ready() -> void:
	z_index = -1000
	modulate = Color(1.0, 1.0, 1.0, 0.01)
	for idx: int in range(SHADER_PATHS.size()):
		var path: String = SHADER_PATHS[idx]
		if not ResourceLoader.exists(path):
			continue
		var shader: Shader = load(path) as Shader
		if shader == null:
			continue
		var rect := ColorRect.new()
		rect.size = Vector2(2.0, 2.0)
		rect.position = Vector2(float(idx * 2), 0.0)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = shader
		rect.material = mat
		add_child(rect)


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left <= 0:
		queue_free()
