extends RefCounted
## Independent authored actor scenes. No second quest state is stored here.
const SCENES := {
	"alborz/alborz_scout": "res://scenes/stages/actors/alborz/alborz_scout.tscn",
	"damavand/qaren": "res://scenes/stages/actors/damavand/qaren.tscn",
	"frostvale/hesk": "res://scenes/stages/actors/frostvale/hesk.tscn",
	"sanctum/keeper": "res://scenes/stages/actors/sanctum/keeper.tscn",
	"village/elder": "res://scenes/stages/actors/village/elder.tscn",
	"village/smith": "res://scenes/stages/actors/village/smith.tscn",
	"village/merchant": "res://scenes/stages/actors/village/merchant.tscn",
	"village/alchemist": "res://scenes/stages/actors/village/alchemist.tscn",
	"village/brann": "res://scenes/stages/actors/village/brann.tscn",
	"village/rostam": "res://scenes/stages/actors/village/rostam.tscn",
	"village/siavash": "res://scenes/stages/actors/village/siavash.tscn",
	"village/gordafarid": "res://scenes/stages/actors/village/gordafarid.tscn",
}

static func scene_path(map_key: String, actor_id: String) -> String:
	return str(SCENES.get(map_key + "/" + actor_id, ""))

static func instantiate_actor(map_key: String, actor: Dictionary) -> Node2D:
	var id := str(actor.get("id", ""))
	var path := scene_path(map_key, id)
	if path.is_empty():
		push_error("Missing story actor scene: " + map_key + "/" + id)
		return null
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		push_error("Failed to load story actor scene: " + path)
		return null
	var node := packed.instantiate() as Node2D
	if node == null:
		push_error("Invalid story actor root: " + path)
		return null
	if not node.has_method("prepare_actor") or not node.prepare_actor(map_key, actor):
		push_error("Story actor scene/data mismatch: " + path)
		node.free()
		return null
	return node
