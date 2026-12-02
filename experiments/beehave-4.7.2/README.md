# Beehave 2.9.3 — isolated Godot 4.7.2 evaluation

This is a disposable Behavior Tree proof-of-concept. It is not a production dependency and does not change Divslayer's enemy, boss, balance, maps or Android project settings.

## Pinned upstream evidence

- Upstream: https://github.com/bitbrain/beehave
- Pinned release: [v2.9.3](https://github.com/bitbrain/beehave/releases/tag/v2.9.3)
- Pinned commit: `773a5f6dd9b3433cdb8735ab35e9043d4cd60674`
- Addon licence: MIT (the upstream `addons/beehave/LICENSE` is checked in CI)
- Target tested here: Godot 4.7.2
- Addon implementation: GDScript; no GDExtension/native Android library is used.
- Upstream CI for the `godot-4.x` branch passed on Godot 4.5.1, 4.6.3 and 4.7 in run [35537492694](https://github.com/bitbrain/beehave/actions/runs/35537492694).

The upstream README compatibility table and release note are not perfectly aligned for newer Godot versions. This POC pins the actual v2.9.3 release tag, verifies its plugin version, and runs an explicit Godot 4.7.2 import/runtime test instead of trusting the README table alone.

## What the proof tests

The isolated scene creates a small enemy decision tree using the upstream `BeehaveTree`, `SelectorComposite`, `SequenceComposite`, `ConditionLeaf`, `ActionLeaf` and Blackboard APIs. Five cases verify priority selection:

1. an incoming telegraph selects Dodge;
2. a target in attack range selects Attack;
3. a visible target outside attack range selects Chase;
4. no visible target selects Patrol;
5. when all conditions fail, the tree returns FAILURE and performs no action.

It also checks that the editor plugin's two documented autoloads are present and that the tree can be disabled/re-enabled. The CI job pins the upstream commit, copies only the addon into this disposable project, imports it in the Godot editor and runs the test scene.

## Integration decision

A passing POC proves the pinned addon imports and its decision-tree primitives behave in this small fixture. It does **not** prove improved enemy combat, lower CPU cost, better mobile performance or production readiness.

Before any production proposal:
- compare against the existing enemy AI on the same real Divslayer encounter;
- preserve boss-specific state machines unless a separate boss-specific case proves value;
- profile tick cost with several simultaneous enemies;
- compare baseline and addon Android APKs and test on an Android emulator and a physical handset;
- measure editor enable/disable, scene reload and autoload cleanup;
- retain the current bespoke AI if Beehave does not add measurable maintainability or behavior value.

No Beehave files or autoloads are added to the main game project by this branch.


## Full-game live enemy probe

The follow-up branch adds `tests/beehave_enemy_parity.gd` and runs it against eight real Skeleton nodes spawned by the Divslayer forest world. It attaches a Beehave decision-tree **observer** to each live enemy, checks that the observer's chase/patrol classification matches the enemy's live `alert` state, records the existing enemy's movement toward the player, and measures observer tick cost.

Important boundary: this is deliberately not a behavior replacement. The existing `scripts/enemy.gd` remains authoritative for movement, combat, special attacks and balance. The observer does not write velocity or call attack/dodge methods. This test proves the addon can coexist with actual game enemy instances and gives a baseline for overhead; it does not yet prove that replacing the bespoke AI with Beehave improves gameplay. A later integration experiment would need a narrowly scoped opt-in adapter and an A/B test before any production proposal.
