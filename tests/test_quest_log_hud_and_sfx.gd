extends Node
## Headless unit test for QuestLogHud and DivslayerSfxBank runtime wiring.

const QuestLogHudScript = preload("res://scripts/ui/quest_log_hud.gd")
const SfxBankScript = preload("res://scripts/audio/divslayer_sfx_bank.gd")
const QuestBridgeScript = preload("res://scripts/systems/divslayer_quest_bridge.gd")
const QuestCatalogScript = preload("res://data/quests/shahnameh_quest_catalog.gd")

const TEST_QUEST_ID: String = "alborz_arzhang"

var main: Node
var results: Dictionary = {}
var failures: Array[String] = []
var _log_opened_count: int = 0
var _log_closed_count: int = 0


func _frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func _check(label: String, ok: bool, info: Variant = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func _on_log_opened() -> void:
	_log_opened_count += 1


func _on_log_closed() -> void:
	_log_closed_count += 1


func _acquire_quest_bridge() -> Dictionary:
	var root_node: Node = get_tree().root
	var existing: Node = root_node.get_node_or_null("QuestBridge")
	if existing != null:
		if existing.has_method("reset_state"):
			existing.call("reset_state")
		return {"node": existing, "owned": false}
	var local_bridge: Node = QuestBridgeScript.new()
	local_bridge.name = "QuestBridge"
	root_node.add_child(local_bridge)
	return {"node": local_bridge, "owned": true}


func run(m: Node) -> void:
	main = m
	await _frames(1)

	_check(
		"cold_preload_scripts_valid",
		QuestLogHudScript != null
			and SfxBankScript != null
			and QuestBridgeScript != null
			and QuestCatalogScript != null,
	)

	var persian_digits: String = QuestLogHudScript.to_persian_digits("123")
	_check("to_persian_digits_converts_123", persian_digits == "۱۲۳", {
		"input": "123",
		"output": persian_digits,
	})

	var bridge_info: Dictionary = _acquire_quest_bridge()
	var bridge: Node = bridge_info["node"] as Node
	var owns_bridge: bool = bool(bridge_info["owned"])
	await _frames(1)

	var quest_hud: CanvasLayer = QuestLogHudScript.new()
	quest_hud.hide_tracker_when_empty = true
	add_child(quest_hud)
	quest_hud.connect(&"log_opened", _on_log_opened)
	quest_hud.connect(&"log_closed", _on_log_closed)
	await _frames(1)

	var tracker_btn: Variant = quest_hud.get("_tracker_button")
	var tracker_hidden_initially: bool = (
		tracker_btn is Control and not (tracker_btn as Control).visible
	)
	_check("tracker_hidden_when_empty_and_no_active_quest", tracker_hidden_initially, {
		"hide_tracker_when_empty": quest_hud.get("hide_tracker_when_empty"),
		"tracker_visible": (tracker_btn as Control).visible if tracker_btn is Control else null,
	})

	var started: bool = bool(bridge.call("start_quest", TEST_QUEST_ID))
	quest_hud.call("refresh")
	await _frames(1)

	var quest_entry: Dictionary = QuestCatalogScript.get_quest(TEST_QUEST_ID)
	var expected_title: String = str(quest_entry.get("title", ""))
	var expected_objective: String = QuestLogHudScript.to_persian_digits(
		str(bridge.call("get_active_objective_text", TEST_QUEST_ID))
	)
	var title_lbl: Variant = quest_hud.get("_tracker_title_label")
	var obj_lbl: Variant = quest_hud.get("_tracker_objective_label")
	var actual_title: String = (title_lbl as Label).text if title_lbl is Label else ""
	var actual_objective: String = (obj_lbl as Label).text if obj_lbl is Label else ""
	var tracker_visible_after_start: bool = (
		tracker_btn is Control and (tracker_btn as Control).visible
	)
	_check(
		"tracker_shows_persian_title_and_objective_after_start",
		started
			and tracker_visible_after_start
			and not expected_title.is_empty()
			and actual_title == expected_title
			and not expected_objective.is_empty()
			and actual_objective == expected_objective,
		{
			"started": started,
			"tracker_visible": tracker_visible_after_start,
			"expected_title": expected_title,
			"actual_title": actual_title,
			"expected_objective": expected_objective,
			"actual_objective": actual_objective,
		},
	)

	quest_hud.call("open_log")
	var is_open_after_open: bool = bool(quest_hud.call("is_log_open"))
	quest_hud.call("close_log")
	var is_open_after_close: bool = bool(quest_hud.call("is_log_open"))
	quest_hud.call("toggle_log")
	var is_open_after_toggle_on: bool = bool(quest_hud.call("is_log_open"))
	quest_hud.call("toggle_log")
	var is_open_after_toggle_off: bool = bool(quest_hud.call("is_log_open"))
	_check(
		"open_close_and_toggle_log_work_cleanly",
		is_open_after_open
			and not is_open_after_close
			and is_open_after_toggle_on
			and not is_open_after_toggle_off
			and _log_opened_count == 2
			and _log_closed_count == 2,
		{
			"after_open": is_open_after_open,
			"after_close": is_open_after_close,
			"after_toggle_on": is_open_after_toggle_on,
			"after_toggle_off": is_open_after_toggle_off,
			"opened_signals": _log_opened_count,
			"closed_signals": _log_closed_count,
		},
	)

	var sfx_bank: Node = SfxBankScript.new()
	add_child(sfx_bank)
	await _frames(1)

	var has_sfx_autoload: bool = get_tree().root.get_node_or_null("Sfx") != null
	var sword_ok: bool = bool(sfx_bank.call("play_cue", "sword_swing"))
	var quest_start_ok: bool = bool(sfx_bank.call("play_cue", "quest_start"))
	var unknown_cue_ok: bool = bool(sfx_bank.call("play_cue", "nonexistent_cue_xyz"))
	_check(
		"sfx_bank_play_cue_sword_swing_and_quest_start_fallback_cleanly",
		(sword_ok if has_sfx_autoload else true)
			and (quest_start_ok if has_sfx_autoload else true)
			and not unknown_cue_ok,
		{
			"has_sfx_autoload": has_sfx_autoload,
			"sword_swing_ok": sword_ok,
			"quest_start_ok": quest_start_ok,
			"unknown_cue_ok": unknown_cue_ok,
			"has_cc0_sword_swing": bool(sfx_bank.call("has_cc0_cue", "sword_swing")),
			"has_cc0_quest_start": bool(sfx_bank.call("has_cc0_cue", "quest_start")),
		},
	)

	quest_hud.queue_free()
	sfx_bank.queue_free()
	if owns_bridge:
		bridge.queue_free()
	elif bridge.has_method("reset_state"):
		bridge.call("reset_state")

	print(
		"TEST_QUEST_LOG_HUD_AND_SFX_JSON="
		+ JSON.stringify({"failures": failures, "results": results})
	)
	get_tree().quit(1 if not failures.is_empty() else 0)
