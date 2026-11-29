extends SceneTree

var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
    call_deferred("_run")

func expect(condition: bool, label: String, detail: Variant = null) -> void:
    assertions += 1
    if not condition:
        failures.append(label)
    print(("PASS " if condition else "FAIL ") + label + ("" if detail == null else " :: " + str(detail)))

func _run() -> void:
    var quest_state := {"trust": 4, "step": "core_recovered"}
    var states: Array = [{"quest": quest_state}]
    var source := """
~ start
Jamshid: The road is closed until I trust you.
- Take the Kindling Key [if quest.trust >= 3 /] [ID:TAKE_KEY]
    $> quest.step = "key_received"
    Jamshid: The key is yours. [ID:KEY_RECEIVED]
- Return later [if quest.trust < 3 /] [ID:RETURN_LATER]
    Jamshid: You have more to prove.
=> END
"""
    var compile_result: DMCompilerResult = DMCompiler.compile_string(source, "res://smoke.dialogue")
    expect(compile_result.errors.is_empty(), "branching dialogue compiles", compile_result.errors)
    if not compile_result.errors.is_empty():
        _finish()
        return

    var manager: Node = get_root().get_node("DialogueManager")
    var resource: DialogueResource = manager.call("create_resource_from_text", source)
    var first: DialogueLine = await manager.call("get_next_dialogue_line", resource, "start", states)
    expect(first != null and first.character == "Jamshid", "speaker and first line are structured")
    expect(first != null and first.responses.size() == 2, "both response options are preserved")
    if first != null and first.responses.size() == 2:
        expect(first.responses[0].is_allowed, "high-trust response condition passes")
        expect(not first.responses[1].is_allowed, "low-trust response condition fails")
        expect(first.responses[0].static_id == "TAKE_KEY", "response has a stable localization ID")
        expect(first.static_id == "The road is closed until I trust you.", "line exposes a stable source key")

        var selected: DialogueResponse = first.responses[0]
        var next_line: DialogueLine = await manager.call("get_next_dialogue_line", resource, selected.next_id, states)
        expect(quest_state.step == "key_received", "dialogue mutation updates quest state", quest_state)
        expect(next_line != null and next_line.text == "The key is yours.", "selected branch returns its nested line", next_line)

    var low_quest_state := {"trust": 1, "step": "core_recovered"}
    var low_states: Array = [{"quest": low_quest_state}]
    var low_first: DialogueLine = await manager.call("get_next_dialogue_line", resource, "start", low_states)
    if low_first != null and low_first.responses.size() == 2:
        expect(not low_first.responses[0].is_allowed, "low-trust key option is disabled")
        expect(low_first.responses[1].is_allowed, "low-trust return option is enabled")
    else:
        expect(false, "low-trust response set remains available")

    var gate_source := """
~ start
if quest.trust >= 3
    Jamshid: The pass is open.
else
    Jamshid: The pass remains sealed.
=> END
"""
    var gate_resource: DialogueResource = manager.call("create_resource_from_text", gate_source)
    var high_gate: DialogueLine = await manager.call("get_next_dialogue_line", gate_resource, "start", states)
    var low_gate: DialogueLine = await manager.call("get_next_dialogue_line", gate_resource, "start", low_states)
    expect(high_gate != null and high_gate.text == "The pass is open.", "quest gate chooses the unlocked branch")
    expect(low_gate != null and low_gate.text == "The pass remains sealed.", "quest gate chooses the locked branch")

    _finish()

func _finish() -> void:
    print("DIALOGUE_MANAGER_SMOKE " + JSON.stringify({
        "assertions": assertions,
        "failures": failures,
        "success": failures.is_empty()
    }))
    quit(1 if not failures.is_empty() else 0)
