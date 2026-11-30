# Godot Repository Evaluation — 2026-11-30

Scope: first-pass evaluation of reusable Godot AI and automated-testing repositories for Divslayer (Godot 4.7.2, GDScript, Android/GL Compatibility). This is an evaluation record, not an endorsement to import dependencies blindly.

## Decision summary

| Repository | Purpose | Evidence snapshot | Fit for Divslayer | Decision |
|---|---|---|---|---|
| [bitwes/Gut](https://github.com/bitwes/Gut) | GDScript unit/integration test framework | 2,799 stars, 157 forks, MIT, 83 open issues; latest release v9.7.1 (2026-07-10); README explicitly maps v9.7.1 to Godot 4.7.x; latest commit 2026-08-18 | Strong candidate for a small CI-only pilot. It supports CLI, input simulation, parameterized tests and JUnit XML. Divslayer already has a large custom test runner, so wholesale replacement would add risk and duplicate coverage. | **Pilot only**, in a disposable branch/workflow; do not replace current tests. |
| [bitbrain/beehave](https://github.com/bitbrain/beehave) | Behavior-tree addon for NPC and boss AI | 3,336 stars, 176 forks, MIT, 28 open issues; latest release observed v2.9.3 (2026-08-18); latest commit 2026-09-20; 4.x branch | Conceptually relevant for complex enemy/boss behavior and has editor debug/performance views and automated tests. Divslayer's current enemy/boss AI is already custom and integrated with telegraphs, stagger, status effects, arena objects and class combat. Migrating it wholesale is high-risk. README compatibility wording and release tag/version wording are not fully aligned. | **Prototype before adoption**; test a single isolated enemy archetype in a throwaway copy and pin an exact release/commit. No production import yet. |
| [godot-gdunit-labs/gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) | Embedded Godot test framework | 1,323 stars, 83 forks, MIT, 36 open issues; latest release v6.2.3 (2026-11-01); latest commit 2026-11-22 | Strong feature set (scene runner, input simulation, mocks, parameterized tests, JUnit/HTML reports). However, the v6.2.x compatibility table explicitly lists Godot through 4.7.1, while this project currently builds with 4.7.2. v7 is a moving development line. | **Do not add yet**; revisit when a stable release explicitly supports the project's exact Godot version. |

Counts and timestamps are a GitHub API snapshot taken 2026-11-30. Stars/forks are popularity signals only, not proof of quality or compatibility.

## Divslayer architecture observations

- `project.godot` identifies Godot 4.7 and uses GDScript with GL Compatibility.
- The current project has an established custom test suite under `tests/` and `tools/run_all_tests.sh`, including headless test sharding and an autotest pass.
- `scripts/enemy.gd` owns the shared enemy movement/awareness/combat loop. `scripts/boss.gd` extends it with boss phases, telegraphs, stagger, status interactions and per-boss mechanics.
- The offline player agent in `experiments/offline-agent/` is opt-in and uses structured in-game state. It is not screenshot-based visual perception.
- No third-party behavior-tree or unit-test addon is present in the inspected project root/addons path at this branch snapshot.

## Recommended next actions

1. Preserve the existing custom test suite as the required baseline.
2. Run a GUT 9.7.1 pilot against one isolated GDScript test in a disposable CI workspace. Compare setup cost, runtime, failure exit codes and JUnit output. Do not copy it into the production project unless the pilot adds measurable value.
3. Build a throwaway Beehave integration sample with one non-critical enemy archetype. Verify Godot 4.7.2 parsing, lifecycle, deterministic behavior, performance and license notices before considering any production migration.
4. Keep current boss combat logic intact during the prototype. Do not alter boss HP, damage, telegraph timing or player stats to make tests pass.
5. For any adopted dependency, pin a release/commit, preserve its LICENSE/copyright notices, record transitive dependencies and add regression tests before merging.

## Source links

- Beehave README: https://github.com/bitbrain/beehave/blob/godot-4.x/README.md
- Beehave releases: https://github.com/bitbrain/beehave/releases
- Beehave open issues: https://github.com/bitbrain/beehave/issues
- GUT README and Godot compatibility table: https://github.com/bitwes/Gut
- GUT releases: https://github.com/bitwes/Gut/releases
- GdUnit4 README and compatibility table: https://github.com/godot-gdunit-labs/gdUnit4
- GdUnit4 releases: https://github.com/godot-gdunit-labs/gdUnit4/releases
