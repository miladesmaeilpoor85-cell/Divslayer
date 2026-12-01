#!/usr/bin/env python3
"""Compare matched baseline and LimboAI runs of the real Divslayer skeleton."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path


def load_result(path: Path, expected_mode: str) -> dict:
    text = path.read_text(encoding="utf-8", errors="replace")
    matches = re.findall(r"LIMBOAI_ENEMY_TRIAL_RESULT=(\{[^\n]+\})", text)
    if not matches:
        raise SystemExit(f"No LIMBOAI_ENEMY_TRIAL_RESULT record in {path}")
    result = json.loads(matches[-1])
    marker = f"LIMBOAI_ENEMY_TRIAL_PASS mode={expected_mode}"
    if marker not in text:
        raise SystemExit(f"{path} did not emit {marker}")
    if result.get("mode") != expected_mode:
        raise SystemExit(f"Unexpected mode in {path}: {result.get('mode')}")
    if result.get("map") != "dungeon" or result.get("enemy") != "skeleton":
        raise SystemExit(f"Trial did not exercise the expected real enemy: {result}")
    if not result.get("enemy_alive") or not result.get("player_alive"):
        raise SystemExit(f"An actor died during the short movement trial: {result}")
    if float(result.get("distance_closed", 0.0)) < 8.0:
        raise SystemExit(f"Enemy did not move toward the player: {result}")
    return result


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("usage: verify_divslayer_enemy_trial.py BASELINE_LOG LIMBOAI_LOG")

    baseline = load_result(Path(sys.argv[1]), "baseline")
    limbo = load_result(Path(sys.argv[2]), "limboai")
    if baseline.get("limboai_active") or int(baseline.get("behavior_tree_action_ticks", 0)) != 0:
        raise SystemExit(f"Baseline unexpectedly loaded LimboAI: {baseline}")
    if not limbo.get("limboai_active") or not limbo.get("behavior_tree_child_present"):
        raise SystemExit(f"LimboAI did not control the real skeleton: {limbo}")
    if int(limbo.get("behavior_tree_action_ticks", 0)) < 3:
        raise SystemExit(f"LimboAI behavior tree did not tick enough times: {limbo}")

    initial_delta = abs(
        float(baseline["initial_distance"]) - float(limbo["initial_distance"])
    )
    movement_delta = abs(
        float(baseline["distance_closed"]) - float(limbo["distance_closed"])
    )
    if initial_delta > 3.0:
        raise SystemExit(f"Baseline and LimboAI did not start from the same geometry: {initial_delta}")
    if movement_delta > 25.0:
        raise SystemExit(
            "Movement diverged too far for this bounded parity pilot: "
            f"baseline={baseline['distance_closed']} LimboAI={limbo['distance_closed']}"
        )

    summary = {
        "result": "PASS",
        "map": "dungeon",
        "enemy": "skeleton",
        "baseline_distance_closed": baseline["distance_closed"],
        "limboai_distance_closed": limbo["distance_closed"],
        "movement_delta_pixels": movement_delta,
        "limboai_tree_ticks": limbo["behavior_tree_action_ticks"],
        "interpretation": (
            "The same ordinary enemy moved toward the player in both builds; "
            "the LimboAI tree was active and its movement remained within the "
            "bounded parity tolerance. This is a focused integration smoke test, "
            "not a full combat-quality or boss-AI certification."
        ),
    }
    print("LIMBOAI_REAL_ENEMY_COMPARE=" + json.dumps(summary, sort_keys=True))
    print("LIMBOAI_REAL_ENEMY_COMPARE_PASS")


if __name__ == "__main__":
    main()
