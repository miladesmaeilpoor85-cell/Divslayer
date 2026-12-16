extends Node
## Headless unit test for DivslayerQuestBridge & ShahnamehQuestCatalog.

const QuestBridgeScript = preload("res://scripts/systems/divslayer_quest_bridge.gd")
const QuestCatalogScript = preload("res://data/quests/shahnameh_quest_catalog.gd")

const REQUIRED_QUEST_IDS: Array[String] = [
	"alborz_arzhang",
	"white_div_well",
	"lost_desert_caravan",
]

var main: Node
var results: Dictionary = {}
var failures: Array[String] = []


func _frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func _check(label: String, ok: bool, info: Variant = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func _spawn_bridge() -> Node:
	var bridge: Node = QuestBridgeScript.new()
	add_child(bridge)
	return bridge


func _record_quest_completed(qid: String, rewards: Dictionary, bucket: Array) -> void:
	bucket.append({"quest_id": qid, "rewards": rewards.duplicate(true)})


func _objective_count(bridge: Node, quest_key: String, objective_id: String) -> Variant:
	var snapshot: Dictionary = bridge.call("serialize_state")
	var objectives_map: Variant = snapshot.get("objectives", {})
	if typeof(objectives_map) != TYPE_DICTIONARY:
		return -1
	var q_bucket: Variant = (objectives_map as Dictionary).get(quest_key, {})
	if typeof(q_bucket) != TYPE_DICTIONARY:
		return -1
	return (q_bucket as Dictionary).get(objective_id, -1)


func _has_float_value(node_val: Variant) -> bool:
	if typeof(node_val) == TYPE_FLOAT:
		return true
	if typeof(node_val) == TYPE_DICTIONARY:
		for key: Variant in (node_val as Dictionary).keys():
			if _has_float_value((node_val as Dictionary)[key]):
				return true
	if typeof(node_val) == TYPE_ARRAY:
		for item: Variant in (node_val as Array):
			if _has_float_value(item):
				return true
	return false


func run(m: Node) -> void:
	main = m
	await _frames(1)

	_check("cold_preload_scripts_valid", QuestBridgeScript != null and QuestCatalogScript != null)

	var bridge: Node = _spawn_bridge()
	await _frames(1)

	var all_quests: Array[Dictionary] = QuestCatalogScript.get_all_quests()
	var missing_ids: Array[String] = []
	for qid: String in REQUIRED_QUEST_IDS:
		if not QuestCatalogScript.has_quest(qid):
			missing_ids.append(qid)
	_check("catalog_contains_required_shahnameh_quests", missing_ids.is_empty(), {
		"expected": REQUIRED_QUEST_IDS,
		"missing": missing_ids,
		"catalog_count": all_quests.size(),
	})

	var started_first: bool = bool(bridge.call("start_quest", "white_div_well"))
	var status_after_start: String = str(bridge.call("get_quest_status", "white_div_well"))
	_check("start_quest_transitions_to_active", started_first and status_after_start == "active", {
		"returned": started_first,
		"status": status_after_start,
	})
	var started_duplicate: bool = bool(bridge.call("start_quest", "white_div_well"))
	_check("start_quest_rejects_duplicate_start", not started_duplicate, {
		"duplicate_returned": started_duplicate,
	})

	bridge.call("advance_objective", "white_div_well", "decipher_steles", 1)
	var step1: Variant = _objective_count(bridge, "white_div_well", "decipher_steles")
	_check("advance_objective_step_1_of_3", typeof(step1) == TYPE_INT and int(step1) == 1, {
		"value": step1,
		"type": typeof(step1),
	})

	bridge.call("advance_objective", "white_div_well", "decipher_steles", 1)
	var step2: Variant = _objective_count(bridge, "white_div_well", "decipher_steles")
	_check("advance_objective_step_2_of_3", typeof(step2) == TYPE_INT and int(step2) == 2, {
		"value": step2,
		"type": typeof(step2),
	})

	bridge.call("advance_objective", "white_div_well", "decipher_steles", 1)
	var step3: Variant = _objective_count(bridge, "white_div_well", "decipher_steles")
	var stele_done: bool = bool(bridge.call("is_objective_completed", "white_div_well", "decipher_steles"))
	_check("advance_objective_step_3_of_3_completes", int(step3) == 3 and stele_done, {
		"value": step3,
		"done": stele_done,
	})

	var caravan_started: bool = bool(bridge.call("start_quest", "lost_desert_caravan"))
	var caravan_objs: PackedStringArray = QuestCatalogScript.get_objective_ids("lost_desert_caravan")
	var caravan_obj: String = caravan_objs[0] if not caravan_objs.is_empty() else "track_caravan"
	bridge.call("complete_objective", "lost_desert_caravan", caravan_obj)
	var caravan_obj_done: bool = bool(bridge.call("is_objective_completed", "lost_desert_caravan", caravan_obj))
	_check("complete_objective_marks_done", caravan_started and caravan_obj_done, {
		"quest": "lost_desert_caravan",
		"objective": caravan_obj,
		"done": caravan_obj_done,
	})

	var reward_events: Array = []
	bridge.connect(&"quest_completed", _record_quest_completed.bind(reward_events))
	var arzhang_started: bool = bool(bridge.call("start_quest", "alborz_arzhang"))
	for oid: String in QuestCatalogScript.get_objective_ids("alborz_arzhang"):
		bridge.call("complete_objective", "alborz_arzhang", oid)
	var completed_first: bool = bool(bridge.call("complete_quest", "alborz_arzhang"))
	var arzhang_status: String = str(bridge.call("get_quest_status", "alborz_arzhang"))
	var has_reward_payload: bool = (
		reward_events.size() == 1
		and str(reward_events[0].get("quest_id", "")) == "alborz_arzhang"
		and typeof(reward_events[0].get("rewards", null)) == TYPE_DICTIONARY
		and not (reward_events[0]["rewards"] as Dictionary).is_empty()
	)
	_check(
		"complete_quest_emits_rewards_once",
		arzhang_started and completed_first and arzhang_status == "completed" and has_reward_payload,
		{"completed": completed_first, "status": arzhang_status, "events": reward_events},
	)

	var completed_again: bool = bool(bridge.call("complete_quest", "alborz_arzhang"))
	_check("complete_quest_prevents_double_claim", not completed_again and reward_events.size() == 1, {
		"second_call": completed_again,
		"signal_count": reward_events.size(),
	})

	var save_bridge: Node = _spawn_bridge()
	await _frames(1)
	save_bridge.call("start_quest", "alborz_arzhang")
	for oid: String in QuestCatalogScript.get_objective_ids("alborz_arzhang"):
		save_bridge.call("complete_objective", "alborz_arzhang", oid)
	save_bridge.call("complete_quest", "alborz_arzhang")
	save_bridge.call("start_quest", "white_div_well")
	save_bridge.call("advance_objective", "white_div_well", "decipher_steles", 1)
	save_bridge.call("advance_objective", "white_div_well", "decipher_steles", 1)

	var saved_state: Dictionary = {"gold": 120, "level": 3}
	save_bridge.call("write_to_game_state", saved_state)
	var serialized: String = JSON.stringify(saved_state)
	var parsed: Variant = JSON.parse_string(serialized)
	_check("json_roundtrip_contains_floats_before_read", typeof(parsed) == TYPE_DICTIONARY and _has_float_value(parsed), {
		"parsed_type": typeof(parsed),
	})

	var load_bridge: Node = _spawn_bridge()
	await _frames(1)
	var loaded_events: Array = []
	load_bridge.connect(&"quest_completed", _record_quest_completed.bind(loaded_events))
	if typeof(parsed) == TYPE_DICTIONARY:
		load_bridge.call("read_from_game_state", parsed)

	var restored_arzhang: String = str(load_bridge.call("get_quest_status", "alborz_arzhang"))
	var restored_well: String = str(load_bridge.call("get_quest_status", "white_div_well"))
	var restored_caravan: String = str(load_bridge.call("get_quest_status", "lost_desert_caravan"))
	var restored_steles: Variant = _objective_count(load_bridge, "white_div_well", "decipher_steles")
	var restored_double_claim: bool = bool(load_bridge.call("complete_quest", "alborz_arzhang"))

	_check(
		"roundtrip_restores_completed_and_active_statuses",
		restored_arzhang == "completed"
			and restored_well == "active"
			and restored_caravan == "available",
		{
			"alborz_arzhang": restored_arzhang,
			"white_div_well": restored_well,
			"lost_desert_caravan": restored_caravan,
		},
	)
	_check(
		"roundtrip_coerces_objective_count_float_to_int",
		typeof(restored_steles) == TYPE_INT and int(restored_steles) == 2,
		{"value": restored_steles, "type": typeof(restored_steles)},
	)
	_check("roundtrip_preserves_no_double_claim", not restored_double_claim and loaded_events.is_empty(), {
		"recomplete_returned": restored_double_claim,
		"unexpected_signals": loaded_events.size(),
	})

	bridge.queue_free()
	save_bridge.queue_free()
	load_bridge.queue_free()

	print("TEST_QUEST_BRIDGE_JSON=" + JSON.stringify({"failures": failures, "results": results}))
	get_tree().quit(1 if not failures.is_empty() else 0)
