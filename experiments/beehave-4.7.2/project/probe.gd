extends Node

class ProbeCondition extends ConditionLeaf:
	var blackboard_key: String = ""

	func tick(_actor: Node, blackboard: Blackboard) -> int:
		return SUCCESS if bool(blackboard.get_value(blackboard_key, false)) else FAILURE


class ProbeAction extends ActionLeaf:
	var action_name: String = ""

	func tick(actor: Node, _blackboard: Blackboard) -> int:
		var trace: Array = actor.get_meta("trace", [])
		trace.append(action_name)
		actor.set_meta("trace", trace)
		return SUCCESS


var failures: Array[String] = []
var decisions: Array[Dictionary] = []


func _ready() -> void:
	call_deferred("_run")


func _add_branch(selector: SelectorComposite, condition_key: String, action_label: String) -> void:
	var sequence := SequenceComposite.new()
	selector.add_child(sequence)

	var condition := ProbeCondition.new()
	condition.blackboard_key = condition_key
	sequence.add_child(condition)

	var action := ProbeAction.new()
	action.action_name = action_label
	sequence.add_child(action)


func _check(label: String, ok: bool, details: Variant = null) -> void:
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if details == null else " " + str(details)))


func _evaluate(
	tree: BeehaveTree,
	actor: Node,
	blackboard: Blackboard,
	scenario: String,
	threatened: bool,
	in_range: bool,
	visible: bool,
	patrol_allowed: bool,
	expected_action: String
) -> void:
	blackboard.set_value("threatened", threatened)
	blackboard.set_value("in_range", in_range)
	blackboard.set_value("visible", visible)
	blackboard.set_value("patrol_allowed", patrol_allowed)

	var trace_before: Array = actor.get_meta("trace", [])
	var previous_count := trace_before.size()
	var status: int = tree.tick()
	var trace: Array = actor.get_meta("trace", [])
	var actual_action := str(trace[-1]) if trace.size() > previous_count else ""
	var ok := status == BeehaveTree.SUCCESS and actual_action == expected_action
	_check("priority_" + scenario, ok, {
		"status": status,
		"expected": expected_action,
		"actual": actual_action
	})
	decisions.append({
		"scenario": scenario,
		"expected": expected_action,
		"actual": actual_action,
		"status": status,
		"passed": ok
	})


func _run() -> void:
	await get_tree().process_frame

	_check("metrics_autoload_registered", get_node_or_null("/root/BeehaveGlobalMetrics") != null)
	_check("debugger_autoload_registered", get_node_or_null("/root/BeehaveGlobalDebugger") != null)

	var actor := Node2D.new()
	actor.name = "OrdinarySkeletonProbe"
	add_child(actor)

	var tree := BeehaveTree.new()
	tree.name = "EnemyBehaviorTree"
	tree.process_thread = BeehaveTree.ProcessThread.MANUAL
	actor.add_child(tree)

	var selector := SelectorComposite.new()
	selector.name = "CombatPriority"
	tree.add_child(selector)

	_add_branch(selector, "threatened", "dodge")
	_add_branch(selector, "in_range", "attack")
	_add_branch(selector, "visible", "chase")
	_add_branch(selector, "patrol_allowed", "patrol")

	await get_tree().process_frame

	var blackboard := tree.blackboard
	_evaluate(tree, actor, blackboard, "telegraph_over_attack", true, true, true, true, "dodge")
	_evaluate(tree, actor, blackboard, "attack_over_chase", false, true, true, true, "attack")
	_evaluate(tree, actor, blackboard, "chase_over_patrol", false, false, true, true, "chase")
	_evaluate(tree, actor, blackboard, "patrol_fallback", false, false, false, true, "patrol")

	var trace_before: Array = actor.get_meta("trace", [])
	var previous_count := trace_before.size()
	blackboard.set_value("threatened", false)
	blackboard.set_value("in_range", false)
	blackboard.set_value("visible", false)
	blackboard.set_value("patrol_allowed", false)
	var failed_status: int = tree.tick()
	var trace_after: Array = actor.get_meta("trace", [])
	var unchanged_count := trace_after.size()
	_check("all_conditions_false_returns_failure_without_action",
		failed_status == BeehaveTree.FAILURE and unchanged_count == previous_count,
		{"status": failed_status, "actions_before": previous_count, "actions_after": unchanged_count})

	tree.disable()
	tree.enable()
	blackboard.set_value("threatened", true)
	blackboard.set_value("in_range", true)
	blackboard.set_value("visible", true)
	blackboard.set_value("patrol_allowed", true)
	var reenabled_status: int = tree.tick()
	var reenabled_trace: Array = actor.get_meta("trace", [])
	_check("tree_continues_after_disable_enable",
		reenabled_status == BeehaveTree.SUCCESS and str(reenabled_trace[-1]) == "dodge")

	print("BEEHAVE_POC_RESULT=" + JSON.stringify({
		"addon": "Beehave v2.9.3",
		"godot": Engine.get_version_info(),
		"decisions": decisions,
		"action_trace": reenabled_trace,
		"failure_count": failures.size(),
		"failures": failures
	}))
	get_tree().quit(1 if not failures.is_empty() else 0)
