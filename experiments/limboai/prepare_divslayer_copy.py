#!/usr/bin/env python3
"""Prepare a disposable full Divslayer copy for a matched enemy-AI trial."""

from __future__ import annotations

import argparse
import re
import shutil
from pathlib import Path


VARIABLE_ANCHOR = "var elite_attack_trap_next := true"

INJECTED_VARIABLES = """
# Disposable LimboAI trial state. This patch is applied only to a CI copy.
var _limboai_trial_active := false
var _limboai_trial_velocity := Vector2.ZERO
var _limboai_trial_bt_player: Node = null
var _limboai_trial_tick_count := 0
var limboai_trial_chasing := false
var limboai_trial_flanking := false
var limboai_trial_distance := 0.0
"""

SETUP_ANCHOR = "\t_health_bar()\n\t_after_setup()\n"

SNAPSHOT_ANCHOR = (
    "\t\tvar chasing: bool = rally or heard_call or "
    "(calm <= 0.0 and d < (chase_r if alert else see))\n"
)

CHASE_BLOCK_OLD = """\t\telif chasing and d > 4.0:
\t\t\tvar toward_hero: Vector2 = to / d
\t\t\tif squad_pressure_t > 0.0 and d > 58.0 and d < 205.0:
\t\t\t\t# During an ally's volley, close in on a diagonal rather than stacking
\t\t\t\t# directly behind the front line.
\t\t\t\tvar flank: Vector2 = toward_hero.orthogonal() * squad_side
\t\t\t\tv = (toward_hero * 0.9 + flank * 0.55).normalized() * spd * 1.12
\t\t\telse:
\t\t\t\tv = toward_hero * spd
"""

CHASE_BLOCK_NEW = """\t\telif chasing and d > 4.0:
\t\t\tif _limboai_trial_active:
\t\t\t\t# The BTPlayer selects chase/flank; all other movement remains native.
\t\t\t\tv = _limboai_trial_velocity
\t\t\telse:
\t\t\t\tvar toward_hero: Vector2 = to / d
\t\t\t\tif squad_pressure_t > 0.0 and d > 58.0 and d < 205.0:
\t\t\t\t\t# Baseline: close in on a diagonal during an ally's volley.
\t\t\t\t\tvar flank: Vector2 = toward_hero.orthogonal() * squad_side
\t\t\t\t\tv = (toward_hero * 0.9 + flank * 0.55).normalized() * spd * 1.12
\t\t\t\telse:
\t\t\t\t\tv = toward_hero * spd
"""

HELPERS = '''
## Install a behavior tree on exactly the authored first skeleton in the dungeon.
## The marker and native extension exist only in the LimboAI disposable copy.
func _limboai_trial_maybe_setup(area: String, feet: Vector2) -> void:
\tif type != "skeleton" or area != "dungeon":
\t\treturn
\tif feet.distance_to(Vector2(263.0, 386.0)) > 1.0:
\t\treturn
\tif not FileAccess.file_exists("res://addons/limboai/limboai.gdextension"):
\t\treturn

\tvar extension_path := "res://addons/limboai/limboai.gdextension"
\tvar extension_status: int = GDExtensionManager.load_extension(extension_path)
\tif extension_status not in [0, 2]:
\t\tpush_error("DIVSLAYER_LIMBOAI_EXTENSION_LOAD_FAILED status=" + str(extension_status))
\t\treturn
\tfor native_class in ["BehaviorTree", "BTPlayer", "BTCheckAgentProperty", "BTCallMethod", "BTRepeat", "BTSelector", "BTSequence"]:
\t\tif not ClassDB.class_exists(native_class):
\t\t\tpush_error("DIVSLAYER_LIMBOAI_CLASS_MISSING " + native_class)
\t\t\treturn

\tvar tree: Resource = ResourceLoader.load("res://ci/limboai_trial/divslayer_enemy_tree.tres")
\tif tree == null:
\t\tpush_error("DIVSLAYER_LIMBOAI_TREE_LOAD_FAILED")
\t\treturn
\tvar instance: Object = ClassDB.instantiate("BTPlayer")
\tif not (instance is Node):
\t\tpush_error("DIVSLAYER_LIMBOAI_BTPLAYER_CREATE_FAILED")
\t\treturn

\t_limboai_trial_bt_player = instance as Node
\t_limboai_trial_bt_player.name = "LimboAITrialBTPlayer"
\t_limboai_trial_bt_player.call("set_scene_root_hint", self)
\t_limboai_trial_bt_player.set("behavior_tree", tree)
\tadd_child(_limboai_trial_bt_player)
\t_limboai_trial_active = true
\tprint("DIVSLAYER_LIMBOAI_REAL_ENEMY_READY map=dungeon enemy=skeleton")

## BTCallMethod leaf: preserve the baseline's straight-chase speed and target offset.
func limboai_trial_apply_chase() -> void:
\t_limboai_trial_tick_count += 1
\tvar target: Node2D = get_tree().get_first_node_in_group("player") as Node2D
\tif not is_instance_valid(target) or bool(target.get("dead")):
\t\t_limboai_trial_velocity = Vector2.ZERO
\t\treturn
\tvar to: Vector2 = (target.global_position + Vector2(0, -17)) - (global_position + Vector2(0, -box.y * 0.5))
\tif to.length() <= 4.0:
\t\t_limboai_trial_velocity = Vector2.ZERO
\telse:
\t\t_limboai_trial_velocity = to.normalized() * spd

## BTCallMethod leaf: preserve the baseline squad-pressure flank vector.
func limboai_trial_apply_flank() -> void:
\t_limboai_trial_tick_count += 1
\tvar target: Node2D = get_tree().get_first_node_in_group("player") as Node2D
\tif not is_instance_valid(target) or bool(target.get("dead")):
\t\t_limboai_trial_velocity = Vector2.ZERO
\t\treturn
\tvar to: Vector2 = (target.global_position + Vector2(0, -17)) - (global_position + Vector2(0, -box.y * 0.5))
\tif to.length() <= 4.0:
\t\t_limboai_trial_velocity = Vector2.ZERO
\t\treturn
\tvar toward_hero: Vector2 = to.normalized()
\tvar flank: Vector2 = toward_hero.orthogonal() * squad_side
\t_limboai_trial_velocity = (toward_hero * 0.9 + flank * 0.55).normalized() * spd * 1.12

## BTCallMethod fallback leaf: no chase intent when the baseline eligibility flags are false.
func limboai_trial_apply_idle() -> void:
\t_limboai_trial_tick_count += 1
\t_limboai_trial_velocity = Vector2.ZERO
'''


def copy_project(source: Path, destination: Path) -> None:
    if destination.exists():
        shutil.rmtree(destination)
    ignored = shutil.ignore_patterns(
        ".git", ".godot", "upstream", "node_modules", "__pycache__",
        "artifacts", "world-coverage-artifacts", ".limboai-android-qa",
    )
    shutil.copytree(source, destination, ignore=ignored)


def exclude_stale_policy_test(project: Path) -> None:
    """Keep an obsolete test fixture with removed preloads out of this disposable runtime copy.

    The repository's main Godot CI owns the active test suite. This legacy test file
    is not part of the production scene graph and references four scripts that are
    no longer present. Removing only this fixture from the temporary integration
    copy prevents its unrelated parse errors from masking the LimboAI enemy trial.
    The tracked repository files are never modified.
    """
    test_file = project / "tests" / "playeragentpolicytest.gd"
    if not test_file.is_file():
        return
    content = test_file.read_text(encoding="utf-8")
    stale_preloads = (
        "res://tests/player_agent.gd",
        "res://tests/player_brain.gd",
        "res://tests/player_observation.gd",
        "res://tests/player_visual_perception.gd",
    )
    missing = [item for item in stale_preloads if item in content and not (project / item.removeprefix("res://")).is_file()]
    if missing:
        test_file.unlink()
        uid_file = test_file.with_suffix(test_file.suffix + ".uid")
        if uid_file.exists():
            uid_file.unlink()
        print(
            "DIVSLAYER_LIMBOAI_TRIAL_EXCLUDED_STALE_TEST "
            "file=tests/playeragentpolicytest.gd missing_preloads=" + ",".join(missing)
        )


def patch_enemy(project: Path) -> None:
    path = project / "scripts" / "enemy.gd"
    content = path.read_text(encoding="utf-8")
    if "_limboai_trial_maybe_setup" in content:
        raise SystemExit("enemy.gd is already patched; refusing a duplicate injection")

    if VARIABLE_ANCHOR not in content:
        raise SystemExit("Could not locate enemy.gd trial variable insertion anchor")
    content = content.replace(
        VARIABLE_ANCHOR, VARIABLE_ANCHOR + INJECTED_VARIABLES, 1
    )

    if SETUP_ANCHOR not in content:
        raise SystemExit("Could not locate enemy.gd setup insertion anchor")
    content = content.replace(
        SETUP_ANCHOR,
        SETUP_ANCHOR + "\t_limboai_trial_maybe_setup(area, feet)\n",
        1,
    )

    if SNAPSHOT_ANCHOR not in content:
        raise SystemExit("Could not locate enemy.gd chase snapshot anchor")
    snapshot = SNAPSHOT_ANCHOR + (
        "\t\tif _limboai_trial_active:\n"
        "\t\t\tlimboai_trial_chasing = chasing\n"
        "\t\t\tlimboai_trial_flanking = chasing and squad_pressure_t > 0.0 and d > 58.0 and d < 205.0\n"
        "\t\t\tlimboai_trial_distance = d\n"
    )
    content = content.replace(SNAPSHOT_ANCHOR, snapshot, 1)

    if content.count(CHASE_BLOCK_OLD) != 1:
        raise SystemExit("Expected exactly one baseline chase block in enemy.gd")
    content = content.replace(CHASE_BLOCK_OLD, CHASE_BLOCK_NEW, 1)

    targetable_anchor = "\nfunc targetable() -> bool:\n"
    if targetable_anchor not in content:
        raise SystemExit("Could not locate enemy.gd helper insertion anchor")
    content = content.replace(
        targetable_anchor,
        "\n" + HELPERS + targetable_anchor,
        1,
    )
    path.write_text(content, encoding="utf-8")


def configure_project(project: Path, mode: str, addon_source: Path | None) -> None:
    project_file = project / "project.godot"
    config = project_file.read_text(encoding="utf-8")

    # experiments/limboai is itself a nested Godot project. Godot deliberately
    # excludes nested projects from the parent project's resource scan/export.
    # Stage only the three CI trial resources under a root-level QA folder so
    # both the desktop runner and Android PCK package can load them.
    trial_source = project / "experiments" / "limboai"
    trial_target = project / "ci" / "limboai_trial"
    trial_target.mkdir(parents=True, exist_ok=True)
    for filename in (
        "divslayer_enemy_trial_main.gd",
        "divslayer_enemy_trial_main.tscn",
        "divslayer_enemy_tree.tres",
    ):
        source_file = trial_source / filename
        if not source_file.is_file():
            raise SystemExit(f"Required LimboAI trial resource is missing: {source_file}")
        shutil.copy2(source_file, trial_target / filename)

    scene_file = trial_target / "divslayer_enemy_trial_main.tscn"
    scene_text = scene_file.read_text(encoding="utf-8")
    scene_text = scene_text.replace(
        'res://experiments/limboai/divslayer_enemy_trial_main.gd',
        'res://ci/limboai_trial/divslayer_enemy_trial_main.gd',
    )
    scene_file.write_text(scene_text, encoding="utf-8")

    old_scene = 'run/main_scene="res://scenes/main.tscn"'
    new_scene = 'run/main_scene="res://ci/limboai_trial/divslayer_enemy_trial_main.tscn"'
    if old_scene not in config:
        raise SystemExit("Could not locate the normal Divslayer main scene setting")
    project_file.write_text(config.replace(old_scene, new_scene, 1), encoding="utf-8")

    addon_target = project / "addons" / "limboai"
    trial_tree = project / "ci" / "limboai_trial" / "divslayer_enemy_tree.tres"
    if addon_target.exists():
        shutil.rmtree(addon_target)
    if mode == "baseline" and trial_tree.exists():
        # Avoid parsing LimboAI-native resource types in the no-extension baseline.
        trial_tree.unlink()

    if mode == "limboai":
        if addon_source is None or not addon_source.is_dir():
            raise SystemExit("LimboAI add-on source directory is required for the LimboAI copy")
        addon_target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(addon_source, addon_target)
        descriptor_in_bin = addon_target / "bin" / "limboai.gdextension"
        if descriptor_in_bin.is_file():
            descriptor_root = addon_target / "limboai.gdextension"
            shutil.copy2(descriptor_in_bin, descriptor_root)
            descriptor_in_bin.unlink()
            uid_file = addon_target / "bin" / "limboai.gdextension.uid"
            if uid_file.exists():
                uid_file.unlink()
        descriptor = addon_target / "limboai.gdextension"
        if not descriptor.is_file():
            raise SystemExit("Pinned package did not provide addons/limboai/limboai.gdextension")
        text = descriptor.read_text(encoding="utf-8")
        for abi in ("arm64", "arm32", "x86_64", "x86_32"):
            release_key = f"android.release.{abi}"
            debug_key = f"android.debug.{abi}"
            match = re.search(rf"^{re.escape(release_key)}\s*=\s*(.+)$", text, re.MULTILINE)
            if match is None:
                continue
            text, count = re.subn(
                rf"^{re.escape(debug_key)}\s*=\s*.+$",
                f"{debug_key} = {match.group(1)}",
                text,
                count=1,
                flags=re.MULTILINE,
            )
            if count != 1:
                raise SystemExit(f"Could not map {debug_key} to its template_release library")
        descriptor.write_text(text, encoding="utf-8")

    preset_source = project / "ci" / "android-qa-export-presets.cfg"
    preset_target = project / "export_presets.cfg"
    if not preset_source.is_file():
        raise SystemExit("Android QA export preset source is missing")
    shutil.copy2(preset_source, preset_target)

    print(
        f"DIVSLAYER_LIMBOAI_COPY_READY mode={mode} path={project} "
        f"trial_scene=ci/limboai_trial/divslayer_enemy_trial_main.tscn"
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--mode", choices=("baseline", "limboai"), required=True)
    parser.add_argument("--addon-source", type=Path)
    args = parser.parse_args()
    source = args.source.resolve()
    destination = args.destination.resolve()
    copy_project(source, destination)
    exclude_stale_policy_test(destination)
    patch_enemy(destination)
    configure_project(destination, args.mode, args.addon_source)
    print("DIVSLAYER_LIMBOAI_COPY_PREPARE_PASS")


if __name__ == "__main__":
    main()
