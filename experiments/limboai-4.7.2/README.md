# LimboAI Godot 4.7.2 + Android compatibility probe

## Purpose / هدف

This is an isolated compatibility and package-size experiment. It does **not** add LimboAI to the Divslayer production project and does not change enemy AI, balance, assets, exports or gameplay.

این پوشه فقط برای آزمون سازگاری و اندازهٔ APK است. افزونه به پروژهٔ اصلی Divslayer اضافه نشده و هیچ تغییری در هوش دشمن‌ها، توازن، دارایی‌ها یا خروجی رسمی بازی ایجاد نمی‌کند.

## Candidate assessment / ارزیابی گزینه

- Upstream: https://github.com/limbonaut/limboai
- Release pinned for this probe: [v1.8.1](https://github.com/limbonaut/limboai/releases/tag/v1.8.1)
- License: MIT for LimboAI source/plugin code. Demo content has separate licensing and is deliberately not copied into this probe.
- Repository activity snapshot (2 Dec 2026): 3,160 stars, 162 forks, updated 1 Dec 2026, 58 open issues. Stars/forks are popularity signals only, not quality or security proof.
- README support matrix: v1.8.x GDExtension/Asset Library builds support Godot 4.6 or higher; the module build targets Godot 4.7.
- The pinned GDExtension package is the artifact used by this probe; its manifest declares Android debug/release libraries for ARM64, ARM32, x86_64 and x86_32. The separate 206.8 MB `godot-4.7.2.android-lib` release asset belongs to the custom-engine/module template pipeline and is deliberately not downloaded for a GDExtension project. The upstream GDExtension build workflow has separate Android targets and packages their native libraries inside the addon.
- LimboAI supplies Behavior Trees and hierarchical state machines, runs trees through `BTPlayer`, and permits GDScript custom `BTAction` / `BTCondition` tasks.

Official references:
- https://github.com/limbonaut/limboai
- https://github.com/limbonaut/limboai/releases/tag/v1.8.1
- https://github.com/limbonaut/limboai/blob/master/LICENSE.md
- https://limboai.readthedocs.io/en/stable/getting-started/getting-limboai.html
- https://limboai.readthedocs.io/en/stable/classes/class_btplayer.html
- https://limboai.readthedocs.io/en/stable/behavior-trees/custom-tasks.html

## Test design / روش آزمون

The workflow downloads the upstream release archives and validates their SHA-256 checksums before use. It creates two minimal, disposable Godot 4.7.2 Android projects with identical export settings:

1. baseline APK without LimboAI;
2. test APK with the pinned GDExtension and Godot 4.7.2 Android libraries.

Both APKs are exported and verified. CI compares their actual APK byte sizes, inspects packaged LimboAI native libraries, installs the plugin APK on an x86_64 Android emulator, and runs a real `BTPlayer → BehaviorTree → BTSequence → custom GDScript BTAction` smoke test. The POC artifact contains the measured APK sizes, size delta, SHA-256 sums, and emulator log.

The size report compares the actual baseline and LimboAI APK files byte-for-byte; the size of any upstream toolchain archive is not used as a proxy for APK growth.

## Decision gate / شرط پذیرش

No production integration is authorized by this experiment. A future integration proposal must additionally demonstrate:
- acceptable APK size increase for ARM64 and the target Android devices;
- editor import and play testing with Godot 4.7.2;
- Android runtime execution on a physical handset, not only an emulator;
- no regressions in all four classes and the existing Godot test matrix;
- a concrete enemy/NPC use case that justifies the dependency, instead of replacing already-working code without benefit.

Until these gates pass, retain the current deterministic offline player-agent experiment and native game AI unchanged.
