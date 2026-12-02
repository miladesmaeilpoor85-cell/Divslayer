#!/usr/bin/env python3
"""Normalize Divslayer QA outputs without overstating what a run proves."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
from typing import Any

SCHEMA_ID = "divslayer.qa-run"
SCHEMA_VERSION = 1
STATUSES = {"passed", "failed", "incomplete", "not_run"}
CAMPAIGN_STATES = {"confirmed", "not_confirmed", "not_tested"}
TRUE_ENDING_MARKER = "PLAYER_AGENT_TRUE_ENDING_CONFIRMED"


def _strings(value: Any) -> list[str]:
    if not isinstance(value, list):
        return []
    return [str(item) for item in value if isinstance(item, (str, int, float)) and str(item)]


def _base(kind: str, source_path: Path, run_id: str | None,
          commit_sha: str | None, workflow_url: str | None) -> dict[str, Any]:
    return {
        "schema_id": SCHEMA_ID, "schema_version": SCHEMA_VERSION,
        "run": {"run_id": run_id or "", "commit_sha": commit_sha or "",
                "workflow_url": workflow_url or "", "test_kind": kind,
                "source_file": source_path.name},
        "scope": {"hero_class": None, "maps": [], "bosses": [], "chapter": None},
        "outcome": {"status": "not_run", "player_dead": None, "boss_defeated": None,
                    "campaign_completion": "not_tested", "campaign_completion_evidence": None},
        "coverage": {"maps_observed": [], "bosses_attempted": [], "bosses_defeated": [],
                     "checkpoints_passed": [], "screenshot_count": 0},
        "metrics": {},
        "evidence": {"native_report": source_path.name, "screenshots": [], "action_events": []},
        "limitations": [],
    }


def _offline_session(source: dict[str, Any], out: dict[str, Any]) -> None:
    reason = str(source.get("finish_reason", ""))
    boss = str(source.get("boss_type", ""))
    map_name = str(source.get("map", ""))
    hero = str(source.get("class", ""))
    player_dead = source.get("player_dead")
    defeated = reason == "boss_defeated"
    if defeated:
        status = "passed"
    elif reason in {"player_dead", "boss_not_found"} or player_dead is True:
        status = "failed"
    elif reason in {"", "not_started"}:
        status = "not_run"
    else:
        status = "incomplete"
    out["run"]["test_kind"] = "offline_boss_combat"
    out["scope"].update({"hero_class": hero or None, "maps": [map_name] if map_name else [],
                         "bosses": [boss] if boss else []})
    out["outcome"].update({"status": status,
        "player_dead": player_dead if isinstance(player_dead, bool) else None,
        "boss_defeated": defeated, "campaign_completion": "not_tested",
        "campaign_completion_evidence": None})
    out["coverage"].update({"maps_observed": [map_name] if map_name else [],
        "bosses_attempted": [boss] if boss else [],
        "bosses_defeated": [boss] if boss and defeated else []})
    for key in ("elapsed_seconds", "player_hp", "player_max_hp", "damage_taken",
                "swings", "hits_landed", "dodges", "blocks", "parries", "boss_hp", "boss_max_hp"):
        if key in source:
            out["metrics"][key] = source[key]
    out["limitations"] = [
        "A single boss-combat result is not a campaign-completion result.",
        "A passed combat run proves only the named boss encounter and class/map recorded here."]


def _offline_scout(source: dict[str, Any], out: dict[str, Any]) -> None:
    results = source.get("results", [])
    if not isinstance(results, list):
        raise ValueError("offline story-boss scout results must be an array")
    rows = [row for row in results if isinstance(row, dict)]
    attempted = [str(row["boss"]) for row in rows if row.get("boss")]
    defeated = [str(row["boss"]) for row in rows
                if row.get("boss") and row.get("boss_defeated") is True]
    maps = list(dict.fromkeys(str(row["map"]) for row in rows if row.get("map")))
    deaths = any(row.get("player_dead") is True for row in rows)
    missing_boss = any(row.get("finish_reason") == "boss_not_found" for row in rows)
    expected = source.get("bosses_tested")
    all_defeated = (source.get("all_defeated") is True and isinstance(expected, int)
                    and expected == len(rows) and len(defeated) == len(rows) and bool(rows))
    if all_defeated:
        status = "passed"
    elif not rows:
        status = "not_run"
    elif deaths or missing_boss:
        status = "failed"
    else:
        status = "incomplete"
    out["run"]["test_kind"] = "offline_story_boss_scout"
    out["scope"].update({"hero_class": str(source.get("class", "")) or None,
                         "maps": maps, "bosses": attempted})
    out["outcome"].update({"status": status, "player_dead": deaths,
        "boss_defeated": all_defeated if rows else None,
        "campaign_completion": "not_tested", "campaign_completion_evidence": None})
    out["coverage"].update({"maps_observed": maps, "bosses_attempted": attempted,
                            "bosses_defeated": defeated})
    out["metrics"].update({"bosses_tested": len(rows),
        "bosses_expected": expected if isinstance(expected, int) else None,
        "bosses_defeated": len(defeated), "all_bosses_defeated": all_defeated})
    out["limitations"] = _strings(source.get("limitations")) + [
        "The scout's boss matrix is not a natural campaign playthrough.",
        "This scout covers only its declared hero class; it does not prove all-class boss coverage.",
        "Defeating every boss in this scout does not prove all quests, optional content, maps or endings were completed."]


def _journey_report(source: dict[str, Any], out: dict[str, Any]) -> None:
    status = source.get("journey_status")
    if status not in STATUSES:
        raise ValueError(f"unsupported journey_status: {status!r}")
    completion = source.get("full_game_completion", {})
    if not isinstance(completion, dict):
        raise ValueError("full_game_completion must be an object")
    marker = completion.get("evidence_marker")
    confirmed = completion.get("confirmed") is True
    if confirmed and marker != TRUE_ENDING_MARKER:
        raise ValueError("full-game completion requires the explicit true-ending evidence marker")
    boss_rows = source.get("boss_encounters", [])
    if not isinstance(boss_rows, list):
        boss_rows = []
    attempted = [str(row["type"]) for row in boss_rows
                 if isinstance(row, dict) and row.get("type")]
    defeated = [str(row["type"]) for row in boss_rows
                if isinstance(row, dict) and row.get("type") and row.get("defeated") is True]
    screens = source.get("screenshots", [])
    if not isinstance(screens, list):
        screens = []
    present = [str(row["file"]) for row in screens
               if isinstance(row, dict) and row.get("file_present") is True and row.get("file")]
    actions = _strings(source.get("player_action_evidence"))
    maps = _strings(source.get("map_visits_observed"))
    assertions = source.get("assertions", {})
    checkpoints = _strings(assertions.get("passed", [])) if isinstance(assertions, dict) else []
    final_state = source.get("final_observed_state", {})
    player_dead = final_state.get("dead") if isinstance(final_state, dict) and isinstance(final_state.get("dead"), bool) else None
    issues = source.get("qa_issues", [])
    out["run"]["test_kind"] = "natural_player_journey"
    out["scope"].update({"hero_class": str(source.get("hero_class", "")) or None,
                         "maps": maps, "bosses": attempted})
    out["outcome"].update({"status": status, "player_dead": player_dead, "boss_defeated": None,
        "campaign_completion": "confirmed" if confirmed else "not_confirmed",
        "campaign_completion_evidence": marker if confirmed else None})
    out["coverage"].update({"maps_observed": maps, "bosses_attempted": attempted,
        "bosses_defeated": defeated, "checkpoints_passed": checkpoints,
        "screenshot_count": len(present)})
    out["metrics"].update({
        "wall_seconds": source.get("wall_seconds"),
        "steps_completed": source.get("steps_completed"),
        "combat_samples": source.get("combat_samples"),
        "qa_issue_count": len(issues) if isinstance(issues, list) else None,
        "engine_errors": sum(1 for issue in issues if isinstance(issue, dict)
                             and issue.get("source") == "Godot engine") if isinstance(issues, list) else None})
    out["evidence"]["screenshots"] = present
    out["evidence"]["action_events"] = actions
    out["limitations"] = _strings(source.get("review_limits"))
    if not confirmed:
        out["limitations"].append("This report does not contain explicit true-ending evidence; full-game completion is not confirmed.")


def normalize_report(kind: str, source: dict[str, Any], source_path: Path,
                     run_id: str | None = None, commit_sha: str | None = None,
                     workflow_url: str | None = None) -> dict[str, Any]:
    if not isinstance(source, dict):
        raise ValueError("source report must be a JSON object")
    out = _base(kind, source_path, run_id, commit_sha, workflow_url)
    if kind == "offline_session":
        _offline_session(source, out)
    elif kind == "offline_story_scout":
        _offline_scout(source, out)
    elif kind == "journey_report":
        _journey_report(source, out)
    else:
        raise ValueError(f"unsupported source kind: {kind}")
    validate_manifest(out)
    return out


def validate_manifest(manifest: dict[str, Any]) -> None:
    if manifest.get("schema_id") != SCHEMA_ID or manifest.get("schema_version") != SCHEMA_VERSION:
        raise ValueError("unrecognized QA manifest schema")
    for section in ("run", "scope", "outcome", "coverage", "metrics", "evidence", "limitations"):
        if not isinstance(manifest.get(section), (dict, list)):
            raise ValueError(f"manifest section {section!r} is missing or invalid")
    outcome = manifest["outcome"]
    if outcome.get("status") not in STATUSES:
        raise ValueError("invalid outcome.status")
    completion = outcome.get("campaign_completion")
    if completion not in CAMPAIGN_STATES:
        raise ValueError("invalid outcome.campaign_completion")
    if completion == "confirmed" and outcome.get("campaign_completion_evidence") != TRUE_ENDING_MARKER:
        raise ValueError("campaign completion cannot be confirmed without the true-ending marker")
    if completion != "confirmed" and outcome.get("campaign_completion_evidence") is not None:
        raise ValueError("unconfirmed campaign completion must not carry a confirmation marker")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kind", required=True,
                        choices=("offline_session", "offline_story_scout", "journey_report"))
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--run-id", default=None)
    parser.add_argument("--commit-sha", default=None)
    parser.add_argument("--workflow-url", default=None)
    args = parser.parse_args()
    source = json.loads(args.input.read_text(encoding="utf-8"))
    manifest = normalize_report(args.kind, source, args.input, args.run_id, args.commit_sha, args.workflow_url)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"QA_EVIDENCE_NORMALIZED kind={manifest['run']['test_kind']} status={manifest['outcome']['status']} campaign={manifest['outcome']['campaign_completion']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
