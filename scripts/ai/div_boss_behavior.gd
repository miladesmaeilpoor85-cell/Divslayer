class_name DivBossBehavior
extends RefCounted
## Reusable Beehave v2.9.3 behavior tree builder and leaves for Shahnameh Div bosses.
## Integrates safely with scripts/boss.gd (staggered/busy/windup/ph) and optional godot_state_charts.

const BB_TARGET: StringName = &"target"
const BB_STATE_CHART: StringName = &"state_chart"
const BB_ATTACK_RANGE: StringName = &"attack_range"
const BB_MOVE_SPEED: StringName = &"move_speed"
const BB_WINDUP_DURATION: StringName = &"windup_duration"
const BB_RECOVER_DURATION: StringName = &"recover_duration"
const BB_NEXT_ATTACK: StringName = &"next_attack"
const BB_LAST_ATTACK: StringName = &"last_div_attack"


static func build_tree(boss: Node, state_chart: Node = null, config: Dictionary = {}) -> BeehaveTree:
	var tree: BeehaveTree = BeehaveTree.new()
	tree.name = "DivBossBeehaveTree"
	tree.process_thread = BeehaveTree.ProcessThread.PHYSICS
	tree.actor_node_path = NodePath("..")

	var bb: Blackboard = Blackboard.new()
	bb.name = "DivBossBlackboard"
	bb.set_value(BB_STATE_CHART, state_chart)
	bb.set_value(BB_ATTACK_RANGE, float(config.get("attack_range", 115.0)))
	bb.set_value(BB_MOVE_SPEED, float(config.get("move_speed", 140.0)))
	bb.set_value(BB_WINDUP_DURATION, float(config.get("windup_duration", 0.75)))
	bb.set_value(BB_RECOVER_DURATION, float(config.get("recover_duration", 0.90)))
	bb.set_value(BB_NEXT_ATTACK, "heavy_slam")
	tree.blackboard = bb

	var root_selector: SelectorComposite = SelectorComposite.new()
	root_selector.name = "DivBossRootSelector"

	var combat_sequence: SequenceComposite = SequenceComposite.new()
	combat_sequence.name = "DivBossCombatCycle"

	var can_act: IsBossAvailableCondition = IsBossAvailableCondition.new()
	can_act.name = "IsBossAvailable"
	var in_range: IsTargetInRangeCondition = IsTargetInRangeCondition.new()
	in_range.name = "IsTargetInRange"
	var windup_leaf: TelegraphWindupAction = TelegraphWindupAction.new()
	windup_leaf.name = "TelegraphWindup"
	var attack_leaf: ExecuteDivAttackAction = ExecuteDivAttackAction.new()
	attack_leaf.name = "ExecuteDivAttack"
	var recover_leaf: RecoverAction = RecoverAction.new()
	recover_leaf.name = "Recover"

	combat_sequence.add_child(can_act)
	combat_sequence.add_child(in_range)
	combat_sequence.add_child(windup_leaf)
	combat_sequence.add_child(attack_leaf)
	combat_sequence.add_child(recover_leaf)

	var stalk_sequence: SequenceComposite = SequenceComposite.new()
	stalk_sequence.name = "DivBossStalkCycle"
	var can_stalk: IsBossAvailableCondition = IsBossAvailableCondition.new()
	can_stalk.name = "IsBossAvailableForStalk"
	var stalk_leaf: StalkTargetAction = StalkTargetAction.new()
	stalk_leaf.name = "StalkTarget"
	stalk_sequence.add_child(can_stalk)
	stalk_sequence.add_child(stalk_leaf)

	root_selector.add_child(combat_sequence)
	root_selector.add_child(stalk_sequence)
	tree.add_child(root_selector)

	if is_instance_valid(boss):
		boss.add_child(tree)

	return tree


static func resolve_target(actor: Node, blackboard: Blackboard) -> Node2D:
	var cached: Variant = blackboard.get_value(BB_TARGET, null)
	if is_instance_valid(cached) and cached is Node2D:
		return cached as Node2D
	if actor.is_inside_tree():
		var players: Array[Node] = actor.get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node2D:
			blackboard.set_value(BB_TARGET, players[0])
			return players[0] as Node2D
	return null


static func emit_state_event(blackboard: Blackboard, event_name: StringName) -> void:
	var chart: Variant = blackboard.get_value(BB_STATE_CHART, null)
	if is_instance_valid(chart) and (chart as Object).has_method("send_event"):
		(chart as Object).call("send_event", event_name)


static func get_float_prop(actor: Node, prop: StringName, fallback: float = 0.0) -> float:
	var val: Variant = actor.get(prop)
	if val == null:
		return fallback
	return float(val)


static func get_bool_prop(actor: Node, prop: StringName, fallback: bool = false) -> bool:
	var val: Variant = actor.get(prop)
	if val == null:
		return fallback
	return bool(val)


class IsBossAvailableCondition extends ConditionLeaf:
	func tick(actor: Node, blackboard: Blackboard) -> int:
		if not is_instance_valid(actor):
			return FAILURE
		var engaged: bool = DivBossBehavior.get_bool_prop(actor, &"engaged", true)
		var staggered: float = DivBossBehavior.get_float_prop(actor, &"staggered", 0.0)
		var busy: float = DivBossBehavior.get_float_prop(actor, &"busy", 0.0)
		if not engaged or staggered > 0.0 or busy > 0.0:
			return FAILURE
		return SUCCESS


class IsTargetInRangeCondition extends ConditionLeaf:
	func tick(actor: Node, blackboard: Blackboard) -> int:
		if not (actor is Node2D):
			return FAILURE
		var target: Node2D = DivBossBehavior.resolve_target(actor, blackboard)
		if target == null:
			return FAILURE
		var max_range: float = float(blackboard.get_value(DivBossBehavior.BB_ATTACK_RANGE, 115.0))
		var dist: float = (actor as Node2D).global_position.distance_to(target.global_position)
		if dist <= max_range:
			return SUCCESS
		return FAILURE


class StalkTargetAction extends ActionLeaf:
	func tick(actor: Node, blackboard: Blackboard) -> int:
		if not (actor is Node2D):
			return FAILURE
		var target: Node2D = DivBossBehavior.resolve_target(actor, blackboard)
		var actor_2d: Node2D = actor as Node2D
		var delta: float = actor.get_physics_process_delta_time()
		var speed: float = float(blackboard.get_value(DivBossBehavior.BB_MOVE_SPEED, 140.0))

		if target == null:
			actor_2d.position.x += sin(Time.get_ticks_msec() * 0.002) * speed * 0.25 * delta
			return RUNNING

		var diff: Vector2 = target.global_position - actor_2d.global_position
		var dist: float = diff.length()
		var stop_range: float = float(blackboard.get_value(DivBossBehavior.BB_ATTACK_RANGE, 115.0))
		if dist <= stop_range:
			return SUCCESS

		var dir: Vector2 = diff / maxf(dist, 0.001)
		if dir.x != 0.0:
			actor.set(&"face_x", 1.0 if dir.x >= 0.0 else -1.0)
		if actor is CharacterBody2D:
			var body: CharacterBody2D = actor as CharacterBody2D
			body.velocity = dir * speed
			body.move_and_slide()
			DivBossBehavior.emit_state_event(blackboard, &"boss_stalk")
			return RUNNING

		actor_2d.global_position += dir * speed * delta
		DivBossBehavior.emit_state_event(blackboard, &"boss_stalk")
		return RUNNING


class TelegraphWindupAction extends ActionLeaf:
	var _elapsed: float = 0.0
	var _started: bool = false

	func tick(actor: Node, blackboard: Blackboard) -> int:
		if not is_instance_valid(actor):
			return FAILURE
		var phase: int = int(DivBossBehavior.get_float_prop(actor, &"ph", 1.0))
		var base_dur: float = float(blackboard.get_value(DivBossBehavior.BB_WINDUP_DURATION, 0.75))
		var duration: float = maxf(0.35, base_dur - float(phase - 1) * 0.12)

		if not _started:
			_started = true
			_elapsed = 0.0
			actor.set(&"windup", true)
			DivBossBehavior.emit_state_event(blackboard, &"boss_telegraph")
			if actor.has_method("on_div_telegraph_started"):
				actor.call("on_div_telegraph_started", duration)

		_elapsed += actor.get_physics_process_delta_time()
		if _elapsed >= duration:
			_started = false
			return SUCCESS
		return RUNNING

	func interrupt(actor: Node, blackboard: Blackboard) -> void:
		_started = false
		_elapsed = 0.0
		if is_instance_valid(actor):
			actor.set(&"windup", false)


class ExecuteDivAttackAction extends ActionLeaf:
	func tick(actor: Node, blackboard: Blackboard) -> int:
		if not is_instance_valid(actor):
			return FAILURE
		var phase: int = int(DivBossBehavior.get_float_prop(actor, &"ph", 1.0))
		var attack_id: String = str(blackboard.get_value(DivBossBehavior.BB_NEXT_ATTACK, "heavy_slam"))
		if phase < 2:
			attack_id = "heavy_slam"

		actor.set(&"windup", false)
		blackboard.set_value(DivBossBehavior.BB_LAST_ATTACK, attack_id)
		blackboard.set_value(
			DivBossBehavior.BB_NEXT_ATTACK,
			"fire_breath" if attack_id == "heavy_slam" else "heavy_slam"
		)

		DivBossBehavior.emit_state_event(blackboard, &"boss_attack")
		if actor.has_method("execute_div_attack"):
			actor.call("execute_div_attack", attack_id)
		return SUCCESS


class RecoverAction extends ActionLeaf:
	var _elapsed: float = 0.0
	var _started: bool = false

	func tick(actor: Node, blackboard: Blackboard) -> int:
		if not is_instance_valid(actor):
			return FAILURE
		var duration: float = float(blackboard.get_value(DivBossBehavior.BB_RECOVER_DURATION, 0.90))
		if not _started:
			_started = true
			_elapsed = 0.0
			actor.set(&"windup", false)
			DivBossBehavior.emit_state_event(blackboard, &"boss_recover")

		_elapsed += actor.get_physics_process_delta_time()
		if _elapsed >= duration:
			_started = false
			return SUCCESS
		return RUNNING

	func interrupt(actor: Node, blackboard: Blackboard) -> void:
		_started = false
		_elapsed = 0.0
