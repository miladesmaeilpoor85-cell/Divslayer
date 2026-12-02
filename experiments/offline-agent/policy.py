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
PARRY_WINDOW = 0.20
DODGE_COMMIT_WINDOW = 0.28
ESCAPE_LOOKAHEAD = 96.0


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
    bounds = obs.get("bounds")
    if bounds is not None:
        if not isinstance(bounds, dict) or not all(_number(bounds.get(key)) for key in ("min_x", "min_y", "max_x", "max_y")):
            return False
        if float(bounds["max_x"]) <= float(bounds["min_x"]) or float(bounds["max_y"]) <= float(bounds["min_y"]):
            return False
    return True


def _unit_vector(dx: float, dy: float) -> tuple[float, float]:
    length = math.hypot(dx, dy)
    if length < 1e-9:
        return (0.0, -1.0)
    return (max(-1.0, min(1.0, dx / length)), max(-1.0, min(1.0, dy / length)))


def _safe_escape_vector(
    px: float, py: float, telegraph: dict[str, Any], player: dict[str, Any], bounds: Any
) -> tuple[float, float]:
    """Keep an escape/dodge direction inside map bounds when the direct path hits an edge."""
    raw_x, raw_y = _unit_vector(float(telegraph["escape_x"]), float(telegraph["escape_y"]))
    if not isinstance(bounds, dict):
        return raw_x, raw_y

    min_x, min_y = float(bounds["min_x"]), float(bounds["min_y"])
    max_x, max_y = float(bounds["max_x"]), float(bounds["max_y"])
    lookahead = 95.0 if player["dodge_ready"] else min(
        ESCAPE_LOOKAHEAD, max(24.0, float(telegraph["remaining"]) * 180.0)
    )
    intended_x, intended_y = px + raw_x * lookahead, py + raw_y * lookahead
    direct_x = max(min_x, min(max_x, intended_x))
    direct_y = max(min_y, min(max_y, intended_y))
    if math.hypot(direct_x - intended_x, direct_y - intended_y) <= 0.5:
        return raw_x, raw_y

    origin_x, origin_y = float(telegraph["x"]), float(telegraph["y"])
    current_distance = math.hypot(px - origin_x, py - origin_y)
    best = (raw_x, raw_y)
    best_score = -math.inf
    # Search the full circle: at a corner, a viable escape can require moving
    # partly sideways or inward rather than continuing into a blocked edge.
    for degrees in range(-180, 181, 15):
        angle = math.radians(degrees)
        vx = raw_x * math.cos(angle) - raw_y * math.sin(angle)
        vy = raw_x * math.sin(angle) + raw_y * math.cos(angle)
        end_x = max(min_x, min(max_x, px + vx * lookahead))
        end_y = max(min_y, min(max_y, py + vy * lookahead))
        move_x, move_y = end_x - px, end_y - py
        moved = math.hypot(move_x, move_y)
        if moved < 1.0:
            continue
        progress = move_x * raw_x + move_y * raw_y
        clearance = math.hypot(end_x - origin_x, end_y - origin_y) - current_distance
        alignment = vx * raw_x + vy * raw_y
        score = progress + moved * 0.35 + clearance * 0.10 + alignment * 0.01
        if score > best_score:
            best_score = score
            best = (vx, vy)
    return best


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
        if distance <= float(telegraph["radius"]) + DODGE_MARGIN:
            vx, vy = _safe_escape_vector(px, py, telegraph, player, observation.get("bounds"))
            remaining = max(0.0, float(telegraph["remaining"]))
            # Move out first and reserve dodge i-frames for the impact window.
            if remaining > DODGE_COMMIT_WINDOW:
                return {"type": "move", "x": vx, "y": vy, "reason": "evade_telegraph_early"}
            if player["dodge_ready"]:
                return {"type": "dodge", "x": vx, "y": vy, "reason": "leave_boss_telegraph"}
            if player["block_ready"] and remaining <= PARRY_WINDOW:
                return {"type": "block", "reason": "perfect_parry_window"}
            return {"type": "move", "x": vx, "y": vy, "reason": "escape_telegraph_without_dodge"}

    class_heal_threshold = 0.78 if observation.get("class") == "rogue" else float(heal_threshold)
    if hp_ratio <= class_heal_threshold and player["potions"] > 0:
        return {"type": "heal", "reason": "low_health"}

    targets = [
        e for e in observation.get("enemies", [])
        if e.get("targetable", True) and not e.get("dead", False)
    ]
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

    nearby = [
        item for item in observation.get("interactables", [])
        if math.hypot(float(item["x"]) - px, float(item["y"]) - py) <= INTERACT_RANGE
    ]
    if nearby:
        item = min(nearby, key=lambda obj: math.hypot(float(obj["x"]) - px, float(obj["y"]) - py))
        return {"type": "interact", "target_id": item["id"], "reason": "nearest_interactable"}

    return {"type": "none", "reason": "no_current_objective"}
