"""Audit documented asset rights without mistaking owner attestation for legal clearance.

This checks the completeness of records and separately reports independently
verified rights versus rights declared by the project owner. An owner declaration
is useful provenance, but it does not independently verify the provider terms.
"""
from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path
from typing import Any

OWNER_CONFIRMED = "OWNER_CONFIRMED_FULL_RIGHTS"
INDEPENDENTLY_VERIFIED = "VERIFIED"
ACCEPTED_RECORD_STATUSES = {OWNER_CONFIRMED, INDEPENDENTLY_VERIFIED}


def _status_counts(items: list[dict[str, str]]) -> tuple[int, int, int]:
    independently_verified = sum(
        item["status"] == INDEPENDENTLY_VERIFIED for item in items
    )
    owner_confirmed = sum(item["status"] == OWNER_CONFIRMED for item in items)
    unverified = sum(
        item["status"] not in ACCEPTED_RECORD_STATUSES for item in items
    )
    return independently_verified, owner_confirmed, unverified


def _record_blocker(kind: str, asset: str, reason: str) -> dict[str, str]:
    return {"kind": kind, "asset": asset, "reason": reason}


def audit_release_evidence(root: Path) -> dict[str, Any]:
    root = root.resolve()
    register_path = root / "docs" / "ASSET_RIGHTS_REGISTER.csv"
    credits_path = root / "data" / "audio_credits.json"
    errors: list[str] = []
    blockers: list[dict[str, str]] = []
    artwork: list[dict[str, str]] = []
    music: list[dict[str, str]] = []

    if not register_path.is_file():
        errors.append("Missing docs/ASSET_RIGHTS_REGISTER.csv")
    else:
        try:
            with register_path.open("r", encoding="utf-8-sig", newline="") as stream:
                reader = csv.DictReader(stream)
                required = {
                    "asset_path",
                    "commercial_use_status",
                    "proof_reference_private_location",
                }
                if not required.issubset(set(reader.fieldnames or [])):
                    errors.append("Artwork rights register is missing required evidence columns")
                else:
                    seen: set[str] = set()
                    for line, row in enumerate(reader, start=2):
                        path = (row.get("asset_path") or "").strip()
                        status = (row.get("commercial_use_status") or "").strip().upper()
                        proof = (row.get("proof_reference_private_location") or "").strip()
                        if not path:
                            errors.append(f"Artwork register line {line} has no asset_path")
                            continue
                        if path in seen:
                            errors.append(f"Duplicate artwork rights record: {path}")
                        seen.add(path)
                        artwork.append({"asset": path, "status": status, "proof": proof})
                        if status not in ACCEPTED_RECORD_STATUSES or not proof:
                            blockers.append(
                                _record_blocker(
                                    "artwork",
                                    path,
                                    "record needs a recognized status and an evidence reference",
                                )
                            )
                        elif status == OWNER_CONFIRMED:
                            blockers.append(
                                _record_blocker(
                                    "artwork",
                                    path,
                                    "owner declaration is recorded; independently review the applicable source/provider terms before commercial release",
                                )
                            )
                    if not artwork:
                        errors.append("Artwork rights register contains no asset records")
        except (OSError, csv.Error, UnicodeError) as exc:
            errors.append(f"Could not read artwork register: {exc}")

    if not credits_path.is_file():
        errors.append("Missing data/audio_credits.json")
    else:
        try:
            credits = json.loads(credits_path.read_text(encoding="utf-8"))
            if not isinstance(credits.get("music"), list):
                errors.append("data/audio_credits.json music must be an array")
            else:
                for index, track in enumerate(credits["music"]):
                    if not isinstance(track, dict):
                        errors.append(f"Music credit {index} is not an object")
                        continue
                    title = str(track.get("title", f"music[{index}]"))
                    status = str(track.get("commercial_use_status", "UNVERIFIED")).strip().upper()
                    proof = str(track.get("proof_reference_private_location", "")).strip()
                    music.append({"asset": title, "status": status, "proof": proof})
                    if status not in ACCEPTED_RECORD_STATUSES or not proof:
                        blockers.append(
                            _record_blocker(
                                "music",
                                title,
                                "record needs a recognized status and an evidence reference",
                            )
                        )
                    elif status == OWNER_CONFIRMED:
                        blockers.append(
                            _record_blocker(
                                "music",
                                title,
                                "owner declaration is recorded; independently review the exact generation route, account plan, download channel and provider terms before commercial release",
                            )
                        )
                if not music:
                    errors.append("data/audio_credits.json contains no music records")
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"Could not read audio credits: {exc}")

    art_verified, art_owner_confirmed, art_unverified = _status_counts(artwork)
    music_verified, music_owner_confirmed, music_unverified = _status_counts(music)
    art_record_blockers = sum(
        item["kind"] == "artwork"
        and "recognized status" in item["reason"]
        for item in blockers
    )
    music_record_blockers = sum(
        item["kind"] == "music"
        and "recognized status" in item["reason"]
        for item in blockers
    )
    art_independent_review_blockers = sum(
        item["kind"] == "artwork"
        and "independently review" in item["reason"]
        for item in blockers
    )
    music_independent_review_blockers = sum(
        item["kind"] == "music"
        and "independently review" in item["reason"]
        for item in blockers
    )
    records_complete = not errors and not art_record_blockers and not music_record_blockers
    release_ready = records_complete and not blockers and all(
        item["status"] == INDEPENDENTLY_VERIFIED for item in artwork + music
    )

    return {
        "records_complete": records_complete,
        "release_ready": release_ready,
        "artwork_records": len(artwork),
        "artwork_independently_verified_records": art_verified,
        "artwork_owner_confirmed_records": art_owner_confirmed,
        "artwork_unverified_records": art_unverified,
        "artwork_record_blockers": art_record_blockers,
        "artwork_independent_review_blockers": art_independent_review_blockers,
        "music_records": len(music),
        "music_independently_verified_records": music_verified,
        "music_owner_confirmed_records": music_owner_confirmed,
        "music_unverified_records": music_unverified,
        "music_record_blockers": music_record_blockers,
        "music_independent_review_blockers": music_independent_review_blockers,
        "errors": errors,
        "blockers": blockers,
        "note": (
            "Owner confirmation is a recorded rights-holder declaration, not "
            "independent verification of provider terms or a legal opinion. "
            "Commercial release remains blocked until applicable provider/source "
            "terms and supporting evidence are independently reviewed for every "
            "registered artwork and music asset."
        ),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--json", action="store_true", help="print a machine-readable report")
    parser.add_argument("--report", type=Path, default=None, help="optional JSON report path")
    args = parser.parse_args()
    report = audit_release_evidence(args.root)
    rendered = json.dumps(report, ensure_ascii=False, indent=2, sort_keys=True)
    if args.report is not None:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(rendered + "\n", encoding="utf-8")
    if args.json:
        print(rendered)
    else:
        print("Commercial rights register audit")
        print(
            f"Artwork records: {report['artwork_records']} "
            f"| owner-confirmed: {report['artwork_owner_confirmed_records']} "
            f"| independent: {report['artwork_independently_verified_records']} "
            f"| record blockers: {report['artwork_record_blockers']} "
            f"| independent review blockers: {report['artwork_independent_review_blockers']}"
        )
        print(
            f"Music records: {report['music_records']} "
            f"| owner-confirmed: {report['music_owner_confirmed_records']} "
            f"| independent: {report['music_independently_verified_records']} "
            f"| record blockers: {report['music_record_blockers']} "
            f"| independent review blockers: {report['music_independent_review_blockers']}"
        )
        for error in report["errors"]:
            print("ERROR: " + error)
        if report["release_ready"]:
            print("RELEASE_EVIDENCE_INDEPENDENTLY_VERIFIED")
        elif report["records_complete"]:
            print("RECORDS_COMPLETE_BUT_INDEPENDENT_REVIEW_REQUIRED")
        else:
            print("RELEASE_EVIDENCE_RECORDS_INCOMPLETE")
    return 1 if report["errors"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
