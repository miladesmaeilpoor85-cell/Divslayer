"""Require campaign continuity, not identical JSON layout across versions."""
import json
from pathlib import Path
import sys


def progress(payload):
    state = payload["state"]
    return (
        payload["cls"], payload["hp"], payload["mp"], state["map"], state["x"],
        state["y"], state["gold"], state["level"], state["q1"],
        state["quest_progress"]["q1"]["step"], state["quest_progress"]["q1"]["collections"],
    )


if __name__ == "__main__":
    mode = "--forest" if "--forest" in sys.argv else ""
    paths = [p for p in sys.argv[1:] if p != mode]
    before, after = (progress(json.loads(Path(p).read_text())) for p in paths)
    if before[0] != "rogue" or before[3] != "village" or before[8:10] != ("active", "forest_clues"):
        raise SystemExit("Incorrect old checkpoint identity")
    if mode:
        if after[3] != "forest" or after[0] != before[0] or after[6:11] != before[6:11]:
            raise SystemExit("Touch did not reach the authored forest gate with the continued quest intact")
        print("DIVSLAYER_UPGRADE_AUTHORED_FOREST_GATE_REACHED")
        raise SystemExit(0)
    if before != after:
        raise SystemExit("Continued campaign fields changed")
    print("DIVSLAYER_UPGRADE_CAMPAIGN_FIELDS_MATCH")
