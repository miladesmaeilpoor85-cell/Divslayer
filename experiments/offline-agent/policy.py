"""Deterministic, API-free policy core for Divslayer QA.

This module consumes a deliberately small JSON observation contract. It does not
read game files, execute scripts, or issue input itself; a Godot-side adapter must
supply observations and enforce the returned allowlisted action.
"""
from __future__ import annotations

import math
from typing import Any

SCHEMA_VERSION = 1
DEFAULT_HEAL_THRESHOLD = 0.70
ATTACK_RANGE = 64.0
INTERACT_RANGE = 72.0
DODGE_MARGIN = 28.0


def _number(value: Any) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(float(value))


def _valid_observation(obs: Any) -> bool:
    if not isinstance(obs, dict) or obs.get("schema_version") != SCHEMA_VERSION:
        return False
    player = obs.get("player")
    if not isinstance(player, dict):
        return False
    required_numbers = ("x", "y", "hp", "max_hp")
    if not all(_number(player.get(key)) for key in required_numbers):
        return False
    if float(player["max_hp"]) <= 0 or float(player["hp"]) < 0:
        return False
    for key in ("dead", "attack_ready", "dodge_ready", "block_ready"):
        if not isinstance(player.get(key), bool):
            return False
    if not isinstance(player.get("ult_ready", False), bool):
        return False
    for key in ("signature_ready", "sneaking"):
        if key in player and not isinstance(player[key], bool):
            return False
    if not isinstance(player.get("potions"), int) or isinstance(player.get("potions"), bool) or player["potions"] < 0:
        return False
    slots = player.get("spell_slots", [])
    if not isinstance(slots, list) or any(
        not isinstance(slot, dict) or not isinstance(slot.get("id"), str)
        or not isinstance(slot.get("ready"), bool) for slot in slots
    ):
        return False
    enemies = obs.get("enemies", [])
    interactables = obs.get("interactables", [])
    if not isinstance(enemies, list) or not isinstance(interactables, list):
        return False
    for enemy in enemies:
        if not isinstance(enemy, dict) or not isinstance(enemy.get("id"), str):
            return False
        if "boss" in enemy and not isinstance(enemy["boss"], bool):
            return False
        if not _number(enemy.get("x")) or not _number(enemy.get("y")):
            return False
        if not isinstance(enemy.get("targetable", True), bool):
            return False
        telegraph = enemy.get("telegraph")
        if telegraph is not None:
            if not isinstance(telegraph, dict) or not isinstance(telegraph.get("active"), bool):
                return False
            if "kind" in telegraph and not isinstance(telegraph["kind"], str):
                return False
            if telegraph["active"]:
                if not all(_number(telegraph.get(k)) for k in ("x", "y", "radius", "escape_x", "escape_y", "remaining")):
                    return False
                if float(telegraph["radius"]) < 0 or float(telegraph["remaining"]) < 0:
                    return False
                if math.hypot(float(telegraph["escape_x"]), float(telegraph["escape_y"])) < 0.5:
                    return False
    for item in interactables:
        if not isinstance(item, dict) or not isinstance(item.get("id"), str):
            return False
        if not _number(item.get("x")) or not _number(item.get("y")):
            return False
        for key in ("npc_id", "point_id"):
            if key in item and not isinstance(item[key], str):
                return False
    navigation = obs.get("navigation")
    if navigation is not None:
        if not isinstance(navigation, dict):
            return False
        for key in ("enabled", "has_target", "has_waypoint", "training_live"):
            if key in navigation and not isinstance(navigation[key], bool):
                return False
        for key in ("current_map", "target_map", "target_kind", "waypoint_kind", "next_map", "tutorial_step", "objective"):
            if key in navigation and not isinstance(navigation[key], str):
                return False
        if navigation.get("enabled", False):
            if not all(_number(navigation.get(k)) for k in ("player_x", "player_y")):
                return False
            if navigation.get("has_target", False) and not all(_number(navigation.get(k)) for k in ("target_x", "target_y")):
                return False
            if navigation.get("has_waypoint", False) and not all(_number(navigation.get(k)) for k in ("waypoint_x", "waypoint_y")):
                return False
            if navigation.get("tutorial_step", "") and not all(_number(navigation.get(k)) for k in ("training_post_x", "training_post_y")):
                return False
    return True


def _unit_vector(dx: float, dy: float) -> tuple[float, float]:
    length = math.hypot(dx, dy)
    if length < 1e-9:
        return (0.0, -1.0)
    return (max(-1.0, min(1.0, dx / length)), max(-1.0, min(1.0, dy / length)))


def decide(observation: Any, heal_threshold: float = DEFAULT_HEAL_THRESHOLD) -> dict[str, Any]:
    """Return one bounded action. Invalid observations always produce 'none'."""
    if not _valid_observation(observation):
        return {"type": "none", "reason": "invalid_observation"}
    if not _number(heal_threshold) or not 0.0 <= float(heal_threshold) <= 1.0:
        return {"type": "none", "reason": "invalid_policy_config"}

    player = observation["player"]
    if player["dead"] or float(player["hp"]) <= 0:
        return {"type": "none", "reason": "player_dead"}

    px, py = float(player["x"]), float(player["y"])
    hp_ratio = float(player["hp"]) / float(player["max_hp"])

    # Survival decisions outrank healing, targeting, and interaction.
    for enemy in observation.get("enemies", []):
        telegraph = enemy.get("telegraph")
        if not enemy.get("targetable", True) or not telegraph or not telegraph.get("active"):
            continue
        dx = px - float(telegraph["x"])
        dy = py - float(telegraph["y"])
        distance = math.hypot(dx, dy)
        hazard_kind = telegraph.get("kind", "shape")
        remaining = float(telegraph["remaining"])
        vx, vy = _unit_vector(float(telegraph["escape_x"]), float(telegraph["escape_y"]))
        if hazard_kind == "wave":
            # The bossfx engine registers damage only at the expanding ring's
            # contact frame. Roll through it on that frame to earn a perfect dodge.
            if remaining <= 0.22:
                if player["dodge_ready"]:
                    return {"type": "dodge", "x": vx, "y": vy, "reason": "perfect_dodge_expanding_wave"}
                return {"type": "move", "x": vx, "y": vy, "reason": "escape_expanding_wave_without_dodge"}
            continue
        if hazard_kind == "lob":
            # A falling boulder has a fixed landing point and a countdown.
            if remaining <= 0.72:
                if remaining <= 0.18 and player["dodge_ready"]:
                    return {"type": "dodge", "x": vx, "y": vy, "reason": "dodge_falling_boulder"}
                return {"type": "move", "x": vx, "y": vy, "reason": "leave_falling_boulder_zone"}
            continue
        if distance <= float(telegraph["radius"]) + DODGE_MARGIN:
            vx, vy = _unit_vector(float(telegraph["escape_x"]), float(telegraph["escape_y"]))
            if player["dodge_ready"]:
                return {"type": "dodge", "x": vx, "y": vy, "reason": "leave_boss_telegraph"}
            return {"type": "move", "x": vx, "y": vy, "reason": "escape_telegraph_without_dodge"}

    class_heal_threshold = 0.78 if observation.get("class") == "rogue" else float(heal_threshold)
    if hp_ratio <= class_heal_threshold and player["potions"] > 0:
        return {"type": "heal", "reason": "low_health"}

    navigation = observation.get("navigation", {})
    navigation_enabled = bool(navigation.get("enabled", False))

    # Complete Rostam's real tutorial in order before attempting the story route.
    # Training marks are separate from boss telegraphs, so the runtime adapter
    # supplies the current drill step and whether its harmless mark is live.
    if navigation_enabled:
        tutorial_step = str(navigation.get("tutorial_step", ""))
        if tutorial_step:
            tx = float(navigation.get("training_post_x", px))
            ty = float(navigation.get("training_post_y", py))
            training_delta = (tx - px, ty - py)
            training_distance = math.hypot(*training_delta)
            if tutorial_step in ("strike", "heavy"):
                if training_distance <= 72.0:
                    return {"type": "attack" if tutorial_step == "strike" else "heavy", "reason": f"tutorial_{tutorial_step}"}
                vx, vy = _unit_vector(*training_delta)
                return {"type": "move", "x": vx, "y": vy, "reason": "reach_training_post"}
            if tutorial_step == "roll":
                if not navigation.get("training_live", False):
                    return {"type": "none", "reason": "wait_for_training_roll_mark"}
                vx, vy = _unit_vector(px - tx, py - ty)
                if math.hypot(vx, vy) < 0.1:
                    vx, vy = (1.0, 0.0)
                if player["dodge_ready"]:
                    return {"type": "dodge", "x": vx, "y": vy, "reason": "complete_training_roll"}
                return {"type": "move", "x": vx, "y": vy, "reason": "leave_training_roll_mark"}
            if tutorial_step == "block":
                return {"type": "block", "reason": "complete_training_block"} if navigation.get("training_live", False) else {"type": "none", "reason": "wait_for_training_block_mark"}
            if tutorial_step == "spell":
                slots = player.get("spell_slots", [])
                for index, slot in enumerate(slots):
                    if slot.get("ready", False):
                        return {"type": "cast", "slot": index, "reason": "complete_training_spell"}
                return {"type": "none", "reason": "training_spell_not_ready"}
            if tutorial_step == "sig":
                return {"type": "signature", "reason": "complete_training_signature"} if player.get("signature_ready", False) else {"type": "none", "reason": "training_signature_not_ready"}
            return {"type": "none", "reason": "unknown_training_step"}

    targets = [
        e for e in observation.get("enemies", [])
        if e.get("targetable", True) and not e.get("dead", False)
    ]
    if navigation_enabled:
        current_map = str(navigation.get("current_map", ""))
        target_map = str(navigation.get("target_map", ""))
        target_kind = str(navigation.get("target_kind", ""))
        boss_objective = navigation.get("has_target", False) and target_map == current_map and target_kind == "boss"
        local_targets = []
        for enemy in targets:
            distance = math.hypot(float(enemy["x"]) - px, float(enemy["y"]) - py)
            if enemy.get("boss", False):
                if boss_objective or distance <= 150.0:
                    local_targets.append(enemy)
            elif distance <= 185.0:
                local_targets.append(enemy)
        targets = local_targets
    if targets:
        hero_class = observation.get("class")
        target = min(targets, key=lambda e: math.hypot(float(e["x"]) - px, float(e["y"]) - py))
        if hero_class == "rogue":
            # Keep the boss as movement objective, but attack an add that reaches melee range.
            boss_target = next((enemy for enemy in targets if enemy.get("boss", False)), None)
            close_adds = [
                enemy for enemy in targets
                if not enemy.get("boss", False)
                and math.hypot(float(enemy["x"]) - px, float(enemy["y"]) - py) <= ATTACK_RANGE
            ]
            if close_adds:
                target = min(close_adds, key=lambda e: math.hypot(float(e["x"]) - px, float(e["y"]) - py))
            elif boss_target is not None:
                target = boss_target
        dx, dy = float(target["x"]) - px, float(target["y"]) - py
        distance = math.hypot(dx, dy)
        if player.get("ult_ready", False):
            return {"type": "ultimate", "reason": "class_ultimate_ready"}
        if hero_class == "rogue" and player.get("signature_ready", False):
            if not player.get("sneaking", False):
                return {"type": "sneak", "reason": "prepare_rogue_hidden_arrow"}
            return {"type": "signature", "reason": "rogue_hidden_khadang_arrow"}
        if hero_class == "rogue" and target.get("boss", False):
            slots = player.get("spell_slots", [])
            if len(slots) > 1 and slots[1]["ready"] and distance <= 84.0:
                return {"type": "cast", "slot": 1, "reason": "rogue_nova_on_close_boss"}
            if slots and slots[0]["id"] == "bolt" and slots[0]["ready"] and distance <= 330.0:
                return {"type": "cast", "slot": 0, "reason": "rogue_bolt_ranged"}
            # Khadang Arrow reaches 460 px; nearby adds are still attacked in melee.
            if distance < 205.0:
                vx, vy = _unit_vector(-dx, -dy)
                return {"type": "move", "x": vx, "y": vy, "reason": "rogue_keep_boss_at_range"}
            if distance > 265.0:
                vx, vy = _unit_vector(dx, dy)
                return {"type": "move", "x": vx, "y": vy, "reason": "rogue_approach_arrow_range"}
            return {"type": "none", "reason": "rogue_hold_arrow_range"}
        if hero_class == "paladin" and player.get("signature_ready", False) and distance <= 92.0:
            return {"type": "signature", "reason": "paladin_fire_walk_in_range"}
        if hero_class == "warrior" and player.get("signature_ready", False) and distance <= 230.0:
            return {"type": "signature", "reason": "warrior_lasso_boss_stagger"}
        if hero_class == "mage":
            slots = player.get("spell_slots", [])
            if len(slots) > 1 and slots[1]["ready"] and distance <= 76.0:
                return {"type": "cast", "slot": 1, "reason": "mage_nova_in_range"}
            if slots and slots[0]["ready"] and distance <= 330.0:
                return {"type": "cast", "slot": 0, "reason": "mage_bolt_ranged"}
        if distance <= ATTACK_RANGE:
            if player["attack_ready"]:
                return {"type": "attack", "target_id": target["id"], "reason": "nearest_target_in_range"}
            return {"type": "none", "reason": "hold_attack_range_during_cooldown"}
        vx, vy = _unit_vector(dx, dy)
        return {"type": "move", "x": vx, "y": vy, "reason": "approach_nearest_target"}

    if navigation_enabled:
        current_map = str(navigation.get("current_map", ""))
        target_map = str(navigation.get("target_map", ""))
        target_kind = str(navigation.get("target_kind", ""))
        destination = None
        destination_reason = ""
        if navigation.get("has_target", False) and target_map == current_map:
            destination = (float(navigation["target_x"]), float(navigation["target_y"]))
            destination_reason = "navigate_to_objective"
        elif navigation.get("has_waypoint", False):
            destination = (float(navigation["waypoint_x"]), float(navigation["waypoint_y"]))
            destination_reason = "navigate_to_map_exit"

        if destination is not None:
            dx = destination[0] - px
            dy = destination[1] - py
            distance = math.hypot(dx, dy)
            if target_map == current_map and target_kind in ("npc", "quest_point") and distance <= INTERACT_RANGE:
                candidates = [
                    item for item in observation.get("interactables", [])
                    if math.hypot(float(item["x"]) - destination[0], float(item["y"]) - destination[1]) <= 96.0
                ]
                if candidates:
                    target = min(candidates, key=lambda item: math.hypot(float(item["x"]) - destination[0], float(item["y"]) - destination[1]))
                    return {"type": "interact", "target_id": target["id"], "reason": "interact_with_quest_objective"}
            if distance > 18.0:
                vx, vy = _unit_vector(dx, dy)
                return {"type": "move", "x": vx, "y": vy, "reason": destination_reason}
        return {"type": "none", "reason": "navigation_target_unavailable"}

    nearby = [
        item for item in observation.get("interactables", [])
        if math.hypot(float(item["x"]) - px, float(item["y"]) - py) <= INTERACT_RANGE
    ]
    if nearby:
        item = min(nearby, key=lambda obj: math.hypot(float(obj["x"]) - px, float(obj["y"]) - py))
        return {"type": "interact", "target_id": item["id"], "reason": "nearest_interactable"}

    return {"type": "none", "reason": "no_current_objective"}
