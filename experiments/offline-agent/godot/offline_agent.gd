extends Node
## Opt-in Godot runtime adapter for the API-free offline player agent.
## Attach only in an explicit QA run; never changes production combat or game scripts.

const Navigator = preload("res://experiments/offline-agent/godot/offline_agent_navigator.gd")

const SCHEMA_VERSION := 1
const DECISION_INTERVAL := 0.10
const ATTACK_RANGE := 64.0
const INTERACT_RANGE := 72.0
const PICKUP_SEEK_RANGE := 320.0
const DODGE_MARGIN := 28.0
const PARRY_WINDOW := 0.20
const DODGE_COMMIT_WINDOW := 0.28
const ESCAPE_LOOKAHEAD := 96.0
const DEFAULT_HEAL_THRESHOLD := 0.70

var player: Node
var active := false
var elapsed := 0.0
var duration := 35.0
var next_decision := 0.0
var session_dir := "user://offline-agent"
var log_file: FileAccess
var last_action: Dictionary = {"type": "none", "reason": "not_started"}
var finish_reason := ""
var last_summary: Dictionary = {}

func start(hero: Node, max_seconds := 35.0, run_id := "") -> void:
	player = hero
	var workspace := OS.get_environment("GITHUB_WORKSPACE")
	var root_dir := workspace.path_join("artifacts/offline-agent") if workspace != "" else "user://offline-agent"
	session_dir = root_dir.path_join(run_id) if run_id != "" else root_dir
	duration = maxf(1.0, max_seconds)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(session_dir))
	log_file = FileAccess.open(session_dir.path_join("events.jsonl"), FileAccess.WRITE)
	if log_file == null:
		push_error("Offline agent could not open its event log.")
		return
	active = true
	set_physics_process(true)
	_write_event({"event": "session_started", "schema_version": SCHEMA_VERSION, "class": str(Game.cls), "map": str(player.world.key), "duration_limit": duration})

func _physics_process(dt: float) -> void:
	if not active:
		return
	elapsed += dt
	if not is_instance_valid(player) or player.dead:
		_finish("player_dead")
		return
	if elapsed >= duration:
		_finish("time_limit")
		return
	if player.world == null or not is_instance_valid(player.world):
		_finish("world_unavailable")
		return
	if elapsed >= next_decision:
		next_decision = elapsed + DECISION_INTERVAL
		var observation := observe()
		last_action = decide(observation)
		_apply(last_action, observation)
		_write_event({
			"event": "decision",
			"t": elapsed,
			"observation": observation,
			"action": last_action,
			"result": {
				"hp": Game.hp,
				"max_hp": Game.max_hp(),
				"player_position": [player.global_position.x, player.global_position.y],
				"bosses_alive": _bosses_alive()
			}
		})
	if _bosses_alive() == 0 and _boss_was_present():
		_finish("boss_defeated")

func observe() -> Dictionary:
	var ppos: Vector2 = player.global_position
	var enemies: Array = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and enemy.is_in_group("bosses") and enemy.world == player.world:
			_boss_seen = true
		if not is_instance_valid(enemy) or enemy.world != player.world or enemy.dead:
			continue
		var targetable: bool = enemy.targetable() if enemy.has_method("targetable") else true
		var row := {
			"id": str(enemy.get_instance_id()),
			"x": enemy.global_position.x,
			"y": enemy.global_position.y,
			"targetable": bool(targetable),
			"dead": bool(enemy.dead),
			"boss": bool(enemy.is_in_group("bosses"))
		}
		var telegraph := _active_telegraph(enemy, player.pc())
		if not telegraph.is_empty():
			row["telegraph"] = telegraph
		enemies.append(row)

	var interactables: Array = []
	for npc in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(npc) or not npc.is_inside_tree() or not player.world.ysort.is_ancestor_of(npc):
			continue
		var npc_id := str(npc.get_meta("id", ""))
		var npc_row := {
			"id": str(npc.get_instance_id()),
			"kind": npc_id,
			"point_id": str(npc.get_meta("point_id", "")),
			"x": npc.global_position.x,
			"y": npc.global_position.y,
			"distance": npc.global_position.distance_to(ppos)
		}
		interactables.append(npc_row)

	# Map pickups are collected by the real World._items_tick() when the hero
	# walks over them. The agent observes them and moves into the pickup radius;
	# it never edits the inventory or calls Game.collect directly.
	var pickups: Array = []
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if not is_instance_valid(pickup) or not pickup.is_inside_tree() or not player.world.ysort.is_ancestor_of(pickup):
			continue
		var pickup_position: Vector2 = pickup.global_position
		pickups.append({
			"id": str(pickup.get_instance_id()),
			"kind": str(pickup.get_meta("kind", "")),
			"key": str(pickup.get_meta("key", "")),
			"x": pickup_position.x,
			"y": pickup_position.y,
			"distance": pickup_position.distance_to(ppos)
		})

	# Read the map's authored collision rectangles and actual exit areas. These
	# are read-only navigation inputs; the agent still moves through Player.joy.
	var wall_rows: Array = []
	for wall in player.world.wall_rects:
		wall_rows.append({
			"x": wall.position.x,
			"y": wall.position.y,
			"w": wall.size.x,
			"h": wall.size.y
		})
	var exit_rows: Array = []
	for exit_area in get_tree().get_nodes_in_group("exits"):
		if not is_instance_valid(exit_area) or exit_area.get_parent() != player.world or not exit_area.has_meta("rect"):
			continue
		var exit_rect: Variant = exit_area.get_meta("rect")
		if not exit_rect is Rect2:
			continue
		exit_rows.append({
			"to": str(exit_area.get_meta("to", "")),
			"x": exit_rect.position.x,
			"y": exit_rect.position.y,
			"w": exit_rect.size.x,
			"h": exit_rect.size.y
		})

	# Export the game's own compass destination rather than inventing a second
	# quest-routing model. For cross-map targets this is the next real exit.
	var objective: Dictionary = {}
	var compass_target: Dictionary = Game.compass_point(str(player.world.key))
	var objective_position: Variant = compass_target.get("pos", null)
	if objective_position is Vector2:
		var target_pos: Vector2 = objective_position
		objective = {
			"kind": str(compass_target.get("kind", "")),
			"x": target_pos.x,
			"y": target_pos.y,
			"map_key": str(compass_target.get("to", player.world.key)),
			"is_exit": bool(compass_target.get("exit", false))
		}

	var q1_state := Game.q(1)
	var q1_step := Game.quest_step("q1") if q1_state != "not_started" else ""
	var quest := {
		"q1": q1_state,
		"q1_step": q1_step,
		"q2": Game.q(2),
		"q3": Game.q(3)
	}

	var caster_busy: bool = player.caster.busy() if player.get("caster") != null else false
	return {
		"schema_version": SCHEMA_VERSION,
		"player": {
			"x": ppos.x,
			"y": ppos.y,
			"hp": float(Game.hp),
			"max_hp": float(Game.max_hp()),
			"dead": bool(player.dead),
			"potions": int(Game.state.get("potions", 0)) + int(Game.state.get("greater", 0)),
			"attack_ready": bool(player.atk_cd <= 0.0 and player._pending_attack.is_empty() and not player.blocking and not caster_busy),
			"dodge_ready": bool(player.dodge_cd <= 0.0 and player.stamina >= 30.0 and not caster_busy),
			"block_ready": bool(player.guard_broken <= 0.0 and player.stamina >= 8.0 and not caster_busy),
			"ult_ready": bool(player.caster.ult_ready()) if player.get("caster") != null else false,
			"signature_ready": bool(player.shove_cd <= 0.0 and player.stamina >= float(Game.Skills.sig().get("sta", 999.0)) and not caster_busy and not player.caster.ult_active()) if player.get("caster") != null else false,
			"sneaking": bool(player.sneaking),
			"spell_slots": _observe_spell_slots()
		},
		"class": str(Game.cls),
		"bounds": {
			"min_x": 13.0,
			"min_y": 34.0,
			"max_x": float(player.world.size.x) - 13.0,
			"max_y": float(player.world.size.y)
		},
		"navigation": {
			"map_key": str(player.world.key),
			"map_width": float(player.world.size.x),
			"map_height": float(player.world.size.y),
			"walls": wall_rows,
			"exits": exit_rows
		},
		"enemies": enemies,
		"interactables": interactables,
		"pickups": pickups,
		"objective": objective,
		"quest": quest
	}

func _observe_spell_slots() -> Array:
	var slots: Array = []
	if player.get("caster") == null:
		return slots
	for spell_id in Game.slots():
		var id := str(spell_id)
		slots.append({"id": id, "ready": player.caster.block(id) == ""})
	return slots

static func wave_telegraph(hero_center: Vector2, wave: Dictionary) -> Dictionary:
	if bool(wave.get("hit", false)):
		return {}
	var origin: Vector2 = wave.get("pos", Vector2.ZERO)
	var ring_radius := float(wave.get("r", -1.0))
	var speed := float(wave.get("speed", 0.0))
	if ring_radius < 0.0 or speed <= 0.0:
		return {}
	var radial_delta := hero_center - origin
	var distance := radial_delta.length()
	var gap := distance - ring_radius
	# The expanding ring only threatens a hero who is still ahead of it.
	# Rolling inward crosses behind the wave instead of chasing its outer edge.
	if gap < 0.0 or gap > 42.0 or distance < 0.001:
		return {}
	var radial := radial_delta / distance
	var ring_point := origin + radial * ring_radius
	var escape := -radial
	var remaining := maxf(0.0, (gap - 16.0) / speed)
	return {
		"active": true, "kind": "wave",
		"x": ring_point.x, "y": ring_point.y, "radius": 14.0,
		"escape_x": escape.x, "escape_y": escape.y,
		"remaining": remaining
	}


static func lob_telegraph(hero_center: Vector2, lob: Dictionary) -> Dictionary:
	if bool(lob.get("done", false)):
		return {}
	var remaining := float(lob.get("t", 0.0))
	if remaining <= 0.0:
		return {}
	var target: Vector2 = lob.get("to", Vector2.ZERO)
	var radius := maxf(0.0, float(lob.get("r", 0.0)))
	if hero_center.distance_to(target) > radius + DODGE_MARGIN:
		return {}
	var escape := _unit(hero_center.x - target.x, hero_center.y - target.y)
	return {
		"active": true, "kind": "lob",
		"x": target.x, "y": target.y, "radius": radius,
		"escape_x": escape.x, "escape_y": escape.y,
		"remaining": remaining
	}


func _active_telegraph(enemy: Node, hero_center: Vector2) -> Dictionary:
	if not is_instance_valid(player.world.bossfx):
		return {}
	for raw in player.world.bossfx.tele:
		if not raw is Dictionary:
			continue
		var mark: Dictionary = raw
		if mark.get("en") != enemy or bool(mark.get("done", false)) or float(mark.get("t", 0.0)) <= 0.0:
			continue
		var kind := str(mark.get("kind", ""))
		var origin: Vector2 = mark.get("pos", enemy.global_position)
		if kind == "circle":
			var radius := float(mark.get("r", 0.0))
			if hero_center.distance_to(origin) <= radius + 8.0:
				var escape := _unit(hero_center.x - origin.x, hero_center.y - origin.y)
				return {"active": true, "x": origin.x, "y": origin.y, "radius": radius, "escape_x": escape.x, "escape_y": escape.y, "remaining": float(mark.get("t", 0.0))}
		elif kind == "lane":
			var end: Vector2 = mark.get("b", origin)
			var segment := end - origin
			var denom := maxf(1.0, segment.length_squared())
			var t := clampf((hero_center - origin).dot(segment) / denom, 0.0, 1.0)
			var nearest := origin + segment * t
			var radius := float(mark.get("w", 0.0)) * 0.5 + 8.0
			if hero_center.distance_to(nearest) <= radius:
				var escape := _unit(hero_center.x - nearest.x, hero_center.y - nearest.y)
				return {"active": true, "x": nearest.x, "y": nearest.y, "radius": radius, "escape_x": escape.x, "escape_y": escape.y, "remaining": float(mark.get("t", 0.0))}
		elif kind == "cone":
			var distance := hero_center.distance_to(origin)
			var radius := float(mark.get("r", 0.0))
			var angle := float(mark.get("a", 0.0))
			var half := float(mark.get("half", 0.0))
			var inside_angle := absf(angle_difference((hero_center - origin).angle(), angle)) < half
			if distance <= radius + 8.0 and (inside_angle or distance < 26.0):
				var escape := _unit(hero_center.x - origin.x, hero_center.y - origin.y)
				return {"active": true, "x": origin.x, "y": origin.y, "radius": distance, "escape_x": escape.x, "escape_y": escape.y, "remaining": float(mark.get("t", 0.0))}
	for raw in player.world.bossfx.waves:
		if not raw is Dictionary:
			continue
		var wave: Dictionary = raw
		if wave.get("en") != enemy:
			continue
		var wave_mark := wave_telegraph(hero_center, wave)
		if not wave_mark.is_empty():
			return wave_mark
	for raw in player.world.bossfx.lobs:
		if not raw is Dictionary:
			continue
		var lob: Dictionary = raw
		if lob.get("en") != enemy:
			continue
		var lob_mark := lob_telegraph(hero_center, lob)
		if not lob_mark.is_empty():
			return lob_mark
	return {}

static func _finite_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))

static func _valid_observation(obs: Variant) -> bool:
	if not obs is Dictionary or int(obs.get("schema_version", -1)) != SCHEMA_VERSION:
		return false
	var p: Variant = obs.get("player")
	if not p is Dictionary:
		return false
	for key in ["x", "y", "hp", "max_hp"]:
		if not _finite_number(p.get(key)):
			return false
	if float(p.max_hp) <= 0.0 or float(p.hp) < 0.0:
		return false
	for key in ["dead", "attack_ready", "dodge_ready", "block_ready"]:
		if typeof(p.get(key)) != TYPE_BOOL:
			return false
	if p.has("ult_ready") and typeof(p.get("ult_ready")) != TYPE_BOOL:
		return false
	for key in ["signature_ready", "sneaking"]:
		if p.has(key) and typeof(p.get(key)) != TYPE_BOOL:
			return false
	if typeof(p.get("potions")) != TYPE_INT or int(p.potions) < 0:
		return false
	if not obs.get("enemies", []) is Array or not obs.get("interactables", []) is Array or not obs.get("pickups", []) is Array or not obs.get("player", {}).get("spell_slots", []) is Array:
		return false
	if obs.has("objective") and not obs.objective is Dictionary:
		return false
	if obs.has("objective") and obs.objective is Dictionary and not obs.objective.is_empty():
		var objective: Dictionary = obs.objective
		if typeof(objective.get("kind")) != TYPE_STRING or typeof(objective.get("map_key", "")) != TYPE_STRING:
			return false
		if not _finite_number(objective.get("x")) or not _finite_number(objective.get("y")):
			return false
	if obs.has("quest") and not obs.quest is Dictionary:
		return false
	for slot in obs.get("player", {}).get("spell_slots", []):
		if not slot is Dictionary or typeof(slot.get("id")) != TYPE_STRING or typeof(slot.get("ready")) != TYPE_BOOL:
			return false
	for enemy in obs.get("enemies", []):
		if not enemy is Dictionary or typeof(enemy.get("id")) != TYPE_STRING:
			return false
		if enemy.has("boss") and typeof(enemy.get("boss")) != TYPE_BOOL:
			return false
		if not _finite_number(enemy.get("x")) or not _finite_number(enemy.get("y")):
			return false
		if enemy.has("telegraph"):
			var tele: Variant = enemy.telegraph
			if not tele is Dictionary or typeof(tele.get("active")) != TYPE_BOOL:
				return false
			if tele.active:
				for key in ["x", "y", "radius", "escape_x", "escape_y", "remaining"]:
					if not _finite_number(tele.get(key)):
						return false
				if float(tele.radius) < 0.0 or float(tele.remaining) < 0.0:
					return false
				if Vector2(float(tele.escape_x), float(tele.escape_y)).length() < 0.5:
					return false
	for item in obs.get("interactables", []):
		if not item is Dictionary or typeof(item.get("id")) != TYPE_STRING:
			return false
		if not _finite_number(item.get("x")) or not _finite_number(item.get("y")):
			return false
		for key in ["kind", "point_id"]:
			if item.has(key) and typeof(item.get(key)) != TYPE_STRING:
				return false
	for pickup in obs.get("pickups", []):
		if not pickup is Dictionary:
			return false
		for key in ["id", "kind", "key"]:
			if typeof(pickup.get(key)) != TYPE_STRING:
				return false
		for key in ["x", "y"]:
			if not _finite_number(pickup.get(key)):
				return false
		if pickup.has("distance") and not _finite_number(pickup.get("distance")):
			return false
	if obs.has("navigation"):
		var navigation: Variant = obs.navigation
		if not navigation is Dictionary:
			return false
		if typeof(navigation.get("map_key", "")) != TYPE_STRING:
			return false
		for key in ["map_width", "map_height"]:
			if not _finite_number(navigation.get(key)) or float(navigation[key]) <= 0.0:
				return false
		if not navigation.get("walls", []) is Array or not navigation.get("exits", []) is Array:
			return false
		for wall in navigation.get("walls", []):
			if not wall is Dictionary:
				return false
			for key in ["x", "y", "w", "h"]:
				if not _finite_number(wall.get(key)):
					return false
			if float(wall.w) <= 0.0 or float(wall.h) <= 0.0:
				return false
		for exit_row in navigation.get("exits", []):
			if not exit_row is Dictionary or typeof(exit_row.get("to", "")) != TYPE_STRING:
				return false
			for key in ["x", "y", "w", "h"]:
				if not _finite_number(exit_row.get(key)):
					return false
			if float(exit_row.w) <= 0.0 or float(exit_row.h) <= 0.0:
				return false
	var bounds: Variant = obs.get("bounds")
	if bounds != null:
		if not bounds is Dictionary:
			return false
		for key in ["min_x", "min_y", "max_x", "max_y"]:
			if not _finite_number(bounds.get(key)):
				return false
		if float(bounds.max_x) <= float(bounds.min_x) or float(bounds.max_y) <= float(bounds.min_y):
			return false
	return true

static func _unit(dx: float, dy: float) -> Vector2:
	var v := Vector2(dx, dy)
	return v.normalized() if v.length_squared() > 0.000001 else Vector2.UP

static func _navigation_move(observation: Dictionary, destination: Vector2, reason: String, intended_exit := "") -> Dictionary:
	var current := Vector2(float(observation.player.x), float(observation.player.y))
	var delta := destination - current
	if delta.length() <= 2.0:
		return {"type": "none", "reason": "navigation_target_reached"}

	var navigation: Dictionary = observation.get("navigation", {})
	if navigation.is_empty():
		# Keep policy unit tests and older observation fixtures usable. Real
		# runtime observations always include collision geometry.
		var direct := _unit(delta.x, delta.y)
		return {"type": "move", "x": direct.x, "y": direct.y, "reason": reason}

	var map_size := Vector2(float(navigation.map_width), float(navigation.map_height))
	var path := Navigator.plan(
		map_size,
		navigation.get("walls", []),
		navigation.get("exits", []),
		current,
		destination,
		intended_exit
	)
	if path.is_empty():
		return {"type": "none", "reason": "navigation_no_safe_route", "goal": reason}
	if path.size() == 1:
		return {"type": "none", "reason": "navigation_staging_point_reached", "goal": reason}

	# The navigator omits the start-cell center only when the direct first
	# segment is clear, so path[1] is the next useful, safe waypoint.
	var waypoint: Vector2 = path[1]
	var step := waypoint - current
	if step.length() <= 2.0:
		return {"type": "none", "reason": "navigation_waypoint_reached", "goal": reason}
	var direction := _unit(step.x, step.y)
	return {"type": "move", "x": direction.x, "y": direction.y, "reason": reason, "route": "astar"}


static func _safe_escape_vector(px: float, py: float, tele: Dictionary, p: Dictionary, bounds: Dictionary) -> Vector2:
	var raw := _unit(float(tele.escape_x), float(tele.escape_y))
	if bounds.is_empty():
		return raw
	var min_x := float(bounds.min_x)
	var min_y := float(bounds.min_y)
	var max_x := float(bounds.max_x)
	var max_y := float(bounds.max_y)
	var lookahead := 95.0 if bool(p.dodge_ready) else minf(ESCAPE_LOOKAHEAD, maxf(24.0, float(tele.remaining) * 180.0))
	var intended := Vector2(px, py) + raw * lookahead
	var direct := Vector2(clampf(intended.x, min_x, max_x), clampf(intended.y, min_y, max_y))
	if direct.distance_to(intended) <= 0.5:
		return raw

	var origin := Vector2(float(tele.x), float(tele.y))
	var current_distance := Vector2(px, py).distance_to(origin)
	var best := raw
	var best_score := -INF
	# Search the full circle: at a corner, a viable escape can require moving
	# partly sideways or inward rather than continuing into a blocked edge.
	for degrees in range(-180, 181, 15):
		var candidate := raw.rotated(deg_to_rad(float(degrees)))
		var intended_end := Vector2(px, py) + candidate * lookahead
		var end := Vector2(clampf(intended_end.x, min_x, max_x), clampf(intended_end.y, min_y, max_y))
		var movement := end - Vector2(px, py)
		var moved := movement.length()
		if moved < 1.0:
			continue
		var progress := movement.dot(raw)
		var clearance := end.distance_to(origin) - current_distance
		var alignment := candidate.dot(raw)
		var score := progress + moved * 0.35 + clearance * 0.10 + alignment * 0.01
		if score > best_score:
			best_score = score
			best = candidate
	return best

static func decide(observation: Variant, heal_threshold := DEFAULT_HEAL_THRESHOLD) -> Dictionary:
	if not _valid_observation(observation):
		return {"type": "none", "reason": "invalid_observation"}
	if not _finite_number(heal_threshold) or float(heal_threshold) < 0.0 or float(heal_threshold) > 1.0:
		return {"type": "none", "reason": "invalid_policy_config"}
	var p: Dictionary = observation.player
	if p.dead or float(p.hp) <= 0.0:
		return {"type": "none", "reason": "player_dead"}
	var px := float(p.x)
	var py := float(p.y)

	# Survival first: only active telegraphs whose exact shape currently covers the hero are exposed here.
	for enemy in observation.enemies:
		var tele: Dictionary = enemy.get("telegraph", {})
		if not tele.get("active", false):
			continue
		var dx := px - float(tele.x)
		var dy := py - float(tele.y)
		if Vector2(dx, dy).length() <= float(tele.radius) + DODGE_MARGIN:
			var away := _safe_escape_vector(px, py, tele, p, observation.get("bounds", {}))
			var remaining := maxf(0.0, float(tele.get("remaining", 0.0)))
			# Leave the marked area first; spend dodge i-frames only near impact so
			# the roll can cross a shockwave or avoid the strike instead of ending early.
			if remaining > DODGE_COMMIT_WINDOW:
				return {"type": "move", "x": away.x, "y": away.y, "reason": "evade_telegraph_early"}
			if p.dodge_ready:
				return {"type": "dodge", "x": away.x, "y": away.y, "reason": "leave_boss_telegraph"}
			if p.block_ready and remaining <= PARRY_WINDOW:
				return {"type": "block", "reason": "perfect_parry_window"}
			return {"type": "move", "x": away.x, "y": away.y, "reason": "escape_telegraph_without_dodge"}

	var class_heal_threshold := 0.78 if str(observation.get("class", "")) == "rogue" else float(heal_threshold)
	if float(p.hp) / float(p.max_hp) <= class_heal_threshold and int(p.potions) > 0:
		return {"type": "heal", "reason": "low_health"}

	var targets: Array = []
	for enemy in observation.enemies:
		if enemy.get("targetable", true) and not enemy.get("dead", false):
			targets.append(enemy)
	if not targets.is_empty():
		var hero_class := str(observation.get("class", ""))
		var target: Dictionary = targets[0]
		var best_distance := INF
		for candidate in targets:
			var distance := Vector2(float(candidate.x) - px, float(candidate.y) - py).length()
			if distance < best_distance:
				best_distance = distance
				target = candidate
		# Rogue keeps the boss as its movement objective, but clears an add that
		# reaches melee range so it can gain normal combat XP and avoid being surrounded.
		if hero_class == "rogue":
			var boss_target: Dictionary = {}
			var close_add: Dictionary = {}
			var close_add_distance := INF
			for candidate in targets:
				if bool(candidate.get("boss", false)):
					boss_target = candidate
				elif not candidate.get("boss", false):
					var add_distance := Vector2(float(candidate.x) - px, float(candidate.y) - py).length()
					if add_distance <= ATTACK_RANGE and add_distance < close_add_distance:
						close_add_distance = add_distance
						close_add = candidate
			if not close_add.is_empty():
				target = close_add
			elif not boss_target.is_empty():
				target = boss_target
		var delta := Vector2(float(target.x) - px, float(target.y) - py)
		if bool(p.get("ult_ready", false)):
			return {"type": "ultimate", "reason": "class_ultimate_ready"}
		if hero_class == "rogue" and bool(p.get("signature_ready", false)):
			if not bool(p.get("sneaking", false)):
				return {"type": "sneak", "reason": "prepare_rogue_hidden_arrow"}
			return {"type": "signature", "reason": "rogue_hidden_khadang_arrow"}
		if hero_class == "rogue" and bool(target.get("boss", false)):
			var slots: Array = p.get("spell_slots", [])
			# Use the shared ranged Bolt while the hidden arrow is cooling down.
			if slots.size() > 1 and bool(slots[1].get("ready", false)) and delta.length() <= 84.0:
				return {"type": "cast", "slot": 1, "reason": "rogue_nova_on_close_boss"}
			if slots.size() > 0 and str(slots[0].get("id", "")) == "bolt" and bool(slots[0].get("ready", false)) and delta.length() <= 330.0:
				return {"type": "cast", "slot": 0, "reason": "rogue_bolt_ranged"}
			# Khadang Arrow reaches 460 px. Keep safe spacing between shots; nearby
			# adds are still attacked normally by the close-add target rule above.
			if delta.length() < 205.0:
				var retreat := _unit(-delta.x, -delta.y)
				return {"type": "move", "x": retreat.x, "y": retreat.y, "reason": "rogue_keep_boss_at_range"}
			if delta.length() > 265.0:
				var approach := _unit(delta.x, delta.y)
				return {"type": "move", "x": approach.x, "y": approach.y, "reason": "rogue_approach_arrow_range"}
			return {"type": "none", "reason": "rogue_hold_arrow_range"}
		if hero_class == "paladin" and bool(p.get("signature_ready", false)) and delta.length() <= 92.0:
			return {"type": "signature", "reason": "paladin_fire_walk_in_range"}
		if hero_class == "warrior" and bool(p.get("signature_ready", false)) and delta.length() <= 230.0:
			return {"type": "signature", "reason": "warrior_lasso_boss_stagger"}
		if hero_class == "mage":
			var slots: Array = p.get("spell_slots", [])
			# Nova is strongest at point-blank range; Bolt safely auto-aims across the arena.
			if slots.size() > 1 and bool(slots[1].get("ready", false)) and delta.length() <= 76.0:
				return {"type": "cast", "slot": 1, "reason": "mage_nova_in_range"}
			if slots.size() > 0 and bool(slots[0].get("ready", false)) and delta.length() <= 330.0:
				return {"type": "cast", "slot": 0, "reason": "mage_bolt_ranged"}
		if delta.length() <= ATTACK_RANGE:
			if p.attack_ready:
				return {"type": "attack", "target_id": target.id, "reason": "nearest_target_in_range"}
			# Do not walk away and re-approach on every attack cooldown tick.
			return {"type": "none", "reason": "hold_attack_range_during_cooldown"}
		return _navigation_move(
			observation,
			Vector2(float(target.x), float(target.y)),
			"approach_nearest_target"
		)

	# First interact with the current quest NPC/point when it is actually in
	# range. Its coordinates come from Game.compass_point(), the same source
	# used by the in-game compass and quest log.
	var objective: Dictionary = observation.get("objective", {})
	var objective_kind := str(objective.get("kind", ""))
	if objective_kind in ["npc", "quest_point"]:
		var objective_candidate: Dictionary = {}
		var objective_candidate_distance := INF
		for candidate in observation.interactables:
			var candidate_kind := str(candidate.get("kind", ""))
			if objective_kind == "quest_point" and candidate_kind != "quest_point":
				continue
			if objective_kind == "npc" and candidate_kind in ["quest_point", "strongbox", "ledger"]:
				continue
			var distance_to_objective := Vector2(float(candidate.x) - float(objective.x), float(candidate.y) - float(objective.y)).length()
			if distance_to_objective <= 150.0 and distance_to_objective < objective_candidate_distance:
				objective_candidate_distance = distance_to_objective
				objective_candidate = candidate
		if not objective_candidate.is_empty():
			var objective_position := Vector2(float(objective_candidate.x), float(objective_candidate.y))
			var target_distance := objective_position.distance_to(Vector2(px, py))
			if target_distance <= INTERACT_RANGE:
				return {"type": "interact", "target_id": objective_candidate.id, "reason": "quest_objective_interaction"}
			return _navigation_move(observation, objective_position, "approach_quest_objective")

	# Items are opportunistic objectives: approach only nearby map pickups, then
	# let the game's normal proximity collector update inventory and save state.
	var nearest_pickup: Dictionary = {}
	var nearest_pickup_distance := INF
	for pickup in observation.get("pickups", []):
		var pickup_distance := Vector2(float(pickup.x) - px, float(pickup.y) - py).length()
		if pickup_distance < nearest_pickup_distance:
			nearest_pickup_distance = pickup_distance
			nearest_pickup = pickup
	if not nearest_pickup.is_empty() and nearest_pickup_distance <= PICKUP_SEEK_RANGE:
		if nearest_pickup_distance > 26.0:
			var pickup_action := _navigation_move(
				observation,
				Vector2(float(nearest_pickup.x), float(nearest_pickup.y)),
				"approach_item_pickup"
			)
			# Preserve the observed pickup identity through navigation so QA can
			# verify which real world item the policy is approaching.
			pickup_action["item_id"] = str(nearest_pickup.get("id", ""))
			return pickup_action
		return {"type": "none", "reason": "item_collection_pending"}

	# Follow the exact target selected by the game's quest compass. If the
	# destination is a boss, enemy combat above takes over once it spawns.
	if not objective.is_empty():
		var objective_position := Vector2(float(objective.x), float(objective.y))
		var objective_delta := objective_position - Vector2(px, py)
		if objective_delta.length() > 24.0:
			var move_reason := "approach_quest_objective" if objective_kind in ["npc", "quest_point"] else "follow_quest_compass"
			var target_exit := str(objective.get("map_key", "")) if bool(objective.get("is_exit", false)) else ""
			return _navigation_move(observation, objective_position, move_reason, target_exit)

	var nearby: Array = []
	for item in observation.interactables:
		if Vector2(float(item.x) - px, float(item.y) - py).length() <= INTERACT_RANGE:
			nearby.append(item)
	if not nearby.is_empty():
		var target: Dictionary = nearby[0]
		var best_distance := INF
		for candidate in nearby:
			var distance := Vector2(float(candidate.x) - px, float(candidate.y) - py).length()
			if distance < best_distance:
				best_distance = distance
				target = candidate
		return {"type": "interact", "target_id": target.id, "reason": "nearest_interactable"}
	return {"type": "none", "reason": "no_current_objective"}

func _apply(action: Dictionary, observation: Dictionary) -> void:
	if not is_instance_valid(player):
		return
	var kind := str(action.get("type", "none"))
	match kind:
		"move":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2(float(action.x), float(action.y)).limit_length(1.0)
		"dodge":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2(float(action.x), float(action.y)).limit_length(1.0)
			player.dodge()
		"block":
			player.joy = Vector2.ZERO
			player.hold_block = true
			if not player.blocking:
				player.block_start()
		"heal":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			player.drink()
		"cast":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			var slot_index := int(action.get("slot", -1))
			if slot_index >= 0 and slot_index < Game.slots().size() and player.get("caster") != null:
				player.caster.cast_slot(slot_index)
		"sneak":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			if not player.sneaking:
				player.toggle_sneak()
		"signature":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			player.signature()
		"ultimate":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			if player.get("caster") != null and player.caster.ult_ready():
				player.caster.ultimate()
		"attack":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			player.attack()
		"interact":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			var wanted := str(action.get("target_id", ""))
			for npc in get_tree().get_nodes_in_group("npcs"):
				if is_instance_valid(npc) and str(npc.get_instance_id()) == wanted and npc.global_position.distance_to(player.global_position) <= INTERACT_RANGE:
					player.interact.emit(npc)
					break
		_:
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO

func _bosses_alive() -> int:
	if not is_instance_valid(player) or player.world == null:
		return 0
	var count := 0
	for enemy in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(enemy) and enemy.world == player.world and not enemy.dead:
			count += 1
	return count

func _boss_was_present() -> bool:
	return _boss_seen

var _boss_seen := false

func _write_event(event: Dictionary) -> void:
	if log_file != null:
		log_file.store_line(JSON.stringify(event))
		log_file.flush()

func _finish(reason: String) -> void:
	if not active:
		return
	active = false
	finish_reason = reason
	if is_instance_valid(player):
		player.joy = Vector2.ZERO
		player.hold_block = false
		if player.blocking:
			player.block_end()
	var boss_hp := -1.0
	var boss_max_hp := -1.0
	var boss_name := ""
	if is_instance_valid(player) and player.world != null:
		for boss in get_tree().get_nodes_in_group("bosses"):
			if is_instance_valid(boss) and boss.world == player.world:
				_boss_seen = true
				boss_hp = float(boss.hp)
				boss_max_hp = float(boss.max_hp)
				boss_name = str(boss.type)
				break
	var picked_value: Variant = Game.state.get("picked", [])
	var picked_count: int = 0
	if picked_value is Array:
		picked_count = picked_value.size()
	var quest_state := {
		"q1": Game.q(1),
		"q1_step": Game.quest_step("q1") if Game.q(1) != "not_started" else "",
		"q2": Game.q(2),
		"q3": Game.q(3)
	}
	var summary := {
		"schema_version": SCHEMA_VERSION,
		"finish_reason": reason,
		"elapsed_seconds": elapsed,
		"class": str(Game.cls),
		"quest_state": quest_state,
		"items_picked": picked_count,
		"map": str(player.world.key) if is_instance_valid(player) and player.world != null else "",
		"player_dead": bool(player.dead) if is_instance_valid(player) else true,
		"player_hp": float(Game.hp),
		"player_max_hp": float(Game.max_hp()),
		"damage_taken": float(player.damage_taken) if is_instance_valid(player) else 0.0,
		"swings": int(player.swings) if is_instance_valid(player) else 0,
		"hits_landed": int(player.hits_landed) if is_instance_valid(player) else 0,
		"dodges": int(player.rolls_n) if is_instance_valid(player) else 0,
		"blocks": int(player.blocks) if is_instance_valid(player) else 0,
		"parries": int(player.parries) if is_instance_valid(player) else 0,
		"boss_type": boss_name,
		"boss_hp": boss_hp,
		"boss_max_hp": boss_max_hp
	}
	last_summary = summary.duplicate(true)
	_write_event({"event": "session_finished", "summary": summary})
	if log_file != null:
		log_file.close()
	var summary_file := FileAccess.open(session_dir.path_join("summary.json"), FileAccess.WRITE)
	if summary_file != null:
		summary_file.store_string(JSON.stringify(summary, "\t"))
		summary_file.close()
	else:
		push_error("Offline agent could not write summary.json.")
	var viewport_texture: ViewportTexture = get_viewport().get_texture()
	if viewport_texture != null:
		var image: Image = viewport_texture.get_image()
		if image != null and image.get_width() > 0 and image.get_height() > 0:
			image.save_png(session_dir.path_join("final.png"))
		else:
			push_warning("Offline agent screenshot was unavailable in this renderer.")
	else:
		push_warning("Offline agent viewport texture was unavailable.")
	set_physics_process(false)
	print("OFFLINE_AGENT_RESULT " + JSON.stringify(summary))
