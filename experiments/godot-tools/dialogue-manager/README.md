# Dialogue Manager — isolated compatibility experiment

- Upstream: https://github.com/nathanhoad/godot_dialogue_manager
- Release tag: v4.2.0 for Godot 4.7
- Pinned upstream commit: bbf9d2a5f6a9eaa276310eea8b1379a936239d2e
- License: MIT (copyright Nathan Hoad and Dialogue Manager contributors)

This experiment does not install the addon in the Divslayer project. CI checks out the pinned upstream tag, copies it into a disposable smoke-test project and runs it against the same Godot 4.7.2 binary used by the game.

## What the smoke test exercises

1. Compiling a branching dialogue resource from text.
2. Structured speaker, line and response data.
3. Conditional response availability using an injected quest-state dictionary.
4. Conditional story gates (if / else).
5. Mutations that update a quest-state field after a selected response.
6. Stable dialogue and response IDs which could be bridged to the game's translation table.

## Divslayer integration constraints found during review

The game already has a custom scripts/dialogue.gd dialogue panel. It handles Persian RTL/LTR layout, NPC/hero portraits, typewriter pacing, pause/unpause, button styling and response selection. The existing quest story is stored in scripts/story.gd as English/Persian pairs, while tests/storytest.gd checks Jamshid's entire progression, rewards, compass targets, old-save catch-up and save/load behavior.

Dialogue Manager can provide a structured branching and condition/mutation layer, but its example balloon must not replace the game's custom presentation. A future adapter would map DialogueLine.character and DialogueLine.text into the existing panel, map DialogueLine.responses into its choose() options and translate stable IDs through the existing Game.t/story table. The current game UI, localization mechanism and save schema must remain authoritative unless a separate migration is designed and regression-tested.

## Promotion rule

No addon source, autoload, scene, dialogue content or game script is added to the actual game by this experiment. A passing smoke test would prove the pinned release can compile and execute a representative branching quest dialogue under Godot 4.7.2; it would not prove the adapter or full quest migration is complete.
