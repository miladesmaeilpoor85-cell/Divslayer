extends RefCounted
## Each authored story boss owns its live actor scene and editable spawn
## transform. Map roster eligibility is still governed by the existing
## quest/defeat gates. Rush, rehearsal and dynamic summons use their own paths.
const SCENES := {
	"alborz_eyrie:alborzwarden": "res://scenes/encounters/story/alborz_eyrie_alborzwarden.tscn",
	"damavand:kondrow": "res://scenes/encounters/story/damavand_kondrow.tscn",
	"dungeon:boss": "res://scenes/encounters/story/dungeon_boss.tscn",
	"emberforge:anvilward": "res://scenes/encounters/story/emberforge_anvilward.tscn",
	"emberforge:ignarok": "res://scenes/encounters/story/emberforge_ignarok.tscn",
	"frostvale:glaciertitan": "res://scenes/encounters/story/frostvale_glaciertitan.tscn",
	"peaks:boss2": "res://scenes/encounters/story/peaks_boss2.tscn",
	"sanctum:arbiter": "res://scenes/encounters/story/sanctum_arbiter.tscn",
	"shadowfen:toadking": "res://scenes/encounters/story/shadowfen_toadking.tscn",
	"shadowfen:matriarch": "res://scenes/encounters/story/shadowfen_matriarch.tscn",
	"wyrmhollow:ancientwyrm": "res://scenes/encounters/story/wyrmhollow_ancientwyrm.tscn",
	"zahhakcave:zahhak": "res://scenes/encounters/story/zahhakcave_zahhak.tscn",
}

static func scene_path(map_key: String, boss_type: String) -> String:
	return str(SCENES.get(map_key + ":" + boss_type, ""))

static func has_encounter(map_key: String, boss_type: String) -> bool:
	return not scene_path(map_key, boss_type).is_empty()

static func instantiate_encounter(map_key: String, boss_type: String) -> CharacterBody2D:
	var path := scene_path(map_key, boss_type)
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		push_error("Missing story boss scene: " + path)
		return null
	var instance := packed.instantiate() as CharacterBody2D
	if instance == null:
		push_error("Invalid story boss scene root: " + path)
		return null
	if instance.get_script().resource_path != "res://scripts/boss.gd" or instance.get("scene_encounter_map") != map_key or instance.get("scene_encounter_type") != boss_type or not instance.position.is_finite():
		push_error("Story boss scene identity mismatch: " + path)
		instance.free()
		return null
	return instance
