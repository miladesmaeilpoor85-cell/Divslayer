extends RefCounted
## Each shrine puzzle owns a real PackedScene with render layers and editable
## piece anchors. The existing map JSON remains canonical for puzzle rules,
## saved keys and grid/collision parity; only the live scene is instantiated.
const SCENES := {
	"shrine_crypt_lightgallery": "res://scenes/stages/controllers/shrines/shrine_crypt_lightgallery.tscn",
	"shrine_echoes": "res://scenes/stages/controllers/shrines/shrine_echoes.tscn",
	"shrine_embers": "res://scenes/stages/controllers/shrines/shrine_embers.tscn",
	"shrine_fuse": "res://scenes/stages/controllers/shrines/shrine_fuse.tscn",
	"shrine_glen_storehouse": "res://scenes/stages/controllers/shrines/shrine_glen_storehouse.tscn",
	"shrine_light": "res://scenes/stages/controllers/shrines/shrine_light.tscn",
	"shrine_sanctum_icearchive": "res://scenes/stages/controllers/shrines/shrine_sanctum_icearchive.tscn",
	"shrine_shadows": "res://scenes/stages/controllers/shrines/shrine_shadows.tscn",
	"shrine_tides": "res://scenes/stages/controllers/shrines/shrine_tides.tscn",
	"shrine_weight": "res://scenes/stages/controllers/shrines/shrine_weight.tscn",
}

static func scene_path(key: String) -> String:
	return str(SCENES.get(key, ""))

static func instantiate_shrine(key: String) -> Node2D:
	var path := scene_path(key)
	if path.is_empty():
		push_error("Missing shrine puzzle scene: " + key)
		return null
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		push_error("Cannot load shrine puzzle scene: " + path)
		return null
	var node := packed.instantiate() as Node2D
	if node == null or node.get("scene_shrine_key") != key or not node.has_method("authored_piece_definitions"):
		if is_instance_valid(node):
			node.free()
		push_error("Shrine scene identity mismatch: " + key)
		return null
	var pieces: Array = Game.map_data(key).get("v16objs", [])
	if node.authored_piece_definitions(pieces).size() != pieces.size():
		node.free()
		push_error("Shrine scene geometry mismatch: " + key)
		return null
	return node
