class_name DivslayerQuestBridge
extends Node

## Lightweight bridge between godot_dialogue_manager (v4.2.0) dialogue mutations,
## shomykohai/quest-system (v2.0.3.4_4), and Divslayer's scripts/game.gd JSON save dictionary.

signal quest_started(quest_key: String)
signal objective_updated(quest_key: String, objective_id: String, current_count: int, required_count: int)
signal objective_completed(quest_key: String, objective_id: String)
signal quest_completed(quest_key: String, rewards: Dictionary)
signal state_loaded

const Catalog = preload("res://data/quests/shahnameh_quest_catalog.gd")

const SAVE_STATE_KEY: String = "quest_bridge"
const SAVE_SCHEMA_VERSION: int = 1
const QUEST_SYSTEM_NODE_PATH: NodePath = NodePath("/root/QuestSystem")
const SFX_BANK_NODE_PATH: NodePath = NodePath("/root/SfxBank")
const QUEST_RESOURCE_SCRIPT_PATH: String = "res://addons/quest_system/quest_resource.gd"

const STATUS_AVAILABLE: String = "available"
const STATUS_ACTIVE: String = "active"
const STATUS_COMPLETED: String = "completed"

var _statuses: Dictionary = {}
var _objective_progress: Dictionary = {}
var _claimed_rewards: Dictionary = {}
var _quest_resources: Dictionary = {}
var _quest_script: Script = null
var _initialized: bool = false


func _ready() -> void:
	_ensure_initialized()


func is_quest_system_enabled() -> bool:
	return _get_quest_system() != null and _quest_script != null


func start_quest(quest_key: String, args: Dictionary = {}) -> bool:
	_ensure_initialized()
	if not Catalog.has_quest(quest_key):
		push_warning("DivslayerQuestBridge: unknown quest key '%s'." % quest_key)
		return false
	var current_status: String = str(_statuses.get(quest_key, STATUS_AVAILABLE))
	if current_status == STATUS_ACTIVE or current_status == STATUS_COMPLETED:
		return false
	_statuses[quest_key] = STATUS_ACTIVE
	_ensure_objective_bucket(quest_key)
	var quest_system: Node = _get_quest_system()
	var quest_res: Resource = _get_or_create_quest_resource(quest_key)
	if quest_system != null and quest_res != null:
		if not bool(quest_system.call("is_quest_available", quest_res)):
			quest_system.call("mark_quest_as_available", quest_res)
		quest_system.call("start_quest", quest_res, args)
	_play_sfx_cue("quest_start")
	quest_started.emit(quest_key)
	return true


func advance_objective(quest_key: String, objective_id: String, amount: int = 1) -> bool:
	_ensure_initialized()
	if not Catalog.has_quest(quest_key):
		push_warning("DivslayerQuestBridge: unknown quest key '%s'." % quest_key)
		return false
	if amount <= 0:
		return false
	if get_quest_status(quest_key) != STATUS_ACTIVE:
		return false
	var required_count: int = Catalog.get_objective_required_count(quest_key, objective_id)
	var bucket: Dictionary = _ensure_objective_bucket(quest_key)
	var previous_count: int = int(bucket.get(objective_id, 0))
	var next_count: int = mini(required_count, previous_count + amount)
	if next_count == previous_count:
		return false
	bucket[objective_id] = next_count
	_objective_progress[quest_key] = bucket
	_sync_quest_resource_objectives(quest_key, {
		"objective_id": objective_id,
		"current_count": next_count,
		"required_count": required_count,
	})
	objective_updated.emit(quest_key, objective_id, next_count, required_count)
	if next_count >= required_count:
		objective_completed.emit(quest_key, objective_id)
	return true


func complete_objective(quest_key: String, objective_id: String) -> bool:
	_ensure_initialized()
	if not Catalog.has_quest(quest_key):
		push_warning("DivslayerQuestBridge: unknown quest key '%s'." % quest_key)
		return false
	if get_quest_status(quest_key) != STATUS_ACTIVE:
		return false
	var required_count: int = Catalog.get_objective_required_count(quest_key, objective_id)
	var bucket: Dictionary = _ensure_objective_bucket(quest_key)
	var previous_count: int = int(bucket.get(objective_id, 0))
	if previous_count >= required_count:
		return false
	return advance_objective(quest_key, objective_id, required_count - previous_count)


func complete_quest(quest_key: String, args: Dictionary = {}) -> bool:
	_ensure_initialized()
	if not Catalog.has_quest(quest_key):
		push_warning("DivslayerQuestBridge: unknown quest key '%s'." % quest_key)
		return false
	if get_quest_status(quest_key) != STATUS_ACTIVE:
		return false
	_mark_all_objectives_done(quest_key)
	_statuses[quest_key] = STATUS_COMPLETED
	var quest_system: Node = _get_quest_system()
	var quest_res: Resource = _get_or_create_quest_resource(quest_key)
	if quest_system != null and quest_res != null:
		quest_res.set("objective_completed", true)
		quest_system.call("complete_quest", quest_res, args)
	var rewards: Dictionary = {}
	if not bool(_claimed_rewards.get(quest_key, false)):
		rewards = Catalog.get_rewards(quest_key)
		_claimed_rewards[quest_key] = true
	_play_sfx_cue("quest_complete")
	quest_completed.emit(quest_key, rewards)
	return true


func get_quest_status(quest_key: String) -> String:
	_ensure_initialized()
	return str(_statuses.get(quest_key, STATUS_AVAILABLE))


func is_quest_available(quest_key: String) -> bool:
	return get_quest_status(quest_key) == STATUS_AVAILABLE


func is_quest_active(quest_key: String) -> bool:
	return get_quest_status(quest_key) == STATUS_ACTIVE


func is_quest_completed(quest_key: String) -> bool:
	return get_quest_status(quest_key) == STATUS_COMPLETED


func is_objective_completed(quest_key: String, objective_id: String) -> bool:
	_ensure_initialized()
	if not Catalog.has_quest(quest_key):
		return false
	var required_count: int = Catalog.get_objective_required_count(quest_key, objective_id)
	var bucket: Dictionary = _objective_progress.get(quest_key, {})
	return int(bucket.get(objective_id, 0)) >= required_count


func are_all_objectives_completed(quest_key: String) -> bool:
	_ensure_initialized()
	var objective_ids: PackedStringArray = Catalog.get_objective_ids(quest_key)
	if objective_ids.is_empty():
		return false
	for objective_id: String in objective_ids:
		if not is_objective_completed(quest_key, objective_id):
			return false
	return true


func get_active_quest_keys() -> PackedStringArray:
	_ensure_initialized()
	var active_keys: PackedStringArray = PackedStringArray()
	for quest_key: String in Catalog.get_quest_keys():
		if str(_statuses.get(quest_key, STATUS_AVAILABLE)) == STATUS_ACTIVE:
			active_keys.append(quest_key)
	return active_keys


func get_active_objective_text(quest_key: String) -> String:
	_ensure_initialized()
	var entry: Dictionary = Catalog.get_quest(quest_key)
	if entry.is_empty():
		return ""
	var objectives: Array = entry.get("objectives", [])
	for objective: Variant in objectives:
		if typeof(objective) != TYPE_DICTIONARY:
			continue
		var obj_dict: Dictionary = objective
		var objective_id: String = str(obj_dict.get("id", ""))
		if not is_objective_completed(quest_key, objective_id):
			return str(obj_dict.get("title", ""))
	return str(entry.get("title", ""))


func reset_state() -> void:
	_statuses.clear()
	_objective_progress.clear()
	_claimed_rewards.clear()
	for entry: Dictionary in Catalog.get_all_quests():
		var quest_key: String = str(entry.get("key", ""))
		_statuses[quest_key] = STATUS_AVAILABLE
		_claimed_rewards[quest_key] = false
		_objective_progress[quest_key] = _build_empty_objective_map(quest_key)
	var quest_system: Node = _get_quest_system()
	if quest_system != null and _quest_script != null:
		quest_system.call("reset_pool", &"")
		_rebuild_quest_resources()
		for quest_key: String in Catalog.get_quest_keys():
			var quest_res: Resource = _quest_resources.get(quest_key, null)
			if quest_res != null:
				quest_system.call("mark_quest_as_available", quest_res)


func serialize_state() -> Dictionary:
	_ensure_initialized()
	var serialized_pools: Dictionary = {}
	var serialized_quests: Dictionary = {}
	var quest_system: Node = _get_quest_system()
	if quest_system != null:
		serialized_pools = quest_system.call("pool_state_as_dict")
		serialized_quests = quest_system.call("serialize_quests", &"")
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"statuses": _statuses.duplicate(true),
		"objectives": _objective_progress.duplicate(true),
		"claimed_rewards": _claimed_rewards.duplicate(true),
		"quest_system_pools": serialized_pools,
		"quest_system_quests": serialized_quests,
	}


func deserialize_state(data: Dictionary) -> void:
	_ensure_initialized()
	reset_state()
	if data.is_empty():
		state_loaded.emit()
		return
	var saved_statuses: Variant = data.get("statuses", {})
	if typeof(saved_statuses) == TYPE_DICTIONARY:
		var statuses_dict: Dictionary = saved_statuses
		for quest_key: String in Catalog.get_quest_keys():
			if statuses_dict.has(quest_key):
				var status_val: String = str(statuses_dict.get(quest_key, STATUS_AVAILABLE))
				if status_val in [STATUS_AVAILABLE, STATUS_ACTIVE, STATUS_COMPLETED]:
					_statuses[quest_key] = status_val
	var saved_objectives: Variant = data.get("objectives", {})
	if typeof(saved_objectives) == TYPE_DICTIONARY:
		var objectives_dict: Dictionary = saved_objectives
		for quest_key: String in Catalog.get_quest_keys():
			var raw_bucket: Variant = objectives_dict.get(quest_key, {})
			if typeof(raw_bucket) != TYPE_DICTIONARY:
				continue
			var bucket_in: Dictionary = raw_bucket
			var bucket_out: Dictionary = _ensure_objective_bucket(quest_key)
			for objective_id: String in Catalog.get_objective_ids(quest_key):
				if bucket_in.has(objective_id):
					var required_count: int = Catalog.get_objective_required_count(quest_key, objective_id)
					var coerced_count: int = clampi(int(bucket_in.get(objective_id, 0)), 0, required_count)
					bucket_out[objective_id] = coerced_count
			_objective_progress[quest_key] = bucket_out
	var saved_rewards: Variant = data.get("claimed_rewards", {})
	if typeof(saved_rewards) == TYPE_DICTIONARY:
		var rewards_dict: Dictionary = saved_rewards
		for quest_key: String in Catalog.get_quest_keys():
			if rewards_dict.has(quest_key):
				_claimed_rewards[quest_key] = bool(rewards_dict.get(quest_key, false))
	_restore_quest_system_state(data)
	state_loaded.emit()


func write_to_game_state(game_state: Dictionary) -> void:
	game_state[SAVE_STATE_KEY] = serialize_state()


func read_from_game_state(game_state: Dictionary) -> void:
	var saved: Variant = game_state.get(SAVE_STATE_KEY, {})
	if typeof(saved) == TYPE_DICTIONARY:
		deserialize_state(saved)
		return
	deserialize_state({})


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	if ResourceLoader.exists(QUEST_RESOURCE_SCRIPT_PATH):
		var loaded_script: Resource = load(QUEST_RESOURCE_SCRIPT_PATH)
		if loaded_script is Script:
			_quest_script = loaded_script
	reset_state()


func _get_quest_system() -> Node:
	if not is_inside_tree():
		return null
	var root_node: Node = get_tree().root
	if root_node == null:
		return null
	return root_node.get_node_or_null(QUEST_SYSTEM_NODE_PATH)


func _play_sfx_cue(cue: String) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var sfx_bank: Node = tree.root.get_node_or_null(SFX_BANK_NODE_PATH)
	if sfx_bank != null and sfx_bank.has_method("play_cue"):
		sfx_bank.call("play_cue", cue)


func _build_empty_objective_map(quest_key: String) -> Dictionary:
	var result: Dictionary = {}
	for objective_id: String in Catalog.get_objective_ids(quest_key):
		result[objective_id] = 0
	return result


func _ensure_objective_bucket(quest_key: String) -> Dictionary:
	var existing: Variant = _objective_progress.get(quest_key, null)
	if typeof(existing) == TYPE_DICTIONARY:
		return existing
	var created: Dictionary = _build_empty_objective_map(quest_key)
	_objective_progress[quest_key] = created
	return created


func _mark_all_objectives_done(quest_key: String) -> void:
	var bucket: Dictionary = _ensure_objective_bucket(quest_key)
	for objective_id: String in Catalog.get_objective_ids(quest_key):
		bucket[objective_id] = Catalog.get_objective_required_count(quest_key, objective_id)
	_objective_progress[quest_key] = bucket


func _rebuild_quest_resources() -> void:
	_quest_resources.clear()
	if _quest_script == null:
		return
	for entry: Dictionary in Catalog.get_all_quests():
		var quest_key: String = str(entry.get("key", ""))
		var quest_res: Resource = _instantiate_quest_resource(entry)
		if quest_res != null:
			_quest_resources[quest_key] = quest_res


func _get_or_create_quest_resource(quest_key: String) -> Resource:
	if _quest_script == null:
		return null
	if _quest_resources.has(quest_key):
		return _quest_resources[quest_key]
	var entry: Dictionary = Catalog.get_quest(quest_key)
	if entry.is_empty():
		return null
	var quest_res: Resource = _instantiate_quest_resource(entry)
	if quest_res != null:
		_quest_resources[quest_key] = quest_res
	return quest_res


func _instantiate_quest_resource(entry: Dictionary) -> Resource:
	if _quest_script == null:
		return null
	var quest_res: Variant = _quest_script.call("new")
	if not (quest_res is Resource):
		return null
	var resource_obj: Resource = quest_res
	resource_obj.set("id", int(entry.get("numeric_id", 0)))
	resource_obj.set("quest_name", str(entry.get("title", "")))
	resource_obj.set("quest_description", str(entry.get("description", "")))
	resource_obj.set("quest_objective", _format_initial_objective(entry))
	resource_obj.set("objective_completed", false)
	return resource_obj


func _format_initial_objective(entry: Dictionary) -> String:
	var objectives: Array = entry.get("objectives", [])
	if objectives.is_empty():
		return ""
	var first: Variant = objectives[0]
	if typeof(first) == TYPE_DICTIONARY:
		var first_dict: Dictionary = first
		return str(first_dict.get("title", ""))
	return ""


func _sync_quest_resource_objectives(quest_key: String, update_args: Dictionary) -> void:
	var quest_system: Node = _get_quest_system()
	var quest_res: Resource = _get_or_create_quest_resource(quest_key)
	if quest_system == null or quest_res == null:
		return
	quest_res.set("quest_objective", get_active_objective_text(quest_key))
	quest_res.set("objective_completed", are_all_objectives_completed(quest_key))
	quest_system.call("update_quest", quest_res, update_args)


func _restore_quest_system_state(data: Dictionary) -> void:
	var quest_system: Node = _get_quest_system()
	if quest_system == null or _quest_script == null:
		return
	quest_system.call("reset_pool", &"")
	_rebuild_quest_resources()
	var pool_dict: Dictionary = _build_restored_pool_dict(data)
	for quest_key: String in Catalog.get_quest_keys():
		var quest_res: Resource = _quest_resources.get(quest_key, null)
		if quest_res == null:
			continue
		quest_res.set("quest_objective", get_active_objective_text(quest_key))
		quest_res.set("objective_completed", is_quest_completed(quest_key) or are_all_objectives_completed(quest_key))
		var single_quest: Array = Array([quest_res], TYPE_OBJECT, &"Resource", _quest_script)
		quest_system.call("restore_pool_state_from_dict", pool_dict, single_quest)
	var saved_quests: Variant = data.get("quest_system_quests", {})
	if typeof(saved_quests) == TYPE_DICTIONARY and not saved_quests.is_empty():
		quest_system.call("deserialize_quests", saved_quests, &"")


func _build_restored_pool_dict(data: Dictionary) -> Dictionary:
	var saved_pools: Variant = data.get("quest_system_pools", {})
	if typeof(saved_pools) == TYPE_DICTIONARY and not saved_pools.is_empty():
		var sanitized: Dictionary = {}
		var pools_dict: Dictionary = saved_pools
		for pool_name: Variant in pools_dict.keys():
			var raw_ids: Variant = pools_dict.get(pool_name, [])
			if typeof(raw_ids) != TYPE_ARRAY:
				continue
			var int_ids: Array[int] = []
			for raw_id: Variant in raw_ids:
				int_ids.append(int(raw_id))
			sanitized[str(pool_name)] = int_ids
		return sanitized
	var available_ids: Array[int] = []
	var active_ids: Array[int] = []
	var completed_ids: Array[int] = []
	for quest_key: String in Catalog.get_quest_keys():
		var numeric_id: int = Catalog.get_numeric_id(quest_key)
		var status_val: String = str(_statuses.get(quest_key, STATUS_AVAILABLE))
		if status_val == STATUS_ACTIVE:
			active_ids.append(numeric_id)
		elif status_val == STATUS_COMPLETED:
			completed_ids.append(numeric_id)
		else:
			available_ids.append(numeric_id)
	return {
		"available": available_ids,
		"active": active_ids,
		"completed": completed_ids,
	}
