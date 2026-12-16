extends Node
## Opt-in Godot runtime adapter for the API-free offline player agent.
## Attach only in an explicit QA run; never changes production combat or game scripts.

const Navigator = preload("res://experiments/offline-agent/godot/offline_agent_navigator.gd")

const SCHEMA_VERSION := 1
const DECISION_INTERVAL := 0.10
const ATTACK_RANGE := 64.0
const INTERACT_RANGE := 72.0
const DODGE_MARGIN := 28.0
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
var navigation_enabled := false
var prepare_for_boss := false
var preparation_done := false
var merchant_target_reported := false
var merchant_purchase_pending := false
var merchant_purchase_gold_before := 0
var merchant_purchase_potions_before := 0
var merchant_purchase_attempts := 0
var merchant_purchase_verified := 0
var merchant_initial_gold := 0
var merchant_initial_potions := 0

func start(hero: Node, max_seconds := 35.0, run_id := "", enable_navigation := false, prepare_for_boss_run := false) -> void:
	player = hero
	navigation_enabled = enable_navigation
	prepare_for_boss = prepare_for_boss_run
	preparation_done = false
	merchant_target_reported = false
	merchant_purchase_pending = false
	merchant_purchase_gold_before = 0
	merchant_purchase_potions_before = 0
	merchant_purchase_attempts = 0
	merchant_purchase_verified = 0
	merchant_initial_gold = int(Game.state.get("gold", 0))
	merchant_initial_potions = int(Game.state.get("potions", 0))
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	_write_event({"event": "session_started", "schema_version": SCHEMA_VERSION, "class": str(Game.cls), "map": str(player.world.key), "duration_limit": duration, "navigation_enabled": navigation_enabled})

func _physics_process(dt: float) -> void:
	if not active:
		return
	if get_tree().paused:
		_advance_dialogue()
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
		if not is_instance_valid(npc) or not npc.is_inside_tree():
			continue
		var d: float = npc.global_position.distance_to(ppos)
		if d <= INTERACT_RANGE:
			interactables.append({
				"id": str(npc.get_instance_id()),
				"x": npc.global_position.x,
				"y": npc.global_position.y,
				"npc_id": str(npc.get_meta("id", "")),
				"point_id": str(npc.get_meta("point_id", ""))
			})

	var caster_busy: bool = player.caster.busy() if player.get("caster") != null else false
	var result := {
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
		"enemies": enemies,
		"interactables": interactables
	}
	if navigation_enabled:
		var nav := _observe_navigation(ppos)
		result["navigation"] = nav
		# During the resupply objective, don't interact with a different nearby
		# villager just because their collider happens to be closer.
		if str(nav.get("objective", "")) == "resupply_at_sindokht":
			var merchant_id := str(nav.get("target_npc_id", ""))
			var merchant_only: Array = []
			for item in interactables:
				if str(item.get("id", "")) == merchant_id:
					merchant_only.append(item)
			result["interactables"] = merchant_only
	return result

func _observe_navigation(ppos: Vector2) -> Dictionary:
	var current_map := str(player.world.key)
	var target: Dictionary = Game.quest_target()
	var compass: Dictionary = Game.compass_point(current_map)
	var wall_rows: Array = []
	for wall in player.world.wall_rects:
		wall_rows.append({
			"x": wall.position.x, "y": wall.position.y,
			"w": wall.size.x, "h": wall.size.y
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
			"x": exit_rect.position.x, "y": exit_rect.position.y,
			"w": exit_rect.size.x, "h": exit_rect.size.y
		})
	var navigation := {
		"enabled": true,
		"current_map": current_map,
		"target_map": "",
		"target_kind": "",
		"has_target": false,
		"target_x": 0.0,
		"target_y": 0.0,
		"has_waypoint": false,
		"waypoint_x": 0.0,
		"waypoint_y": 0.0,
		"waypoint_kind": "",
		"next_map": "",
		"map_width": float(player.world.size.x),
		"map_height": float(player.world.size.y),
		"walls": wall_rows,
		"exits": exit_rows,
		"objective": Game.objective(),
		"tutorial_step": "",
		"training_live": false,
		"training_post_x": 0.0,
		"training_post_y": 0.0,
		"player_x": ppos.x,
		"player_y": ppos.y
	}
	if not target.is_empty() and target.has("map") and target.has("pos"):
		var target_pos: Vector2 = target["pos"]
		navigation["target_map"] = str(target["map"])
		navigation["target_kind"] = str(target.get("kind", ""))
		navigation["has_target"] = true
		navigation["target_x"] = target_pos.x
		navigation["target_y"] = target_pos.y
	if compass.has("pos"):
		var waypoint: Vector2 = compass["pos"]
		navigation["has_waypoint"] = true
		navigation["waypoint_x"] = waypoint.x
		navigation["waypoint_y"] = waypoint.y
		navigation["waypoint_kind"] = str(compass.get("kind", ""))
		navigation["next_map"] = str(compass.get("to", current_map))
	# quest_target() returns the target exit position but not its destination map.
	# Resolve the authored exit containing that target so A* keeps only that portal open.
	if str(target.get("kind", "")) == "exit" and target.has("pos"):
		var target_position: Vector2 = target["pos"]
		for exit_row in exit_rows:
			var portal := Rect2(float(exit_row.x), float(exit_row.y), float(exit_row.w), float(exit_row.h))
			if portal.grow(4.0).has_point(target_position):
				navigation["next_map"] = str(exit_row.get("to", ""))
				break
	if Game.Tut.drilling() and player.world.training != null and is_instance_valid(player.world.training.post):
		var training_post: Vector2 = player.world.training.post.global_position
		navigation["target_map"] = current_map
		navigation["target_kind"] = "training"
		navigation["has_target"] = true
		navigation["target_x"] = training_post.x
		navigation["target_y"] = training_post.y
		navigation["has_waypoint"] = false
		navigation["tutorial_step"] = Game.Tut.step()
		navigation["training_live"] = bool(player.world.training._live)
		navigation["training_post_x"] = training_post.x
		navigation["training_post_y"] = training_post.y
	# After the tutorial, make the first visit to Sindokht's actual shop.
	# The agent must interact with the live NPC and spend the real starting purse.
	if prepare_for_boss and not preparation_done and current_map == "village" and Game.Tut.step() in ["done", "skipped"]:
		for npc in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(npc) and npc.is_inside_tree() and player.world.ysort.is_ancestor_of(npc) and str(npc.get_meta("id", "")) == "merchant":
				navigation["target_map"] = current_map
				navigation["target_kind"] = "npc"
				navigation["has_target"] = true
				navigation["target_x"] = npc.global_position.x
				navigation["target_y"] = npc.global_position.y
				navigation["target_npc_id"] = str(npc.get_instance_id())
				navigation["objective"] = "resupply_at_sindokht"
				if not merchant_target_reported:
					_write_event({"event": "merchant_target_selected", "npc_id": str(npc.get_instance_id()), "gold": int(Game.state.get("gold", 0)), "potions": int(Game.state.get("potions", 0))})
					merchant_target_reported = true
				break
	return navigation

func _advance_dialogue() -> void:
	if not is_instance_valid(player) or player.world == null:
		return
	var main_node: Node = player.world.get_parent()
	if main_node == null:
		return
	var hud: Variant = main_node.get("hud")
	if hud == null:
		return
	var dialogue: Variant = hud.get("dialogue")
	if dialogue != null and bool(dialogue.get("visible")):
		if dialogue.choosing():
			var choices: Variant = dialogue.get("_choice_box")
			if choices is VBoxContainer:
				for child in choices.get_children():
					if child is Button and not child.disabled:
						_write_event({"event": "dialogue_choice", "label": child.text})
						child.emit_signal("pressed")
						return
		dialogue.advance()
		return
	# Buy only through the live shop's HP-potion button and verify the
	# resulting inventory/gold change on the following paused frame.
	if prepare_for_boss and not preparation_done:
		var shop: Variant = hud.get("shop")
		if shop != null and bool(shop.visible) and str(shop.vendor) == "merchant":
			var current_gold := int(Game.state.get("gold", 0))
			var current_potions := int(Game.state.get("potions", 0))
			if merchant_purchase_pending:
				if current_gold < merchant_purchase_gold_before and current_potions > merchant_purchase_potions_before:
					merchant_purchase_verified += 1
					_write_event({
						"event": "shop_purchase_verified", "item_id": "hp_potion",
						"gold_before": merchant_purchase_gold_before, "gold_after": current_gold,
						"potions_before": merchant_purchase_potions_before, "potions_after": current_potions
					})
				else:
					_write_event({
						"event": "shop_purchase_not_verified", "item_id": "hp_potion",
						"gold": current_gold, "potions": current_potions, "attempt": merchant_purchase_attempts
					})
				merchant_purchase_pending = false
				if merchant_purchase_attempts >= 3 and merchant_purchase_verified == 0:
					preparation_done = true
					_write_event({"event": "shop_resupply_failed", "reason": "purchase_not_verified", "gold": current_gold, "potions": current_potions})
					shop.close()
					return
			if current_potions < 7 and current_gold >= 8 and merchant_purchase_attempts < 9:
				var catalog: Array = Game.shop_catalog("merchant")
				for i in catalog.size():
					if str(catalog[i].get("id", "")) == "hp_potion" and i < shop.grid.get_child_count():
						var card: Variant = shop.grid.get_child(i)
						if card is Button and not card.disabled:
							merchant_purchase_attempts += 1
							merchant_purchase_pending = true
							merchant_purchase_gold_before = current_gold
							merchant_purchase_potions_before = current_potions
							_write_event({"event": "shop_purchase_attempt", "item_id": "hp_potion", "gold_before": current_gold, "potions_before": current_potions, "attempt": merchant_purchase_attempts})
							card.emit_signal("pressed")
							return
			preparation_done = true
			_write_event({
				"event": "shop_resupply_complete", "gold_before": merchant_initial_gold,
				"gold_remaining": current_gold, "gold_spent": merchant_initial_gold - current_gold,
				"potions_before": merchant_initial_potions, "potions": current_potions,
				"potion_gain": current_potions - merchant_initial_potions,
				"verified_purchase_count": merchant_purchase_verified
			})
			shop.close()

func _observe_spell_slots() -> Array:
	var slots: Array = []
	if player.get("caster") == null:
		return slots
	for spell_id in Game.slots():
		var id := str(spell_id)
		slots.append({"id": id, "ready": player.caster.block(id) == ""})
	return slots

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
	if not obs.get("enemies", []) is Array or not obs.get("interactables", []) is Array or not obs.get("player", {}).get("spell_slots", []) is Array:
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
		for key in ["npc_id", "point_id"]:
			if item.has(key) and typeof(item.get(key)) != TYPE_STRING:
				return false
	var navigation: Variant = obs.get("navigation")
	if navigation != null:
		if not navigation is Dictionary:
			return false
		for key in ["enabled", "has_target", "has_waypoint", "training_live"]:
			if navigation.has(key) and typeof(navigation.get(key)) != TYPE_BOOL:
				return false
		for key in ["current_map", "target_map", "target_kind", "waypoint_kind", "next_map", "tutorial_step", "objective"]:
			if navigation.has(key) and typeof(navigation.get(key)) != TYPE_STRING:
				return false
		if bool(navigation.get("enabled", false)):
			if not _finite_number(navigation.get("player_x")) or not _finite_number(navigation.get("player_y")):
				return false
			if bool(navigation.get("has_target", false)):
				if not _finite_number(navigation.get("target_x")) or not _finite_number(navigation.get("target_y")):
					return false
			if bool(navigation.get("has_waypoint", false)):
				if not _finite_number(navigation.get("waypoint_x")) or not _finite_number(navigation.get("waypoint_y")):
					return false
			if navigation.has("map_width") or navigation.has("map_height"):
				for key in ["map_width", "map_height"]:
					if not _finite_number(navigation.get(key)) or float(navigation[key]) <= 0.0:
						return false
				if not navigation.get("walls", []) is Array or not navigation.get("exits", []) is Array:
					return false
				for rect in navigation.get("walls", []) + navigation.get("exits", []):
					if not rect is Dictionary:
						return false
					for key in ["x", "y", "w", "h"]:
						if not _finite_number(rect.get(key)):
							return false
					if float(rect.w) <= 0.0 or float(rect.h) <= 0.0:
						return false
			if str(navigation.get("tutorial_step", "")) != "":
				if not _finite_number(navigation.get("training_post_x")) or not _finite_number(navigation.get("training_post_y")):
					return false
	return true

static func _unit(dx: float, dy: float) -> Vector2:
	var v := Vector2(dx, dy)
	return v.normalized() if v.length_squared() > 0.000001 else Vector2.UP

static func _navigation_move(observation: Dictionary, destination: Vector2, reason: String, intended_exit := "") -> Dictionary:
	var current := Vector2(float(observation.player.x), float(observation.player.y))
	if current.distance_to(destination) <= 2.0:
		return {"type": "none", "reason": "navigation_target_reached"}
	var navigation: Dictionary = observation.get("navigation", {})
	if not navigation.has("map_width") or not navigation.has("map_height"):
		var direct := _unit(destination.x - current.x, destination.y - current.y)
		return {"type": "move", "x": direct.x, "y": direct.y, "reason": reason}
	var map_size := Vector2(float(navigation.map_width), float(navigation.map_height))
	var path: PackedVector2Array = Navigator.plan(
		map_size, navigation.get("walls", []), navigation.get("exits", []),
		current, destination, intended_exit
	)
	if path.is_empty():
		return {"type": "none", "reason": "navigation_no_safe_route", "goal": reason}
	if path.size() == 1:
		return {"type": "none", "reason": "navigation_staging_point_reached", "goal": reason}
	var waypoint: Vector2 = path[1]
	var step := waypoint - current
	if step.length() <= 2.0:
		return {"type": "none", "reason": "navigation_waypoint_reached", "goal": reason}
	var direction := _unit(step.x, step.y)
	return {
		"type": "move", "x": direction.x, "y": direction.y,
		"reason": reason, "route": "astar",
		"waypoint_x": waypoint.x, "waypoint_y": waypoint.y
	}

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
		if not enemy.get("targetable", true) or not tele.get("active", false):
			continue
		var dx := px - float(tele.x)
		var dy := py - float(tele.y)
		if Vector2(dx, dy).length() <= float(tele.radius) + DODGE_MARGIN:
			# The real player shield parries within its first 0.2 s. Raise it for
			# imminent marked hits that are too close to safely roll away from.
			if float(tele.get("remaining", 1.0)) <= 0.2 and bool(p.get("block_ready", false)):
				return {"type": "block", "reason": "parry_imminent_boss_telegraph"}
			var away := _unit(float(tele.escape_x), float(tele.escape_y))
			if p.dodge_ready:
				return {"type": "dodge", "x": away.x, "y": away.y, "reason": "leave_boss_telegraph"}
			# Keep moving out of danger while dodge is cooling down.
			# A premature held block rarely parries and drains stamina.
			return {"type": "move", "x": away.x, "y": away.y, "reason": "escape_telegraph_without_dodge"}

	var class_heal_threshold := 0.78 if str(observation.get("class", "")) == "rogue" else float(heal_threshold)
	if float(p.hp) / float(p.max_hp) <= class_heal_threshold and int(p.potions) > 0:
		return {"type": "heal", "reason": "low_health"}

	var navigation: Dictionary = observation.get("navigation", {})
	var navigation_active := bool(navigation.get("enabled", false))
	if navigation_active:
		var tutorial_step := str(navigation.get("tutorial_step", ""))
		if tutorial_step != "":
			var post := Vector2(float(navigation.get("training_post_x", px)), float(navigation.get("training_post_y", py)))
			var to_post := post - Vector2(px, py)
			var post_distance := to_post.length()
			if tutorial_step in ["strike", "heavy"]:
				if post_distance <= 72.0:
					return {"type": "attack" if tutorial_step == "strike" else "heavy", "reason": "tutorial_" + tutorial_step}
				var toward_post := _unit(to_post.x, to_post.y)
				return {"type": "move", "x": toward_post.x, "y": toward_post.y, "reason": "reach_training_post"}
			if tutorial_step == "roll":
				if not bool(navigation.get("training_live", false)):
					return {"type": "none", "reason": "wait_for_training_roll_mark"}
				var away := _unit(px - post.x, py - post.y)
				if Vector2(px - post.x, py - post.y).length() < 0.5:
					away = Vector2.RIGHT
				var lateral := Vector2(-away.y, away.x).normalized()
				if p.dodge_ready:
					return {"type": "dodge", "x": lateral.x, "y": lateral.y,
						"reason": "complete_training_roll"}
					
					
				return {"type": "move", "x": lateral.x, "y": lateral.y, "reason": "leave_training_roll_mark"}
			if tutorial_step == "block":
					
				return {"type": "block", "reason": "complete_training_block"} if bool(navigation.get("training_live", false)) and p.block_ready else {"type": "none", "reason": "wait_for_training_block_mark"}
			if tutorial_step == "spell":
				var training_slots: Array = p.get("spell_slots", [])
				for i in training_slots.size():
					if bool(training_slots[i].get("ready", false)):
						return {"type": "cast", "slot": i, "reason": "complete_training_spell"}
				return {"type": "none", "reason": "training_spell_not_ready"}
			if tutorial_step == "sig":
				return {"type": "signature", "reason": "complete_training_signature"} if bool(p.get("signature_ready", false)) else {"type": "none", "reason": "training_signature_not_ready"}
			return {"type": "none", "reason": "unknown_training_step"}

	var targets: Array = []
	for enemy in observation.enemies:
		if enemy.get("targetable", true) and not enemy.get("dead", false):
			targets.append(enemy)
	if navigation_active:
		var current_map := str(navigation.get("current_map", ""))
		var target_map := str(navigation.get("target_map", ""))
		var target_kind := str(navigation.get("target_kind", ""))
		var boss_objective := bool(navigation.get("has_target", false)) and target_map == current_map and target_kind == "boss"
		var local_targets: Array = []
		for enemy in targets:
			var distance := Vector2(float(enemy.x) - px, float(enemy.y) - py).length()
			if bool(enemy.get("boss", false)):
				if boss_objective or distance <= 150.0:
					local_targets.append(enemy)
			elif distance <= 185.0:
				local_targets.append(enemy)
		targets = local_targets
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
		# Combat pursuit must use the same collision-aware route as quest travel.
		# A direct enemy vector can point through authored walls and leave the
		# agent issuing identical movement commands without making progress.
		if navigation_active and navigation.has("map_width") and navigation.has("map_height"):
			return _navigation_move(observation, Vector2(float(target.x), float(target.y)), "approach_nearest_target")
		var direction := _unit(delta.x, delta.y)
		return {"type": "move", "x": direction.x, "y": direction.y, "reason": "approach_nearest_target"}

	if navigation_active:
		var route_current_map := str(navigation.get("current_map", ""))
		var route_target_map := str(navigation.get("target_map", ""))
		var route_target_kind := str(navigation.get("target_kind", ""))
		var destination := Vector2.ZERO
		var has_destination := false
		var destination_reason := ""
		if bool(navigation.get("has_target", false)) and route_target_map == route_current_map:
			destination = Vector2(float(navigation.target_x), float(navigation.target_y))
			has_destination = true
			destination_reason = "navigate_to_objective"
		elif bool(navigation.get("has_waypoint", false)):
			destination = Vector2(float(navigation.waypoint_x), float(navigation.waypoint_y))
			has_destination = true
			destination_reason = "navigate_to_map_exit"
		if not has_destination:
			return {"type": "none", "reason": "navigation_target_unavailable"}
		var to_destination := destination - Vector2(px, py)
		if route_target_map == route_current_map and route_target_kind in ["npc", "quest_point"] and to_destination.length() <= INTERACT_RANGE:
			var best: Dictionary = {}
			var best_distance := INF
			for item in observation.interactables:
				var distance := Vector2(float(item.x) - destination.x, float(item.y) - destination.y).length()
				if distance <= 96.0 and distance < best_distance:
					best = item
					best_distance = distance
			if not best.is_empty():
				return {"type": "interact", "target_id": str(best.id), "reason": "interact_with_quest_objective"}
		var intended_exit := ""
		if destination_reason == "navigate_to_map_exit":
			intended_exit = str(navigation.get("next_map", ""))
		elif route_target_kind == "exit":
			intended_exit = str(navigation.get("next_map", ""))
		return _navigation_move(observation, destination, destination_reason, intended_exit)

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
		"heavy":
			player.hold_block = false
			if player.blocking:
				player.block_end()
			player.joy = Vector2.ZERO
			player.attack(true)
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
	var summary := {
		"schema_version": SCHEMA_VERSION,
		"finish_reason": reason,
		"elapsed_seconds": elapsed,
		"class": str(Game.cls),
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
