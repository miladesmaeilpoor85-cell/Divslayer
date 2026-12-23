extends RefCounted
## Every save-compatible map ID owns a separate, live PackedScene. Use paths
## rather than eager preloads so a phone never loads all region textures
## when it starts. Main remains the owner of the single persistent hero.

const SCENES := {
	"alborz": "res://scenes/maps/alborz.tscn",
	"alborz_eyrie": "res://scenes/maps/alborz_eyrie.tscn",
	"camp": "res://scenes/maps/camp.tscn",
	"damavand": "res://scenes/maps/damavand.tscn",
	"dungeon": "res://scenes/maps/dungeon.tscn",
	"emberforge": "res://scenes/maps/emberforge.tscn",
	"forest": "res://scenes/maps/forest.tscn",
	"forest_glen": "res://scenes/maps/forest_glen.tscn",
	"frostvale": "res://scenes/maps/frostvale.tscn",
	"peaks": "res://scenes/maps/peaks.tscn",
	"sanctum": "res://scenes/maps/sanctum.tscn",
	"shadowfen": "res://scenes/maps/shadowfen.tscn",
	"shrine_crypt_lightgallery": "res://scenes/maps/shrine_crypt_lightgallery.tscn",
	"shrine_echoes": "res://scenes/maps/shrine_echoes.tscn",
	"shrine_embers": "res://scenes/maps/shrine_embers.tscn",
	"shrine_fuse": "res://scenes/maps/shrine_fuse.tscn",
	"shrine_glen_storehouse": "res://scenes/maps/shrine_glen_storehouse.tscn",
	"shrine_light": "res://scenes/maps/shrine_light.tscn",
	"shrine_shadows": "res://scenes/maps/shrine_shadows.tscn",
	"shrine_tides": "res://scenes/maps/shrine_tides.tscn",
	"shrine_weight": "res://scenes/maps/shrine_weight.tscn",
	"trial": "res://scenes/maps/trial.tscn",
	"village": "res://scenes/maps/village.tscn",
	"wyrmhollow": "res://scenes/maps/wyrmhollow.tscn",
	"zabol_caravanserai": "res://scenes/maps/zabol_caravanserai.tscn",
	"zahhakcave": "res://scenes/maps/zahhakcave.tscn",
}

static func has_map(map_key: String) -> bool:
	return SCENES.has(map_key)

static func scene_path(map_key: String) -> String:
	return str(SCENES.get(map_key, ""))

## Instantiation is intentionally separate from build(): Main enters the
## world into the SceneTree before the existing JSON-driven runtime builds.
static func instantiate_map(map_key: String) -> Node2D:
	var path := scene_path(map_key)
	if path.is_empty():
		return null
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		push_error("Missing registered map scene: " + path)
		return null
	var instance := packed.instantiate() as Node2D
	if instance == null:
		push_error("Invalid map scene root: " + path)
		return null
	if instance.get("scene_map_key") != map_key or instance.get("scene_data_path") != "res://data/Maps/" + map_key + ".json" or not instance.has_node("Ground") or not instance.has_node("EntryFeet"):
		push_error("Map scene does not match registry: " + path)
		instance.free()
		return null
	return instance
