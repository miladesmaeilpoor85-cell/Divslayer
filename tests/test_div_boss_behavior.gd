extends Node
## Headless unit tests for DivBossBehavior (BeehaveTree + Blackboard attachment,
## IsBossAvailableCondition gating, and ExecuteDivAttackAction phase 1/2 selection).

const DIV_BOSS_BEHAVIOR_PATH: String = "res://scripts/ai/div_boss_behavior.gd"


class MockDivBoss extends Node2D:
	var staggered: float = 0.0
	var busy: float = 0.0
	var engaged: bool = true
	var windup: bool = false
	var ph: int = 1
	var last_attack: String = ""
	var executed_attacks: Array[String] = []

	func execute_div_attack(attack_id: String) -> void:
		last_attack = attack_id
		executed_attacks.append(attack_id)


var main: Node
var failures: Array[String] = []


func _check(label: String, ok: bool, details: Variant = null) -> void:
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if details == null else " " + str(details)))


func _find_descendant_by_name(root: Node, target_name: String, expected_base: Variant) -> Node:
	if root == null:
		return null
	for child: Node in root.get_children():
		if child.name == target_name and is_instance_of(child, expected_base):
			return child
		var nested: Node = _find_descendant_by_name(child, target_name, expected_base)
		if nested != null:
			return nested
	return null


func _read_selected_attack(boss: MockDivBoss, bb: Blackboard) -> String:
	if not boss.last_attack.is_empty():
		return boss.last_attack
	var bb_val: Variant = bb.get_value(&"last_div_attack", "")
	if bb_val is String and not String(bb_val).is_empty():
		return String(bb_val)
	return ""


func run(m: Node) -> void:
	main = m
	await get_tree().process_frame

	var behavior_script: GDScript = load(DIV_BOSS_BEHAVIOR_PATH) as GDScript
	_check("div_boss_behavior_script_loaded", behavior_script != null, DIV_BOSS_BEHAVIOR_PATH)
	if behavior_script == null:
		get_tree().quit(1)
		return

	var boss := MockDivBoss.new()
	add_child(boss)

	var tree: BeehaveTree = behavior_script.call("build_tree", boss) as BeehaveTree
	var bb: Blackboard = tree.blackboard if tree != null else null
	_check(
		"build_tree_attaches_beehave_tree_and_blackboard",
		tree != null
			and tree is BeehaveTree
			and tree.get_parent() == boss
			and bb != null
			and bb is Blackboard
			and tree.get_child_count() > 0,
		{
			"has_tree": tree != null,
			"attached_to_boss": tree != null and tree.get_parent() == boss,
			"has_blackboard": bb != null,
			"children": tree.get_child_count() if tree != null else 0,
		},
	)
	if tree == null or bb == null:
		boss.queue_free()
		get_tree().quit(1)
		return

	tree.process_thread = BeehaveTree.ProcessThread.MANUAL
	await get_tree().process_frame

	var available_cond: ConditionLeaf = _find_descendant_by_name(
		tree, "IsBossAvailable", ConditionLeaf
	) as ConditionLeaf
	_check("is_boss_available_condition_resolved", available_cond != null)

	if available_cond != null:
		boss.staggered = 1.25
		boss.busy = 0.0
		boss.engaged = true
		var r_staggered: int = available_cond.tick(boss, bb)
		_check("condition_fails_when_staggered", r_staggered == BeehaveTree.FAILURE, r_staggered)

		boss.staggered = 0.0
		boss.busy = 0.45
		boss.engaged = true
		var r_busy: int = available_cond.tick(boss, bb)
		_check("condition_fails_when_busy", r_busy == BeehaveTree.FAILURE, r_busy)

		boss.staggered = 0.0
		boss.busy = 0.0
		boss.engaged = false
		var r_unengaged: int = available_cond.tick(boss, bb)
		_check("condition_fails_when_not_engaged", r_unengaged == BeehaveTree.FAILURE, r_unengaged)

		boss.staggered = 0.0
		boss.busy = 0.0
		boss.engaged = true
		var r_ready: int = available_cond.tick(boss, bb)
		_check("condition_succeeds_when_ready", r_ready == BeehaveTree.SUCCESS, r_ready)

	var attack_action: ActionLeaf = _find_descendant_by_name(
		tree, "ExecuteDivAttack", ActionLeaf
	) as ActionLeaf
	_check("execute_div_attack_action_resolved", attack_action != null)

	if attack_action != null:
		boss.staggered = 0.0
		boss.busy = 0.0
		boss.engaged = true
		boss.ph = 1
		var p1_attacks: Array[String] = []
		var p1_all_ok: bool = true
		for i: int in range(3):
			boss.last_attack = ""
			boss.busy = 0.0
			var st: int = attack_action.tick(boss, bb)
			if st != BeehaveTree.SUCCESS:
				p1_all_ok = false
			p1_attacks.append(_read_selected_attack(boss, bb))
		var p1_only_slam: bool = p1_attacks == ["heavy_slam", "heavy_slam", "heavy_slam"]
		_check(
			"phase1_stays_on_heavy_slam",
			p1_all_ok and p1_only_slam,
			{"ok": p1_all_ok, "attacks": p1_attacks},
		)

		boss.ph = 2
		var p2_attacks: Array[String] = []
		var p2_all_ok: bool = true
		for i: int in range(4):
			boss.last_attack = ""
			boss.busy = 0.0
			var st: int = attack_action.tick(boss, bb)
			if st != BeehaveTree.SUCCESS:
				p2_all_ok = false
			p2_attacks.append(_read_selected_attack(boss, bb))

		var valid_set: bool = true
		var alternates: bool = p2_attacks.size() == 4
		for i: int in range(p2_attacks.size()):
			var atk: String = p2_attacks[i]
			if atk != "heavy_slam" and atk != "fire_breath":
				valid_set = false
			if i > 0 and atk == p2_attacks[i - 1]:
				alternates = false
		_check(
			"phase2_alternates_heavy_slam_and_fire_breath",
			p2_all_ok
				and valid_set
				and alternates
				and p2_attacks.has("heavy_slam")
				and p2_attacks.has("fire_breath"),
			{"ok": p2_all_ok, "attacks": p2_attacks},
		)

	boss.queue_free()
	var summary := {
		"suite": "test_div_boss_behavior",
		"failure_count": failures.size(),
		"failures": failures,
	}
	print("DIV_BOSS_BEHAVIOR_TEST_JSON=" + JSON.stringify(summary))
	get_tree().quit(1 if not failures.is_empty() else 0)
