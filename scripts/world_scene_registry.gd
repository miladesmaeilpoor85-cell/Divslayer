extends RefCounted
## Every save-compatible map ID owns a separate, live PackedScene. Use paths
## rather than eager preloads so a phone never loads all region textures
## when it starts. Main remains the owner of the single persistent hero.

const SCENES := {
	"alborz": "res://scenes/maps/alborz.tscn",
	"alborz_highland": "res://scenes/maps/alborz_highland.tscn",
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
	"shadowfen_reedward": "res://scenes/maps/shadowfen_reedward.tscn",
	"shrine_crypt_lightgallery": "res://scenes/maps/shrine_crypt_lightgallery.tscn",
	"shrine_echoes": "res://scenes/maps/shrine_echoes.tscn",
	"shrine_embers": "res://scenes/maps/shrine_embers.tscn",
	"shrine_fuse": "res://scenes/maps/shrine_fuse.tscn",
	"shrine_glen_storehouse": "res://scenes/maps/shrine_glen_storehouse.tscn",
	"shrine_light": "res://scenes/maps/shrine_light.tscn",
	"shrine_sanctum_icearchive": "res://scenes/maps/shrine_sanctum_icearchive.tscn",
	"shrine_shadows": "res://scenes/maps/shrine_shadows.tscn",
	"shrine_tides": "res://scenes/maps/shrine_tides.tscn",
	"shrine_weight": "res://scenes/maps/shrine_weight.tscn",
	"trial": "res://scenes/maps/trial.tscn",
	"village": "res://scenes/maps/village.tscn",
	"wyrmhollow": "res://scenes/maps/wyrmhollow.tscn",
	"zabol_caravanserai": "res://scenes/maps/zabol_caravanserai.tscn",
	"zahhakcave": "res://scenes/maps/zahhakcave.tscn",
}

## Each Boss Rush variant inherits the physical arena scene and owns its
## authored cold tint and encounter markers. ORDER still defines sequence,
## pacing/scaling and the canonical entry coordinates.
const MEMORIES := {
	"boss": "res://scenes/rush_memories/boss.tscn",
	"boss2": "res://scenes/rush_memories/boss2.tscn",
	"matriarch": "res://scenes/rush_memories/matriarch.tscn",
	"arbiter": "res://scenes/rush_memories/arbiter.tscn",
	"ignarok": "res://scenes/rush_memories/ignarok.tscn",
	"glaciertitan": "res://scenes/rush_memories/glaciertitan.tscn",
	"ancientwyrm": "res://scenes/rush_memories/ancientwyrm.tscn",
}

static func memory_scene_path(boss_type: String) -> String:
	return str(MEMORIES.get(boss_type, ""))

static func _memory_matches(instance: Node2D, map_key: String, boss_type: String) -> bool:
	if instance.get("scene_rush_type") != boss_type:
		return false
	var arrival := instance.get_node_or_null("MemoryArrival") as Marker2D
	var boss_feet := instance.get_node_or_null("MemoryBossFeet") as Marker2D
	var tint := instance.get_node_or_null("Memory") as CanvasModulate
	if arrival == null or boss_feet == null or tint == null:
		return false
	# Exact parity with the single ordered run definition, not a second
	# sequence or independent progression state in the packed scene.
	var matched := false
	for i in Game.Rush.ORDER.size():
		var row: Array = Game.Rush.ORDER[i]
		if str(row[0]) == boss_type and str(row[1]) == map_key:
			if Game.rush.has("i") and int(Game.rush["i"]) != i:
				return false
			matched = arrival.position.is_equal_approx(row[2])
			break
	if not matched:
		return false
	var data: Dictionary = Game.map_data(map_key).get("data", {})
	var spawn_count := 0
	for sp in data.get("enemySpawns", []):
		if str(sp.get("type", "")) == boss_type:
			spawn_count += 1
			var d := Game.enemy_def(boss_type)
			var expected := Vector2(float(sp["x"]) + float(d.get("w", 24)) * 0.5, float(sp["y"]) + float(d.get("h", 24)))
			if not boss_feet.position.is_equal_approx(expected):
				return false
	return spawn_count == 1

static func has_map(map_key: String) -> bool:
	return SCENES.has(map_key)

static func scene_path(map_key: String) -> String:
	return str(SCENES.get(map_key, ""))

## Instantiation is intentionally separate from build(): Main enters the
## world into the SceneTree before the existing JSON-driven runtime builds.
static func instantiate_map(map_key: String) -> Node2D:
	var memory_type := ""
	var path := scene_path(map_key)
	if not Game.rush.is_empty() and str(Game.rush.get("map", "")) == map_key:
		memory_type = str(Game.rush.get("type", ""))
		path = memory_scene_path(memory_type)
		if path.is_empty():
			push_error("Missing registered memory scene: " + map_key + "/" + memory_type)
			return null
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
	if memory_type != "" and not _memory_matches(instance, map_key, memory_type):
		push_error("Memory scene does not match canonical run/arena markers: " + path)
		instance.free()
		return null
	return instance
