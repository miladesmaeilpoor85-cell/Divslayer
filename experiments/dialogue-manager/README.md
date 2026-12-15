# Dialogue Manager experiment — Thornwood Toll

**Status: isolated prototype; not production integration.**

This experiment evaluates Nathan Hoad's [Godot Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) against one existing Divslayer side quest: **Thornwood Toll** (Sindokht / Ashkbus).

## Upstream review

- Version: v4.2.0
- Pinned upstream commit: bbf9d2a5f6a9eaa276310eea8b1379a936239d2e
- License: MIT (upstream LICENSE file)
- Engine support stated by upstream README: Godot 4.6+
- Source is downloaded at the pinned commit for CI and is not copied into the active addons folder.

## What this prototype checks

1. The dialogue DSL compiles under the project's Godot 4.7.2 version.
2. The opening line exposes response choices, including a conditionally disabled option.
3. The note attached to the disabled option maps to the existing dialogue.gd choice API ({label, ok, note}).
4. A selected branch calls the existing Game.toll_set("active") state API; in the isolated smoke project, a small fake Game autoload implements the same public method contract.
5. Static line IDs are translated through the same Game.t(en, fa) interface used by Divslayer, rather than switching the game to TranslationServer.
6. The adapter maps lines and options to the existing dialogue control's open(), choose(), finished and chosen interface, retaining its portrait argument and its current typewriter / RTL presentation.

## Architectural decision

Do **not** replace scripts/dialogue.gd. It already owns the visual design, portrait rendering, pause behavior, typewriter effect, Persian RTL layout and disabled-option presentation. The candidate addon should only own the branching/story data and state-condition traversal.

The adapter in this experiment is a compatibility layer, not a finished production integration. It is not called by the live merchant interaction yet.

## Safety boundary

- All files are under experiments/dialogue-manager/.
- The sandbox has its own project.godot and a test-only Game autoload.
- No active project setting, autoload, scene, dialogue caller, save format, art, gameplay script or Android export setting is changed.
- The addon is not bundled into the Android game by this experiment.

## Full-game Thornwood Toll regression

The isolated experiment CI now stages the pinned Dialogue Manager runtime only inside a disposable copy of the full game, runs the adapter/UI test, and then also runs the existing `tests/tolltest.gd` suite. That legacy suite exercises the implemented quest outcomes and state paths: stealth/ghost pickup, noticed/snatch alarm, ledger pickup, watcher/parley, pay, fame, class-specific oath/hand/dragon, ledger reward, fight commitment and re-entry, truce break, boss defeat, save round-trip, objective/compass and Sindokht's merchant discount.

This is a **regression check with the add-on staged**, not proof that those legacy paths have already been rewritten as Dialogue Manager nodes. The current DSL file still covers the opening, quest acceptance, conditional ledger response and details loop only. Full DM parity remains a gate before any migration or merge.

## Current gates and limitations

The latest repeated CI runs on the experimental head produced 22/22 DSL smoke assertions, 38/38 full-game UI/adapter assertions, and 60/60 assertions from the existing end-to-end Thornwood Toll regression, with no assertion failures or script/parse errors. The full-game UI test injects `InputEventScreenTouch` into the actual game's Viewport and verifies the choice buttons respond; this is virtual touch-event coverage, **not** a physical Android handset test. The regression suite also runs the current production quest logic unchanged, so it is not proof that all paths have been migrated into Dialogue Manager nodes.

The Godot process reports ObjectDB/resource-in-use warnings during test shutdown (counts vary between runs). They do not fail the test assertions but remain cleanup debt to investigate. The CI staging is temporary and is removed before the job ends.

This still does **not** establish final phone-resolution layout, physical touchscreen delivery, or Android APK behavior on a handset. Keep this PR Draft until a device test, full Dialogue Manager route parity, and resource-cleanup review are complete.

## Local reproduction

The workflow downloads the pinned upstream source, copies addons/dialogue_manager/ into the sandbox, imports the sandbox with Godot 4.7.2, and runs smoke_test.gd headlessly.


## Full parley route coverage — 30 November 2026

The isolated full-game workflow now also loads `sandbox/parley_prototype.dialogue` and runs `parley_route_test.gd` against the real `main._parley_resolve()` handler. It covers the seven Ashkbus choices: pay, fame, Paladin oath, Rogue hand, Mage dragon, ledger, and fight. The adapter does not duplicate reward or combat logic; each selected Dialogue Manager response is delegated to the existing game resolver. Class-only choices are hidden for incompatible classes, while a Mage's dragon choice remains visible but disabled below six mana.

Latest passing verification: [run #46317767140](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46317767140) — 22/22 sandbox DSL, 38/38 real-game UI/save, 83/83 Dialogue Manager parley-route, and 60/60 existing full Thornwood Toll regression checks (203 total, zero failures).

The route test uses virtual viewport touch events and verifies actual game-owned effects. It explicitly reports `physical_android_touch_verified=false`. The real Sindokht production caller still uses the original dialogue flow; no Dialogue Manager addon/autoload or gameplay changes are enabled in the production project. Keep the PR Draft pending physical Android touch/device validation, visual sizing review, resource cleanup, and a reviewed mutation allowlist.
