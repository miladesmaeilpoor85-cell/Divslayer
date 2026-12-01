# Third-party Repository and Asset Reuse Review — 2026-12-01

## Purpose and decision rule

This review looks for existing Godot tools, gameplay systems, and 2D assets that can reduce custom work in Divslayer without destabilizing the current project or diluting its Persian-myth / Shahnameh / Thousand and One Nights art identity.

Stars and forks are adoption signals only. They are not evidence of code correctness, compatibility, license scope, or production quality. Before importing a candidate, review its README and installation path, current maintenance, open issues, releases, CI/tests, source code, dependencies, license, and fit with Divslayer's runtime architecture.

**No third-party code or art was imported by this review.** This is an evaluation register, not permission to ship any listed asset. Every candidate must pass a disposable-project test and Divslayer-specific QA before promotion.

## Divslayer integration constraints

- The game is a 2D Godot 4.7.2 project.
- Maps are built at runtime by `scripts/world.gd` from JSON returned by `Game.map_data()`; map geometry, exits, walls, hazards, NPCs, enemy spawns, and visual objects are not authored as standalone level scenes.
- The world creates a `YSort` node and places runtime objects under it. Cosmetic object metadata is read from `data/map_object_sprites.json`; terrain materials and splat maps are configured by `scripts/fx/terrain.gd` and `data/terrain.json`.
- Existing project systems already cover combat, player classes, equipment/gear, skills, dialogue/story, quests, map props, lighting, ambience, and terrain rendering. A new framework that duplicates these systems is not automatically an improvement.
- For visual assets, consistency with the existing dark-fantasy painterly/illustrated presentation and readability at phone scale matter more than raw asset count.

## Repository candidates

### 1. Godot ARPG Kit — inspect selectively, do not transplant wholesale

- Repository: https://github.com/ClarkWain/godot-arpg-kit
- License: MIT (repository LICENSE reviewed).
- Snapshot: 23 stars, 1 fork, 0 open issues; last push 2026-10-10.
- Latest release: `v0.2.0`, published 2026-10-10.
- README: Godot 4.5+ (4.4 is described as unverified), pure GDScript, no third-party add-on dependencies. Components include combat, stats, status effects, skills, inventory, equipment, loot, and quests.
- Tests/CI: README describes 228 tests across five modules and a GitHub Actions matrix for Godot 4.5 and 4.6.3. Recent release workflow runs inspected during this review completed successfully. The README and the workflow's version matrix do **not** establish Godot 4.7.2 compatibility.
- Open issues: none in the repository's open-issues endpoint at review time.
- Code/architecture observation: component-based and data-driven with Resource assets and event buses. The project is reusable as a reference implementation, but it overlaps several Divslayer gameplay responsibilities.
- Decision: **do not add the framework as a dependency**. First compare specific gaps and test patterns against current Divslayer systems; extract only an isolated algorithm or regression-test idea when it demonstrably improves the game without duplicating systems.

### 2. Godot Dialogue & Quest System — no current integration

- Repository: https://github.com/CodingQuests/godot-dialogue-quest-system
- License: MIT (repository LICENSE reviewed).
- Snapshot: 0 stars, 1 fork, 0 open issues; last push 2026-10-09.
- Latest release: `v1.0.0`, published 2026-10-03.
- README: Godot 4.7+; tested on Godot 4.7.2 on Windows. The author states earlier 4.x versions are untested. Features include graph-based dialogue resources, conditions/effects, quest objectives, event bus, save/load, and an editor dialogue graph.
- Tests/CI: no repository Actions workflow or automated test matrix was verified in this review. The README describes a Windows test statement, not an automated cross-platform result.
- Code/architecture observation: introduces `DialogueManager`, `QuestManager`, and `GameEvents` autoloads plus its own inventory-facing interfaces. Divslayer already has `scripts/dialogue.gd`, `scripts/story.gd`, quest/story state and related tests.
- Decision: **do not merge or replace Divslayer's dialogue/story stack**. Revisit only if a concrete missing authoring feature justifies a disposable compatibility test and a migration plan.

### 3. Vu Scatter 2D Lite — strongest editor-tool candidate for a controlled pilot

- Official Godot Asset Library entry: https://godotengine.org/asset-library/asset/5590
- Source: https://github.com/Trixt33r/vu-scatter-2d-lite
- License: MIT for the add-on; the project README says demo art is CC0. Keep the MIT notice if the add-on source is redistributed. Do not treat the add-on license as a license for any user-supplied prop art.
- Snapshot: 0 stars, 0 forks, 0 open issues; repository created/pushed 2026-11-05. Asset Library entry is version 1.0.0, submitted 2026-11-06, community support.
- README: supports Godot 4.4 through 4.7; brush painting, erasing, placing one prop, random scale/tilt, up to three props per layer, undo, sample forest and a user guide.
- Tests/CI: no automated test workflow or test suite was found in the repository tree inspected. Its Godot 4.7 compatibility is an author statement and Asset Library listing, not an independent Divslayer test.
- Code observation: the package is an `EditorPlugin`; its `Placer` builds ordinary `Node2D`/ `Sprite2D` nodes. Its README says painted props are normal nodes and no plug-in code runs in the exported game.
- Architectural fit: useful for authoring a static decorative layer, but it does not plug directly into Divslayer's JSON-built maps. A safe pilot would create a separate decoration sub-scene under the map's `YSort`, or export reviewed positions into the existing map-object data. Keep collisions, exits, enemy spawns, and interactables in the existing authoritative map data.
- Decision: **pilot in an isolated branch / disposable scene only**. Do not enable it globally in the production project and do not ship the editor plug-in as a runtime dependency. Promote only after a Godot 4.7.2 editor-open test, deterministic placement check, mobile render/performance test, and art-style review.

### 4. Scatter2D (alex9978) — hold due to engine-version ceiling

- Godot Asset Store listing: https://store.godotengine.org/asset/alessandro-rasulo/scatter2d/
- Source: https://github.com/alex9978/scatter2d (default branch `v4`).
- License: MIT is declared by the Asset Store listing and the repository's license file; GitHub repository metadata reports `NOASSERTION`, so retain the actual license file with any future use.
- Snapshot: 31 stars, 0 forks, 1 open issue; latest repository push and release `v1.4.1` on 2026-01-25.
- README/store description: editor-side 2D procedural placement using positioning rules, shapes and TileMapLayer domains. The store lists Godot 4.1–4.6 and no user reviews.
- Open issue: #5, Y-sorting does not work when there are multiple ScatterItems (updated 2026-09-07).
- Decision: **do not install on the Godot 4.7.2 project until compatibility is explicitly verified**. The store's maximum supported engine version is 4.6, and the reported Y-sorting issue is directly relevant to top-down scenes.

### 5. Tiddybub/2d-assets — discovery catalogue, not a blanket asset license

- Repository: https://github.com/Tiddybub/2d-assets
- Snapshot: 36 stars, 15 forks, 1 open issue; latest push 2026-07-28. No release was found in the repository's releases endpoint.
- README claims a curated catalogue of 1,101 packs and says each pack has a `SOURCE.md`; categories include 248 fantasy packs and 19 nature packs.
- Repository-level license metadata is `NOASSERTION`. This is a catalogue of separately sourced art, not one uniform asset license. Each chosen folder's `SOURCE.md` and the original source page must be checked independently.
- Example checked: `nature/foliage-pack` points to Kenney's Foliage Pack and records CC0-1.0; the official Kenney page also identifies CC0. This can be considered for selective foliage props only after visual style review.
- Example checked: `fantasy/oga-caravan` records CC0, but its source describes an isometric/map-symbol caravan; it is not approved as a Divslayer world sprite.
- Decision: **use only as a search index**. Never copy the full catalogue or infer that every file is cleared from the repository README alone. Import individual packs only after checking their own source, license, content and style.

### 6. SmartShape2D — mature project, poor fit for current map architecture

- Repository: https://github.com/SirRamEsq/SmartShape2D
- License: MIT.
- Snapshot: 1,762 stars, 80 forks, 16 open issues; last push 2026-08-07.
- Purpose: a 2D shape/terrain tool for Godot. It can be valuable in a project whose levels are authored from its shape nodes.
- Relevant open issues include collision-polygon edge behaviour (#186) and edge-width controls (#201).
- Decision: **do not replace Divslayer's terrain/map system with it**. Current maps use JSON geometry and texture-splat terrain; adopting a second shape authoring system would require a substantial map pipeline conversion.

### 7. Terrain3D — not applicable

- Repository: https://github.com/TokisanGames/Terrain3D
- License: MIT; snapshot 4,950 stars, 386 forks, 96 open issues; last push 2026-11-21; release `v1.1.0-stable` published 2026-10-30.
- Purpose: high-performance editable 3D terrain.
- Decision: **reject for Divslayer's current 2D map pipeline**. Popularity does not overcome the architectural mismatch.

## Asset-source notes

- Kenney Foliage Pack: official source https://kenney.nl/assets/foliage-pack; official page lists CC0, 100+ files and a 2016 release. Good candidate pool for secondary vegetation, but individual sprites must still be checked for visual fit and actual source files recorded.
- Kenney Roguelike/RPG Pack: official source https://kenney.nl/assets/roguelike-rpg-pack; 1,700 CC0 tiles on a 16×16 grid with 3/4-view/isometric presentation. **Not recommended as Divslayer's primary art** because of perspective, scale and style mismatch.
- OpenGameArt RPG Tileset by Russpuppy: https://opengameart.org/content/rpg-tileset; CC0, but a 2013 16×16 pixel set. Reference/prototype material only; not a direct replacement for the existing painted art.
- Penzilla's free Top-down Fantasy RPG hex tiles: https://penzilla.itch.io/top-down-hex-tiles; the listing references a separate Standard License and ties commercial use to purchase. Do not treat the free download as confirmed unrestricted commercial use without reading that license.
- Third-party indexes that claim CC0 (including FreeGameSprites) are leads only. The original source/license and exact asset must be independently verified before use.

## Current source-rights register snapshot — 2026-12-01

The current `main` branch register at review time contains **403 image records, all 403 set to `UNVERIFIED`**. The blank-field counts are: creator/source 369, tool/provider 369, creation date 376, license/terms 369, private proof reference 392. All rows have a nonblank path and the explicit `UNVERIFIED` status. This confirms that the blocker is missing provenance/evidence rather than an absent status field. Do not convert any row to `VERIFIED` based on this count or on a repository-level license alone.

## Vu Scatter 2D Lite isolated pilot — result

The follow-up pilot is tracked in [PR #96](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/96). It downloads upstream commit `9cce95f74d7b1eee13a6ecf19df7f918c5c90a71` only during CI into a disposable Godot project; the add-on source is not committed to Divslayer's production project.

Two successive runs established different things:
- [Initial isolated Godot 4.7.2 pilot #46565382580](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46565382580) passed the editor startup, Sprite2D placement, source metadata, layer enumeration, and spatial sampler checks.
- [Expanded isolated pilot #46565957902](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46565957902) passed on the updated head after adding the strict JSON bridge. It verified the official Godot 4.7.2 checksum, opened the headless editor with the plugin enabled, and ran the expanded smoke test.

The expanded smoke test verified:
- `Placer.build()` returns a Sprite2D at the requested position and writes the source-resource metadata.
- `ScatterLayer2D` lists the placed child.
- Spatial sampler insert/remove, brush-radius bounds and minimum spacing.
- A source allowlist can convert a test texture into a JSON `objects` record with a known `g_oak` / `tree` identity.
- The output survives JSON encode/decode and contains only the expected eight map-object fields.
- A transformed/scaled prop is rejected rather than silently losing a transform that the current map schema cannot represent.

The strict export helper is decoration-only: source paths must be allowlisted; sprite IDs must use the `g_` prefix; kinds are restricted to tree/pine/bush/rock; objects are non-wall, non-animated and have no smoke/interactions. It exports an `objects` payload only. It cannot change map walls, exits, NPCs, enemy spawns, pickups or gameplay state. No production map JSON or game script was changed.

The upstream icon was replaced **only inside the temporary pilot** with a local test icon because its embedded C2PA manifest identifies a different AI vendor; this is a provenance precaution, not an allegation about the plug-in's code. The upstream MIT license remains in the temporary add-on copy. SVG fixture/icon sources are stored as `.svg.template` and materialized only in CI so the game's artwork audit does not classify them as game art.

**Interpretation:** the plug-in's core placement helpers and a narrow, allowlisted JSON decoration conversion both work in Godot 4.7.2. The pilot does not test the visible brush UX, human-authored scene quality, sorting in a real Divslayer world, collision/path clearance, Android performance, or commercial-rights clearance. Keep the experiment isolated and Draft. The next gate is a real-editor usability/visual pass and a map-specific sorting/collision test before any production integration.

## Creative-tools artifact review — PR67

The PR67 Creative Tools artifact `15445414859` from run [#46563259687](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46563259687) included:
- Blender 4.0.2: a 512×512 first-pass Flame Seal relic concept and a generated `.blend` scene.
- Krita 5.2.2: a 512×512 final PNG and two-layer editable OpenRaster source.
- LMMS 1.2.2: an original eight-bar title-theme draft (20.0 seconds, stereo 44.1 kHz) and a 17.95-second review WAV. The preview file/container was checked with ffprobe, but musical suitability and mastering were not independently heard/approved.
- Audacity: the workflow only confirmed that the process stayed open for 8 seconds; it did not confirm waveform inspection, playback or mastering.

The relic icon is currently a concept, not a registered inventory asset. Its central flame remains geometric/simple and needs a visual pass at the actual item-slot size. The title-theme sketch is not a shipped soundtrack replacement. None of these files was imported into the game or cleared for commercial use by this review.

## Current recommended actions

1. Keep PR67's new ground and terrain work as the active visual baseline; it has passed all four CI pipelines and emulator launch on head `6b4ae53d1e1a0584c324482c0d9df47ec09ea28d`. Physical-device review of this exact APK is still needed.
2. The Vu Scatter 2D Lite isolated headless pilot passed on Godot 4.7.2. Next, prototype a strict, allowlisted decoration-only JSON exporter in the same disposable project; if sorting, deterministic output, or map-schema compatibility cannot be guaranteed, reject production integration.
3. Continue searching for individual, license-verified CC0 environment props whose style fits Divslayer. Do not replace the game’s core character/portrait art with generic asset packs.
4. Do not integrate the ARPG kit or dialogue/quest framework unless a specific missing system is identified and an isolated migration test shows a net improvement.
5. Keep all imported rights records `UNVERIFIED` until exact creator/provider, source, applicable license/terms and private evidence are checked. A repository's MIT code license does not license its sample art automatically.

## Review limitations

This review is a source/metadata/code-structure inspection. The candidate add-ons were **not** installed into the production project, and no claim is made that their interactive editor UI, full compatibility, or exported output has been tested by Divslayer CI. Metrics above are snapshots from 2026-12-01 and can change. Re-check live licenses and releases at the time of any future import.


## Additional AI and camera candidates — verified snapshot 2026-12-01

### 8. LimboAI — first choice for a bounded enemy-AI prototype, not yet a production dependency


#### Existing isolated Godot 4.7.2 + Android pilot — verified result

This prototype has now been run successfully in Divslayer PR #79, rather than remaining only a proposed next experiment:
- Workflow run: [LimboAI prototype and Android export #46563026382](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46563026382), completed successfully on 2026-12-01.
- The headless desktop run loaded the pinned LimboAI 1.8.1 GDExtension and ran the BTPlayer/BehaviorTree assertion successfully.
- The workflow exported and signature-verified a debug APK, confirmed that it contains the LimboAI Android runtime libraries for both `arm64-v8a` and `x86_64`, installed it on an Android 35 x86_64 Pixel 6 emulator, and observed `LIMBOAI_SMOKE_PASS distance=96.0 elapsed=3.2166667` in Android logcat. The emulator app remained in the foreground and a screenshot was captured.
- Measured standalone prototype APK size: **92,761,610 bytes** (about 88.5 MiB). APK SHA-256: `645f29b86ef2f9b898fb9bccc422ba0df1950b12a7e82c66a77e8c2cf6c0357f`. The GitHub Actions artifact is a ZIP containing the APK and diagnostics, not the APK itself.
- The downloadable artifact is [Divslayer-LimboAI-Prototype-Android-QA, artifact 15447780034](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46563026382). Its recorded retention expiry is 2026-12-15 02:45:46 UTC; it is a temporary QA artifact, not a release download.

**Limits that remain:** this is a minimal standalone chase demo, not the full Divslayer game and not a test of a production enemy/boss. The x86_64 Android emulator was exercised; the arm64 library was verified inside the APK but was not run on an arm64 device/emulator in this workflow. The APK is debug-signed with a temporary QA key and must not be distributed as a production build. The CI path runs the native runtime/headless behavior test; the upstream LimboAI editor dock was not accepted as visually tested because it crashes the headless editor runner when its layout loads. No paired baseline APK without LimboAI was built, so **92,761,610 bytes is not the measured incremental APK-size cost of LimboAI**.

**Updated decision:** the isolated technical prototype has passed its current desktop and x86_64 Android gates. Do not copy the plugin into the production project yet. The next acceptance gate is to run one ordinary enemy in a disposable copy of the actual Divslayer game, compare it against the current AI, test a representative boss pattern without replacing its bespoke state machine, build a matched no-plugin baseline and plugin APK to measure size delta, and run an arm64 Android runtime test. Keep the existing prototype and all source/binary downloads isolated from `main`.


**Current Divslayer AI baseline inspected:** `scripts/enemy.gd` is already a substantial custom system: stealth-aware aggro and rally/squad alerts, wandering, shooter spacing, leap and teleport moves, regional attacks, elite attacks/status effects, collision movement, knockback and contact damage. Bosses extend this in `scripts/boss.gd` with phase/stagger/shield/arena behavior. Therefore the next pilot must preserve these mechanics and compare a narrowly scoped behavior-tree decision layer on one ordinary enemy, not replace the enemy or boss scripts wholesale.
- Source: https://github.com/limbonaut/limboai
- License: MIT (upstream `LICENSE.md`).
- Snapshot: 3,157 stars, 161 forks, 58 open issues; last push 2026-11-29. Latest stable release: `v1.8.1`, published 2026-08-20.
- README: behavior trees and hierarchical state machines, visual editor/debugger, blackboard, demo/tutorial; custom tasks and states can be written in GDScript. The version matrix says 1.8.x GDExtension/AssetLib builds target Godot 4.6 or higher and the Godot module targets 4.7. The v1.8.1 release includes Godot 4.7.2 Android build assets.
- Tests/CI: upstream has a dedicated `test_builds.yml` workflow and a test suite. The latest inspected master test run, [#46261601329](https://github.com/limbonaut/limboai/actions/runs/46261601329) on 2026-11-29, passed. A prior run on the same day failed before the later successful run; retain this context rather than treating a single green run as proof of zero defects.
- Android packaging risk: the release's `godot-4.7.2.android-lib.zip` asset is about 206.8 MB compressed. This is a build-distribution archive, **not** a measured APK-size increase. Before adoption, identify the exact ARM64/ARMv7 libraries that would ship, verify the GDExtension loads on Android, and measure the final APK/AAB size and runtime stability.
- Fit: potentially valuable for reusable enemy/boss behavior and state transitions, but Divslayer already has gameplay AI. Replacing the whole system would add migration risk.
- Decision: **the isolated desktop and x86_64 Android prototype has passed** (details in the verified pilot section above), but the native editor workflow and full-game/ARM64 integration remain unproven. Keep the add-on outside the production project until a disposable copy of Divslayer runs one ordinary enemy, the existing AI and LimboAI implementation are compared on the same scenario, a matched no-plugin/plugin APK pair establishes the true package-size delta, ARM64 runtime loading is exercised, and mobile performance is acceptable.

### 9. Beehave — lighter GDScript alternative to compare against LimboAI

- Source: https://github.com/bitbrain/beehave
- License: MIT.
- Snapshot: 3,337 stars, 176 forks, 28 open issues; last push 2026-09-20. Latest stable release: `v2.9.3`, published 2026-08-18.
- README: scene-tree behavior nodes, debugger/performance monitors, GDScript add-on installation, and an automated test suite. It explicitly describes tests as part of the project workflow. The `godot-4.x` branch contains a substantial test tree and the `beehave-ci.yml` workflow.
- Compatibility caveat: the v2.9.3 release notes say it is compatible with latest Godot 4.7, while the README compatibility table says Godot 4.5+ uses 2.10+. The Godot Asset Store currently lists v2.9.3, MIT, minimum Godot 4.2, and marks the selected version as **unstable**. Treat these version signals as ambiguous until the exact tag is opened in Godot 4.7.2.
- Latest inspected upstream CI run, [#35537492694](https://github.com/bitbrain/beehave/actions/runs/35537492694), passed on 2026-09-20. This is older than the latest Divslayer pilot and must be rechecked when testing.
- Fit: worth comparing as a potentially simpler script-only behavior-tree option. It may have a smaller distribution burden than a C++ GDExtension, but no Android compatibility or APK-size result has been established for Divslayer.
- Decision: **keep as the fallback comparison candidate**. Test the exact v2.9.3 tag in a disposable Godot 4.7.2 project before making any architecture choice; do not install both frameworks into the production project.

### 10. Phantom Camera — useful camera candidate, but not yet selected

- Source: https://github.com/ramokz/phantom-camera
- License: MIT.
- Snapshot: 3,687 stars, 147 forks, 57 open issues; last push 2026-11-29. Latest stable release: `v0.12`, published 2026-11-17.
- README: Godot 4.4+, Camera2D/Camera3D behaviors, priorities, follow modes, damping and transitions between camera nodes. The Godot Asset Store listing reports 74 positive reviews, but marks its selected version as **unstable**.
- Open issues requiring attention include [#697 engine crash](https://github.com/ramokz/phantom-camera/issues/697), [#674 editor performance drop](https://github.com/ramokz/phantom-camera/issues/674), and [#701 camera desync](https://github.com/ramokz/phantom-camera/issues/701). No GitHub Actions workflow or automated test tree was found in the repository tree inspected.
- Fit: potentially useful for a boss entrance, cutscene, or controlled arena transition. Do not assume it should replace the existing camera arrangement; first inspect the current camera ownership and scene lifecycle.
- Decision: **defer to a small 2D camera-transition pilot** after the AI comparison. Require editor-open, scene-change, mobile touch, resolution/aspect-ratio and Android export checks before production use.

## Updated Vu Scatter pilot status — 2026-12-01

The newest inspected PR #96 pilot run is [#46567065733](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46567065733). Its Godot 4.7.2 isolated editor/plugin job completed successfully, including checksum verification of the official Godot binary, download of the pinned upstream add-on commit, opening the disposable editor project with the plug-in enabled, and prop-placement/spacing smoke tests. This confirms those headless test paths; it does **not** establish that the interactive brush UX is usable, that sorting/collision/path clearance is correct on a real Divslayer map, or that Android rendering/performance is acceptable.

## Recommended pilot order after this review

1. **LimboAI in a real Divslayer copy:** use the already-passing native prototype as a base, then test one non-boss enemy in a disposable copy without altering the shipped enemy or boss scripts. Compare identical scenarios against the existing AI, build matched baseline/plugin APKs, record the size delta, test ARM64 runtime loading, and capture performance evidence. Keep bespoke boss state machines intact.
2. **Beehave fallback:** if LimboAI's native/editor/packaging trade-offs are not justified, run the same bounded enemy scenario against exact Beehave v2.9.3 in its own Godot 4.7.2 disposable project. Compare maintenance, compatibility, tests and Android package footprint; never add both frameworks by default.
3. **Vu Scatter 2D Lite:** keep the existing isolated pilot; the next gate is a real-editor usability/visual pass and one representative map sorting/collision/path-clearance test.
4. **Phantom Camera:** test only a targeted 2D boss/story transition after reviewing the current camera code.
5. **Assets:** continue searching for individually cleared CC0 or commercially licensed props. Do not copy complete packs or use catalogue-level license claims. Every selected asset needs its own source URL, creator, exact license/terms, commercial-use status and evidence before its rights-register row can be marked verified.

No LimboAI, Beehave, Phantom Camera, or third-party art was added to the production project by this update. The existing drafts remain drafts; this document is a research/evaluation update, not approval to ship any third-party material.


## Restricted Godot MCP visual-playtest bridge — verified isolated experiment (2026-12-01)

### Exact upstream used

The live experiment in PR #79 uses **[satelliteoflove/godot-mcp](https://github.com/satelliteoflove/godot-mcp)**, not the earlier low-adoption Vollkorn-Games candidate listed in issue #93.

- Pinned source commit: `d25dfbb1684e890c4f24ec8e761126aa1e907c3d`, release `godot-mcp-v4.3.0`.
- License: MIT; the upstream LICENSE file was inspected. Preserve its notice if source is redistributed.
- Snapshot checked 2026-12-01: 194 stars, 25 forks, 2 open issues; last push 2026-11-27; v4.3.0 release published 2026-11-16.
- README: Godot 4.5+, Node.js 20+; 21 upstream tools / 86 actions. The upstream server includes powerful editor and runtime operations, including project/scene editing and `godot_exec` GDScript execution. Its README documents a read-only mode; the addon/server default local bridge binds to loopback.
- Upstream server build, unit/schema tests, and stdio protocol smoke test passed in Divslayer workflow [#46609013807](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46609013807). The release/server/addon version handshake matched 4.3.0 on Godot 4.7.2.
- The separate Vollkorn-Games candidate in issue #93 remains a different repository (8 stars / 3 forks, MIT, no releases, last push 2026-08-09 at the snapshot). Do not attribute the current successful experiment to that repository.

### Divslayer security boundary and result

The experiment is tracked in [PR #79](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/79) and ran only in disposable CI copies. The upstream addon was not installed or enabled in the production project.

- The read-only upstream mode passed checks that it hides input injection, editor mutation and in-game code execution while retaining project observation.
- A separate player gateway exposes **only five tools**: `player_controls`, `player_game_control`, `player_step`, `player_key_step`, and `player_screenshot`. It hides all raw Godot MCP tools and has no project-edit, launch/stop or arbitrary GDScript tool.
- Input uses a named-action allowlist and fixed keyboard allowlist. Tests rejected raw Godot execution, GDScript/report injection, unlisted actions and unlisted keys. Screenshots are returned as images; runtime telemetry is not exposed through the player gateway.
- Exact-head workflow [#46609013807](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46609013807) completed successfully: upstream build/tests, read-only/full-mode boundary probes, local handshake, disposable full-game import, and restricted input probe.
- The real-game probe recorded **8 short sessions** across Warrior, Mage, Rogue and Paladin on Village and Forest, with **28 screenshots**. Every session had a start/final screenshot and a visible-frame change. No project-source mutation or script/parse failure was reported by the workflow.
- This is a scripted, bounded input/evidence probe. It does **not** prove autonomous vision-based navigation, combat completion, NPC/quest outcome correctness, full-campaign completion, or physical-device touch.

### Important vision-agent distinction

The same-head screenshot-driven agent workflow [#46609013917](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46609013917) passed its JavaScript contract/safety tests and SDK resolution, but the **Vision-driven job was skipped** on the pull-request event. Actual model-driven play is dispatched separately and requires the owner-configured vision API secret. Do not describe the current run as a completed vision-model playthrough. The existing `OPENAI` repository secret must never be copied into source, logs, artifacts or chat; use only the workflow's secret mapping.

### Promotion decision

**Keep the MCP bridge as a CI-only, disposable player-test harness for now. Do not add the upstream addon to production `project.godot`, do not expose raw upstream tools to an unattended agent, and do not give it repository write permissions or signing credentials.** The five-tool proxy and allowlists are mandatory security controls. Before broader use, run the manual vision workflow on a small bounded stage, review its image/action trace and false decisions, and confirm clean shutdown/no source changes. Any expansion of the toolset requires a fresh security review.

The Actions artifact `divslayer-live-player-agent-evidence` (ID 15467353478) contains the 28 screenshots and probe reports; artifact `godot-mcp-isolated-experiment` (ID 15466638890) contains the MCP boundary report. Both are temporary CI artifacts retained until 2026-12-08.

## LimboAI: real Divslayer skeleton comparison and matched Android APKs — 2026-12-01

The earlier standalone LimboAI chase demo is now supplemented by an isolated test against an ordinary skeleton in the actual Divslayer dungeon. This was performed in the disposable baseline/LimboAI project copies from PR #79; no LimboAI addon or binary was added to the production project.

- Upstream remains [limbonaut/limboai](https://github.com/limbonaut/limboai), MIT, pinned to v1.8.1 and its Godot 4.7.2 GDExtension/Android runtime assets.
- Workflow [#46609013834](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46609013834) completed successfully. Both baseline and LimboAI copies imported; both headless real-game trials passed; both matched Android APKs exported and signature-verified; both APKs installed/launched on an Android 35 x86_64 emulator; each produced the expected logcat pass marker and a screenshot.
- Test scene: ordinary `skeleton` enemy in `dungeon`; the baseline moved 64.686943 px toward the player; the LimboAI build moved 64.686935 px and its behavior-tree action ticked 48 times. The measured movement difference was approximately **0.000008 px**. This confirms the tree was active and behavior stayed within the parity tolerance; it does **not** show an improvement in combat quality or enemy decision-making over the existing AI.
- Matched QA package sizes: baseline **179,193,773 bytes (170.892 MiB)**; LimboAI **185,692,662 bytes (177.090 MiB)**; measured incremental cost **6,498,889 bytes (6.198 MiB)**. Both packages contain LimboAI native runtime libraries for ARM64 and x86_64; only the x86_64 emulator runtime was exercised in this workflow. ARM64 runtime loading remains unverified.
- Android baseline and LimboAI screenshots are included in artifact [15466569907 — Divslayer-LimboAI-Real-Enemy-Matched-Android-QA](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46609013834). These are temporary debug-signed QA APKs, not release packages.
- The logs contain non-fatal Godot shutdown warnings (12 ObjectDB instances in the baseline process and 8 in the LimboAI process) and a warning that the nested `experiments/limboai/project.godot` is ignored as another project. These did not fail the run, but should be cleaned up or explained before promoting the experiment.

**Decision:** LimboAI now has evidence of Godot 4.7.2 import, a real in-game ordinary-enemy behavior tree tick, x86_64 Android runtime loading, and a measured APK-size delta. However, the current tree simply reproduces the existing approach-player behavior; the movement is effectively identical. Keep LimboAI **out of the production project** until a behavior-tree scenario demonstrates a measurable decision/maintenance benefit over `scripts/enemy.gd`, ARM64 runtime is exercised, shutdown warnings are investigated, and representative combat/performance tests pass. Do not replace bespoke boss phase/state-machine logic.

## Updated current decision

- **MCP:** acceptable for restricted CI play probes only, with the five-tool player gateway and disposable-copy boundary.
- **LimboAI:** successful focused integration and Android x86_64 pilot, but no demonstrated gameplay advantage yet; keep isolated.
- **Beehave:** retain as a script-only fallback comparison if LimboAI's native/runtime cost is not justified.
- **Production:** no third-party dependency or art asset was promoted to the production project by these experiments. PRs remain drafts and unmerged; PR #58 stays open and unmerged.


## First live vision-model Forest smoke attempt — blocked by API credit balance (2026-12-01)

A one-shot, isolated workflow was started from branch `experiment/vision-agent-forest-smoke-20261201` to test Warrior in Forest with `gpt-4o-mini` and an eight-turn maximum: [workflow run #46611394023](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46611394023).

**Verified setup**
- The `OPENAI` repository secret preflight passed. The secret value was not printed.
- The visual-agent JavaScript syntax, policy/safety tests, and pinned MCP SDK module-resolution checks passed.
- Godot 4.7.2 was downloaded and checksum-verified; the full Divslayer project imported in a disposable copy.
- The MCP editor bridge connected, the restricted five-tool player gateway started, and a first in-game screenshot was captured.
- The screenshot shows the Forest gameplay scene, HUD/minimap and mobile control UI. The game launched beyond the editor/splash stage.
- The import/editor log checks found no GDScript script error, parse error or failed GDExtension load. Headless-runner environment warnings remain (audio fallback, virtual-display/GPU/Vulkan warnings, and the nested `experiments/limboai/project.godot` notice); they did not prevent the Forest scene from rendering.

**Blocking result**
- The very first vision-model request returned `HTTP 429: You have no credits remaining`.
- The structured report `visual-agent-report.json` records `status: "failed"`, `turns: []`, one initial screenshot, and the 429 error. Therefore **zero agent decisions and zero player actions were completed**; do not describe this as an autonomous Forest playthrough.
- The evidence artifact is [Divslayer-visual-agent-warrior-forest, artifact 15469390634](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46611394023). It contains the initial screenshot, structured report and import/editor logs; retention expires 2026-12-15 08:56:36 UTC.
- No API secret value was exposed in the logs. The workflow used an isolated copy and read-only repository permissions; production source, `main`, and Android signing material were not changed.

**Next gate:** add API credits to the account that owns the configured `OPENAI` key (or configure a funded OpenAI-compatible vision endpoint/secret), then rerun the same bounded Forest smoke. Do not retry in a loop while the account has no remaining credits.
