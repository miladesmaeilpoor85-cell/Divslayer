# LimboAI v1.8.1 — isolated Godot 4.7.2 prototype

This folder is a disposable, standalone test project. It is not a production dependency and does not modify Divslayer's current enemy script or boss AI.

## What it tests

- The official LimboAI 1.8.1 GDExtension package and BTPlayer node.
- A minimal Behavior Tree built from BTRepeat and BTCallMethod that finds the player group and approaches it through a method on the agent.
- A headless runtime assertion that the enemy closes the distance.
- An Android debug APK export and an Android emulator smoke test using the official Godot 4.7.2 native libraries. The test maps the debug selector to LimboAI's official Android `template_release` binaries because the pinned package does not ship a distinct Android template-debug library.

The prototype deliberately uses no demo art or demo-project scenes. It contains only original test shapes and one small Node2D agent method invoked by LimboAI's built-in BTCallMethod task.

## Pinned upstream

- Source: https://github.com/limbonaut/limboai/tree/v1.8.1
- Release: https://github.com/limbonaut/limboai/releases/tag/v1.8.1
- License: MIT
- Godot target: 4.6+ GDExtension (tested here with Godot 4.7.2)
- GDExtension asset: limboai+v1.8.1.gdextension-4.6.zip
- GDExtension asset SHA-256: 0910411f8dbc0da8920f6c8bbbb6397c347cd9f2f193942468a702dfb11d5f0e
- Godot runtime and Android export templates remain pinned to official Godot 4.7.2 downloads.

The workflow downloads the official GDExtension package into a temporary runner directory; no GDExtension binary is committed to this repository. Before Android export, it validates that the APK includes the `template_release` LimboAI libraries for both x86_64 and arm64, not the editor-only binaries. The 4.7.2 editor and Android template archives are Godot-engine module builds and are intentionally not used for the GDExtension integration.

## Acceptance boundary

A passing headless test proves the Behavior Tree runs in Godot 4.7.2 and moves the prototype enemy. A passing emulator test proves the corresponding Android architecture's native library loads and the BTPlayer runs inside the APK. It does not prove that LimboAI should replace Divslayer's bespoke enemy or boss systems.

Next integration candidate, only after this prototype passes: one ordinary non-boss enemy in a disposable Divslayer copy. Keep all bespoke boss state machines unchanged.
