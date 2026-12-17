#!/usr/bin/env python3
"""Restore a missing vetted addon from the reviewed distribution, not upstream."""

from __future__ import annotations

import argparse
import csv
import io
import re
import subprocess
import tomllib
from pathlib import Path

BASELINE = "d02ace15c69cd25636bea54f250aac643565c258"
REGISTRY = Path("docs/ASSET_RIGHTS_REGISTER.csv")
AUTOLOADS = {
    "beehave": (
        ("BeehaveGlobalMetrics", "metrics/beehave_global_metrics.gd"),
        ("BeehaveGlobalDebugger", "debug/global_debugger.gd"),
    ),
    "dialogue_manager": (("DialogueManager", "dialogue_manager.gd"),),
    "quest_system": (("QuestSystem", "quest_manager.gd"),),
    # State Charts is currently consumed as a library, not enabled in the editor.
    "godot_state_charts": (),
}


def section_update(content: str, section: str, update) -> str:
    match = re.search(rf"(?m)^\[{re.escape(section)}\][ \t]*\n", content)
    if not match:
        return content.rstrip("\n") + f"\n\n[{section}]\n\n" + update("") + "\n"
    start = match.end()
    following = re.search(r"(?m)^\[[^\]\n]+\][ \t]*$", content[start:])
    end = start + following.start() if following else len(content)
    return content[:start] + update(content[start:end]) + content[end:]


def configure_project(content: str, addon: str) -> str:
    if addon == "godot_state_charts":
        return content
    prefix = f"res://addons/{addon}/"

    def autoload(body: str) -> str:
        add = []
        for name, script in AUTOLOADS[addon]:
            line = f'{name}="*{prefix}{script}"'
            existing = re.findall(rf"(?m)^[ \t]*{name}[ \t]*=[^\n]*", body)
            if not existing:
                add.append(line)
            elif existing != [line]:
                raise ValueError(f"Conflicting autoload {name}; resolve manually")
        return body if not add else body.rstrip("\n") + "\n" + "\n".join(add) + "\n\n"

    def editor_plugin(body: str) -> str:
        cfg = f'"{prefix}plugin.cfg"'
        match = re.search(r"(?m)^enabled[ \t]*=[ \t]*PackedStringArray\(([^\n()]*)\)[ \t]*$", body)
        if not match:
            if re.search(r"(?m)^enabled[ \t]*=", body):
                raise ValueError("Unrecognized editor_plugins.enabled value; resolve manually")
            return body.rstrip("\n") + f"\n\nenabled=PackedStringArray({cfg})\n\n"
        values = match[1]
        if values.strip() and not re.fullmatch(r'\s*"[^"\n]+"\s*(,\s*"[^"\n]+"\s*)*', values):
            raise ValueError("Unrecognized editor plugin list; resolve manually")
        if cfg in re.findall(r'"[^"\n]+"', values):
            return body
        amended = ", ".join(part for part in (values.strip(), cfg) if part)
        return body[:match.start(1)] + amended + body[match.end(1):]

    return section_update(section_update(content, "autoload", autoload), "editor_plugins", editor_plugin)


def additions_for(current: str, reviewed: str, addon: str) -> str:
    dst = csv.DictReader(io.StringIO(current.removeprefix("\ufeff"), newline=""))
    src = csv.DictReader(io.StringIO(reviewed.removeprefix("\ufeff"), newline=""))
    if src.fieldnames != dst.fieldnames or not src.fieldnames or "asset_path" not in src.fieldnames:
        raise ValueError("Rights register schema changed; reconcile manually")
    seen = {row["asset_path"] for row in dst}
    prefix = f"addons/{addon}/"
    out = io.StringIO(newline="")
    writer = csv.DictWriter(out, fieldnames=src.fieldnames, quoting=csv.QUOTE_ALL, lineterminator="\n")
    for row in src:
        path = row["asset_path"]
        if path.startswith(prefix) and path not in seen:
            if not Path(path).is_file():
                raise ValueError(f"Reviewed asset is missing after restore: {path}")
            writer.writerow(row)
            seen.add(path)
    return out.getvalue()


def restore(addon: str) -> bool:
    prefix = Path("addons") / addon
    if prefix.is_symlink() or prefix.parent.is_symlink():
        raise ValueError("Symlinked addon directory; investigate manually")
    if prefix.exists():
        if not prefix.is_dir() or not (prefix / "plugin.cfg").is_file():
            raise ValueError(f"Partial {prefix} installation; repair manually instead of overwriting")
        print(f"Skipped {prefix}; existing vendor files and local patches are untouched.")
        return False

    settings = Path("project.godot")
    old_settings = settings.read_text(encoding="utf-8")
    new_settings = configure_project(old_settings, addon)
    # All four vetted addons must remain covered by their existing MIT annotation.
    annotations = tomllib.loads(Path("REUSE.toml").read_text(encoding="utf-8")).get("annotations", [])
    if not any(
        entry.get("SPDX-License-Identifier") == "MIT"
        and f"addons/{addon}/**" in (
            entry["path"] if isinstance(entry.get("path"), list) else [entry.get("path")]
        )
        for entry in annotations
    ):
        raise ValueError(f"Missing explicit MIT annotation for {prefix}; reconcile manually")
    reviewed = subprocess.check_output(
        ["git", "show", f"{BASELINE}:{REGISTRY.as_posix()}"], text=True, encoding="utf-8"
    )
    subprocess.run(["git", "restore", f"--source={BASELINE}", "--worktree", "--", str(prefix)], check=True)
    license_path = prefix / "LICENSE"
    if not (prefix / "plugin.cfg").is_file() or not license_path.is_file():
        raise ValueError(f"Missing reviewed plugin.cfg or MIT notice in {prefix}")
    original = REGISTRY.read_bytes()
    append = additions_for(original.decode("utf-8"), reviewed, addon)
    if append:
        with REGISTRY.open("ab") as register:
            if original and not original.endswith(b"\n"):
                register.write(b"\n")
            register.write(append.encode("utf-8"))
    if new_settings != old_settings:
        settings.write_text(new_settings, encoding="utf-8")
    print(f"Restored {prefix} from reviewed baseline {BASELINE}.")
    return True


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addon", choices=AUTOLOADS)
    args = parser.parse_args()
    restore(args.addon)


if __name__ == "__main__":
    main()
