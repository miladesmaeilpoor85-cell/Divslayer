# Dialogue Manager experiment — Thornwood Toll

Date: 29 November 2026

## Decision boundary

This is an isolated prototype on `experiment/dialogue-manager-toll-20261129`. It does not add the upstream addon to the production project, alter `project.godot`, register an autoload, or change game scenes, scripts, quest data, Android export settings, or APK contents.

## Upstream review

- Project: https://github.com/nathanhoad/godot_dialogue_manager
- Reviewed release: v4.2.0
- Pinned source commit: `bbf9d2a5f6a9eaa276310eea8b1379a936239d2e`
- Upstream README targets Godot 4.6+; this experiment tests with Divslayer's Godot 4.7.2.
- License: MIT; the license is included in the transient CI checkout and must accompany any future vendored copy.
- The source includes a full editor plugin and runtime. This prototype checks the runtime compiler/branching API only; it deliberately does not enable the editor plugin or ship its files in Divslayer.

## Why this side quest

Thornwood Toll already has a state machine, bilingual text, multiple player outcomes and `tests/tolltest.gd`. It gives a meaningful integration target without inventing a new quest. The prototype uses the existing `Game.toll_st()`, `Game.toll()` and `Game.toll_set()` methods rather than duplicating quest state.

## Adapter contract

`DivslayerDialogueAdapter` maps Dialogue Manager's line and response objects into the existing `scripts/dialogue.gd` API:
- normal lines call `open(speaker, [text], portrait)`;
- response lines call `choose(speaker, text, options, portrait)`;
- `fa` and `portrait` tags are metadata; Persian text is selected through `Game.lang` and `Game.t()`;
- `is_allowed` is mapped to the existing disabled-choice `ok` flag;
- the existing UI remains responsible for typewriter, RTL/LTR layout, portrait positioning, pausing, and user input.

The prototype does not replace the current in-game conversation path.

## Test coverage

The dedicated Godot 4.7.2 workflow checks:
1. the dialogue DSL compiles from the pinned upstream code;
2. a new quest state selects the offer;
3. selecting accept calls the real `Game.toll_set("active")` mutation;
4. the active-state branch is selected on the next conversation;
5. the ledger choice remains disabled until the existing quest flag permits it;
6. adapter payloads preserve portrait metadata, disabled choices, and Persian text.

The workflow checks an actual Dialogue Manager runtime session in CI, but not a physical Android device, final visual layout, save migration across an existing user profile, or the complete live Sindokht interaction in a launched game. Those remain promotion gates.

## Security / compatibility notes

Dialogue files can call exposed game-state methods through Dialogue Manager mutations. Only this experiment's explicit calls to the existing toll quest API are included. A production rollout would need a strict allowlist of callable game-state methods and review of every `$>` mutation; dialogue-authored scripts must not be treated as trusted arbitrary code.

## Promotion decision

Do not merge the addon into `main` or produce an APK from this prototype yet. First pass the CI test, then validate the live UI interaction in a disposable game build (Persian and English), test save/load and all existing toll outcomes, and compare the actual content-authoring benefit against maintaining the current `scripts/toll.gd` approach.
