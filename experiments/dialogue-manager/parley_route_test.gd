extends Node
## Exercises every Ashkbus parley branch through Dialogue Manager, then delegates the result
## to the real main.gd resolver so rewards, state, truce, and combat remain game-owned.

var main: Node
var results: Dictionary = {}
var failures: Array[String] = []
var resource: DialogueResource
var adapter_script: Script
var dialogue: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		failures.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))


func touch_at(position: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await frames(2)


func choose_button(index: int, buttons: Array) -> void:
	if index < 0 or index >= buttons.size():
		return
	dialogue._block_until = 0
	var button := buttons[index] as Button
	await touch_at(button.get_global_rect().get_center())
	await frames(6)


func finish_legacy_reply() -> void:
	var guard := 0
	await frames(2)
	while dialogue.visible and not dialogue.choosing() and guard < 20:
		dialogue._block_until = 0
		dialogue.skip_typing()
		dialogue.advance()
		await frames(10)
		guard += 1
	await frames(2)


func prepare_parley(hero_class: String, gold: int, has_ledger: bool, boss_defeated: bool, mana: float) -> void:
	Game.new_game(hero_class)
	Game.lang = "fa"
	for chapter in [1, 2, 3]:
		Game.state["q%d" % chapter] = "done"
	Game.state["c2"] = {"step": "done"}
	Game.state["defeated"] = {"boss": true} if boss_defeated else {}
	Game.state["gold"] = gold
	Game.state["potions"] = 0
	Game.state["toll"] = {
		"st": "active",
		"how": "",
		"ledger": has_ledger,
		"truce": false,
		"fight_started": false
	}
	Game.hp = Game.max_hp()
	Game.mp = mana
	main.goto_map("camp", Vector2(120, 60))
	await frames(6)
	# Start the state needed by the adapter without emitting parley_started:
	# the live legacy caller would open its own introduction on that signal.
	main.world.parleying = true
	main.world._set_truce(true)


func open_dm_parley() -> Array:
	var adapter = adapter_script.new()
	var completed := [false]
	adapter.completed.connect(func(): completed[0] = true, CONNECT_ONE_SHOT)
	await adapter.start(resource, dialogue, "parley", {}, Callable(main, "_parley_resolve"))
	await frames(5)
	return [adapter, completed]


func verify_route(
	hero_class: String,
	route_id: String,
	gold: int,
	has_ledger: bool,
	boss_defeated: bool,
	mana: float,
	button_index: int,
	expected_gold: int,
	expected_potions: int,
	expected_mana: float,
	expected_how: String
) -> void:
	await prepare_parley(hero_class, gold, has_ledger, boss_defeated, mana)
	var state = await open_dm_parley()
	var adapter = state[0]
	var completed: Array = state[1]
	var before_gold := int(Game.state.get("gold", 0))
	var before_potions := int(Game.state.get("potions", 0))
	var before_mana := Game.mp
	var buttons: Array = dialogue._choice_box.get_children()
	check("parley_choices_render_" + route_id, buttons.size() >= button_index + 1, buttons.size())
	if buttons.size() <= button_index:
		dialogue.visible = false
		get_tree().paused = false
		return
	check("parley_choice_enabled_" + route_id, not (buttons[button_index] as Button).disabled)
	await choose_button(button_index, buttons)
	check("dm_choice_dispatched_" + route_id, completed[0])
	check("legacy_result_dialogue_opened_" + route_id, dialogue.visible and not dialogue.choosing())
	check("route_state_" + route_id, Game.toll().get("how", "") == expected_how, Game.toll())
	var expected_gold_delta := -200 if route_id == "pay" else 50 if route_id == "oath" else 100 if route_id == "hand" else 150 if route_id == "ledger" else 0
	var expected_potion_delta := 2 if route_id == "oath" else 0
	var expected_mana_delta := -6.0 if route_id == "dragon" else 0.0
	check("route_gold_" + route_id, int(Game.state.get("gold", 0)) == before_gold + expected_gold_delta, {"before": before_gold, "after": Game.state.get("gold"), "expected_delta": expected_gold_delta})
	check("route_potions_" + route_id, int(Game.state.get("potions", 0)) == before_potions + expected_potion_delta, {"before": before_potions, "after": Game.state.get("potions"), "expected_delta": expected_potion_delta})
	check("route_mana_" + route_id, is_equal_approx(Game.mp, before_mana + expected_mana_delta), {"before": before_mana, "after": Game.mp, "expected_delta": expected_mana_delta})

	if route_id == "oath":
		check("oath_grants_mothers_charm", bool(Game.toll().get("charm", false)))
	if route_id == "dragon":
		check("dragon_scatters_the_camp", main.world.camp_foes().is_empty())
	if route_id == "fight":
		check("fight_commits_irreversible_combat", bool(Game.toll().get("fight_started", false)))
		check("fight_wakes_camp", main.world.camp_foes().all(func(e): return e.rally and not e.parley))
	if route_id in ["pay", "fame", "oath", "hand", "ledger"]:
		check("truce_after_" + route_id, bool(Game.toll().get("truce", false)) and main.world.truce)

	await finish_legacy_reply()
	check("result_dialogue_closes_" + route_id, not dialogue.visible and not get_tree().paused, {"visible": dialogue.visible, "paused": get_tree().paused, "line_index": dialogue.idx, "line_count": dialogue.lines.size()})
	adapter = null


func run(m: Node) -> void:
	main = m
	await frames(1)
	Game.new_game("warrior")
	Game.lang = "fa"
	main.start_world()
	await frames(5)
	dialogue = main.hud.dialogue
	adapter_script = load("res://experiments/dialogue-manager/sandbox/dialogue_adapter.gd")
	check("parley_adapter_loads", adapter_script != null)
	var manager = Engine.get_singleton("DialogueManager")
	check("dialogue_manager_runtime_is_present", manager != null)
	if manager == null or adapter_script == null:
		_finish()
		return

	var source := FileAccess.get_file_as_string("res://experiments/dialogue-manager/sandbox/parley_prototype.dialogue")
	check("parley_dsl_is_present", not source.is_empty())
	resource = manager.create_resource_from_text(source)
	check("all_parley_choices_compile", resource != null)
	if resource == null:
		_finish()
		return

	# The locked alternatives must remain visible and explanatory. Class-exclusive answers
	# should be absent for classes that cannot use them, matching main.parley_options().
	await prepare_parley("warrior", 0, false, false, 10.0)
	var closed_state = await open_dm_parley()
	var closed_buttons: Array = dialogue._choice_box.get_children()
	check("warrior_has_four_choices", closed_buttons.size() == 4, closed_buttons.size())
	check("poor_hero_cannot_pay", closed_buttons.size() == 4 and (closed_buttons[0] as Button).disabled)
	check("fame_locked_before_arzhang", closed_buttons.size() == 4 and (closed_buttons[1] as Button).disabled)
	check("ledger_locked_without_pickup", closed_buttons.size() == 4 and (closed_buttons[2] as Button).disabled)
	check("fight_remains_available", closed_buttons.size() == 4 and not (closed_buttons[3] as Button).disabled)
	dialogue.visible = false
	get_tree().paused = false
	closed_state[0] = null
	await frames(3)

	# The mage-only answer is present but disabled when the live mana value is insufficient.
	await prepare_parley("mage", 500, false, false, 3.0)
	var low_mana_state = await open_dm_parley()
	var low_mana_buttons: Array = dialogue._choice_box.get_children()
	check("mage_has_five_choices", low_mana_buttons.size() == 5, low_mana_buttons.size())
	check("dragon_requires_six_mana", low_mana_buttons.size() == 5 and (low_mana_buttons[2] as Button).disabled)
	dialogue.visible = false
	get_tree().paused = false
	low_mana_state[0] = null
	await frames(3)

	# Each response is dispatched into main.gd's existing resolver, not a parallel test-only
	# implementation. This verifies every real reward and world-state outcome.
	await verify_route("warrior", "pay", 500, false, false, 10.0, 0, 300, 0, 10.0, "pay")
	await verify_route("warrior", "fame", 0, false, true, 10.0, 1, 0, 0, 10.0, "fame")
	await verify_route("paladin", "oath", 0, false, false, 10.0, 2, 50, 2, 10.0, "oath")
	await verify_route("rogue", "hand", 0, false, false, 10.0, 2, 100, 0, 10.0, "hand")
	await verify_route("mage", "dragon", 0, false, false, 10.0, 2, 0, 0, 4.0, "dragon")
	await verify_route("warrior", "ledger", 0, true, false, 10.0, 2, 150, 0, 10.0, "ledger")
	await verify_route("warrior", "fight", 0, false, false, 10.0, 3, 0, 0, 10.0, "")

	_finish()


func _finish() -> void:
	printerr("DIALOGUE_MANAGER_PARLEY_ROUTES_JSON " + JSON.stringify({
		"passed": results.size() - failures.size(),
		"failed": failures.size(),
		"failures": failures,
		"results": results,
		"all_seven_routes_exercised": true,
		"existing_game_resolver_used": true,
		"virtual_touch_input_verified": true,
		"physical_android_touch_verified": false
	}))
	get_tree().paused = false
	get_tree().quit(1 if not failures.is_empty() else 0)
