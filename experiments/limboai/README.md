# LimboAI v1.8.1 — isolated Godot 4.7.2 prototype

This folder is a disposable, standalone test project. It is not a production dependency and does not modify Divslayer's current enemy script or boss AI.

## What it tests

- The official LimboAI 1.8.1 GDExtension and BTPlayer node.
- A minimal Behavior Tree that finds the player group and pursues the player.
- A headless runtime assertion that the enemy closes the distance.
- An Android APK export and an Android emulator smoke test using the official Godot 4.7.2 native libraries.

The prototype deliberately uses no demo art or demo-project scenes. It contains only original test shapes and two short GDScript BTAction tasks.

## Pinned upstream

- Source: https://github.com/limbonaut/limboai/tree/v1.8.1
- Release: https://github.com/limbonaut/limboai/releases/tag/v1.8.1
- License: MIT
- Godot target: 4.7.2
- Android library asset: limboai+v1.8.1.godot-4.7.2.android-lib.zip
- Android asset SHA-256: b3fb89a8daa473f85c614e7a4d2476e13bc15184c80e7e9f4ff96ab1d0e823b3
- Linux editor asset SHA-256: aefe16e6d7e2a61e75b14cfa0e216200bbcfff637f0da4eaba1368830aa546b4

The workflow downloads release binaries into a temporary runner directory; no GDExtension binary is committed to this repository.

## Acceptance boundary

A passing headless test proves the Behavior Tree runs in Godot 4.7.2 and moves the prototype enemy. A passing emulator test proves the corresponding Android architecture's native library loads and the BTPlayer runs inside the APK. It does not prove that LimboAI should replace Divslayer's bespoke enemy or boss systems.

Next integration candidate, only after this prototype passes: one ordinary non-boss enemy in a disposable Divslayer copy. Keep all bespoke boss state machines unchanged.
