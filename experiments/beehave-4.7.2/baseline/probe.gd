extends Node

var decisions: Array[Dictionary] = []
var failures: Array[String] = []


func _check(scenario: String, threatened: bool, in_range: bool, visible: bool,
		patrol_allowed: bool, expected: String) -> void:
	var actual := ""
	if threatened:
		actual = "dodge"
	elif in_range:
		actual = "attack"
	elif visible:
		actual = "chase"
	elif patrol_allowed:
		actual = "patrol"

	var passed := actual == expected
	if not passed:
		failures.append(scenario)
	print(("PASS " if passed else "FAIL ") + scenario + " expected=" + expected + " actual=" + actual)
	decisions.append({
		"scenario": scenario,
		"expected": expected,
		"actual": actual,
		"passed": passed
	})


func _ready() -> void:
	_check("telegraph_over_attack", true, true, true, true, "dodge")
	_check("attack_over_chase", false, true, true, true, "attack")
	_check("chase_over_patrol", false, false, true, true, "chase")
	_check("patrol_fallback", false, false, false, true, "patrol")
	_check("all_false_no_action", false, false, false, false, "")

	print("BEEHAVE_BASELINE_RESULT=" + JSON.stringify({
		"mode": "handwritten_priority_ladder",
		"godot": Engine.get_version_info(),
		"decisions": decisions,
		"failure_count": failures.size(),
		"failures": failures
	}))
	get_tree().quit(1 if not failures.is_empty() else 0)
