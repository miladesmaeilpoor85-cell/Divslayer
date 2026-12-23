extends RefCounted
## Only for data-defined shared-location stages. Each available story point
## gets its actual authored scene, without reloading the region or copying
## the global quest state. No scene is loaded for an unavailable point.
const SCENES := {
	"shadowfen/shadowfen_brood_west": "res://scenes/stages/shadowfen_brood/shadowfen_brood_west.tscn",
	"shadowfen/shadowfen_brood_east": "res://scenes/stages/shadowfen_brood/shadowfen_brood_east.tscn",
	"shadowfen/shadowfen_brood_altar": "res://scenes/stages/shadowfen_brood/shadowfen_brood_altar.tscn",

	"peaks/peaks_quench_spring": "res://scenes/stages/peaks_quench/peaks_quench_spring.tscn",
	"peaks/peaks_quench_valve": "res://scenes/stages/peaks_quench/peaks_quench_valve.tscn",
	"village/measure_parcel_a": "res://scenes/stages/measures/measure_parcel_a.tscn",
	"village/measure_parcel_b": "res://scenes/stages/measures/measure_parcel_b.tscn",
	"village/measure_parcel_c": "res://scenes/stages/measures/measure_parcel_c.tscn",
	"village/measure_weight_1": "res://scenes/stages/measures/measure_weight_1.tscn",
	"village/measure_weight_3": "res://scenes/stages/measures/measure_weight_3.tscn",
	"village/measure_weight_5": "res://scenes/stages/measures/measure_weight_5.tscn",
	"village/measure_inspector": "res://scenes/stages/measures/measure_inspector.tscn",
	"village/measure_herb": "res://scenes/stages/measures/measure_herb.tscn",
	"village/measure_essence": "res://scenes/stages/measures/measure_essence.tscn",

	"dungeon/reliquary_latch": "res://scenes/stages/reliquary/reliquary_latch.tscn",
	"dungeon/reliquary_chest": "res://scenes/stages/reliquary/reliquary_chest.tscn",

	"camp/roadward_console": "res://scenes/stages/roadward/roadward_console.tscn",
	"camp/roadward_west": "res://scenes/stages/roadward/roadward_west.tscn",
	"camp/roadward_east": "res://scenes/stages/roadward/roadward_east.tscn",

	"forest/forest_wagon": "res://scenes/stages/q1_forest_clues/forest_wagon.tscn",
	"forest/forest_banner": "res://scenes/stages/q1_forest_clues/forest_banner.tscn",
	"forest/forest_stone": "res://scenes/stages/q1_forest_clues/forest_stone.tscn",
	"dungeon/crypt_inscription": "res://scenes/stages/q1_crypt_inscription/crypt_inscription.tscn",
	"frostvale/hom_tracks_old": "res://scenes/stages/hom_wolf_trail/hom_tracks_old.tscn",
	"frostvale/hom_tracks_fresh": "res://scenes/stages/hom_wolf_trail/hom_tracks_fresh.tscn",
	"frostvale/hom_bank_cairn": "res://scenes/stages/hom_wolf_trail/hom_bank_cairn.tscn",
	"forest_glen/glen_fork": "res://scenes/stages/deep_grove/glen_fork.tscn",
	"forest_glen/glen_north": "res://scenes/stages/deep_grove/glen_north.tscn",
	"forest_glen/glen_south": "res://scenes/stages/deep_grove/glen_south.tscn",
	"forest_glen/glen_refuge": "res://scenes/stages/deep_grove/glen_refuge.tscn",
	"zabol_caravanserai/caravan_merchant": "res://scenes/stages/caravan_fund/caravan_merchant.tscn",
	"zabol_caravanserai/caravan_porter": "res://scenes/stages/caravan_fund/caravan_porter.tscn",
	"zabol_caravanserai/caravan_steward": "res://scenes/stages/caravan_fund/caravan_steward.tscn",
	"zabol_caravanserai/caravan_provisions": "res://scenes/stages/caravan_fund/caravan_provisions.tscn",
	"zabol_caravanserai/caravan_contract": "res://scenes/stages/caravan_fund/caravan_contract.tscn",
	"alborz_highland/highland_fork": "res://scenes/stages/highland/highland_fork.tscn",
	"alborz_highland/highland_west": "res://scenes/stages/highland/highland_west.tscn",
	"alborz_highland/highland_east": "res://scenes/stages/highland/highland_east.tscn",
	"alborz_highland/highland_beacon": "res://scenes/stages/highland/highland_beacon.tscn",
	"emberforge/bellows_a": "res://scenes/stages/bellows/bellows_a.tscn",
	"emberforge/bellows_b": "res://scenes/stages/bellows/bellows_b.tscn",
	"emberforge/bellows_c": "res://scenes/stages/bellows/bellows_c.tscn",
	"emberforge/bellows_console": "res://scenes/stages/bellows/bellows_console.tscn",
	"shadowfen_reedward/reedward_seal": "res://scenes/stages/reedward/reedward_seal.tscn",
	"zabol_caravanserai/caravan_relay_start": "res://scenes/stages/caravan_relay/caravan_relay_start.tscn",
}

## Stable presentation grouping only; these strings are not new save keys.
static func stage_id(point: Dictionary) -> String:
	var quest_id := str(point.get("quest_id", ""))
	if not quest_id.is_empty():
		return quest_id + "/" + str(point.get("step", ""))
	if point.get("kind") == "hom_wolf_trail":
		return "hom/" + str(point.get("step", ""))
	match str(point.get("id", "")):
		"peaks_quench_spring": return "peaks_quench/spring"
		"peaks_quench_valve": return "peaks_quench/valve"
		"shadowfen_brood_west", "shadowfen_brood_east": return "shadowfen_brood/nests"
		"shadowfen_brood_altar": return "shadowfen_brood/altar"
		"glen_fork": return "glen/fork"
		"glen_north", "glen_south": return "glen/choose"
		"glen_refuge": return "glen/refuge"
		"caravan_merchant", "caravan_porter": return "caravan/listen"
		"caravan_steward": return "caravan/decision"
		"caravan_provisions", "caravan_contract": return "caravan/settlement"
		"caravan_relay_start": return "caravan/relay"
		"reedward_seal": return "reedward/seal"
		"bellows_a", "bellows_b", "bellows_c": return "bellows/valves"
		"bellows_console": return "bellows/console"
		"roadward_console": return "roadward/console"
		"reliquary_latch": return "reliquary/latch"
		"measure_parcel_a", "measure_parcel_b", "measure_parcel_c": return "measures/parcels"
		"measure_weight_1", "measure_weight_3", "measure_weight_5": return "measures/weights"
		"measure_inspector": return "measures/inspector"
		"measure_herb", "measure_essence": return "measures/exchange"
		"reliquary_chest": return "reliquary/cache"
		"roadward_west", "roadward_east": return "roadward/stones"
		"highland_fork": return "highland/fork"
		"highland_west", "highland_east": return "highland/patrol"
		"highland_beacon": return "highland/beacon"
	return ""

static func scene_path(map_key: String, point_id: String) -> String:
	return str(SCENES.get(map_key + "/" + point_id, ""))

## Factory also enforces exact data/scene alignment. New story points must
## supply real scenes; silently spawning a generic marker would hide drift.
static func instantiate_point(map_key: String, point: Dictionary) -> Node2D:
	var point_id := str(point.get("id", ""))
	var path := scene_path(map_key, point_id)
	if path.is_empty():
		push_error("Missing stage scene: " + map_key + "/" + point_id)
		return null
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		push_error("Could not load stage scene: " + path)
		return null
	var node := packed.instantiate() as Node2D
	if node == null:
		push_error("Invalid stage scene root: " + path)
		return null
	if not node.has_method("prepare_stage") or node.get("stage_key") != stage_id(point) or not node.prepare_stage(map_key, point):
		push_error("Stage scene disagrees with quest point data: " + path)
		node.free()
		return null
	return node
