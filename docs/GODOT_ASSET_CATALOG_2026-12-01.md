# Godot Asset & Tool Catalogue — 1 December 2026

This is a dated screening record for Divslayer (Godot 4.7.2, 2D top-down fantasy action RPG). It covers tools and free art sources found through GitHub, the Godot Asset Library, the Godot Asset Store, and creator websites.

**Decision rule:** stars and forks help discover projects; they do not prove code quality, security, compatibility, licensing, or artistic fit. Each candidate is checked for its own README, release/activity, open issues, tests, license, target platform and integration cost. A code license never automatically licenses the art/audio distributed with a project.

## Executive decisions

| Candidate | Snapshot checked 2026-12-01 | License / health | Fit for Divslayer | Decision |
|---|---|---|---|---|
| [Pixelorama](https://github.com/Orama-Interactive/Pixelorama) | v1.2.4 released 2026-11-03; 11,251 stars; 622 forks; 84 open issues; last push 2026-11-29 | MIT application code; active project; timeline, onion skin, frame tags and spritesheet/video export | Useful external authoring tool for genuine Mage/Paladin animation atlases; not a runtime dependency | **Recommended as an optional art-authoring workflow**, not as a game addon. Test the exported PNG through our importer. |
| [Sprite Atlas Importer](https://github.com/spritesheetbuilder/sprite-atlas-importer) / [Asset Library entry 5487](https://godotengine.org/asset-library/asset/5487) | 0 stars / 0 forks; 5 commits; no GitHub releases; Asset Library page reports Godot 4.7.2 test: 91 assertions, 0 failures | MIT; small codebase and test suite | Imports Phaser/TexturePacker JSON, Unity `.frames.json`, and Sparrow XML into SpriteFrames | **Do not add to production.** It overlaps our more specialized hero attack atlas importer. Keep as a format-bridge option if a future licensed source arrives in one of those formats. |
| [Sprite Sheet Builder Importer](https://github.com/xyh2005-qq/sprite-sheet-builder-godot-importer) / [Asset Library entry 5486](https://godotengine.org/asset-library/asset/5486) | 1 star / 0 forks; 1 commit; no GitHub release; last push 2026-09-26 | MIT; Godot 4.4+ according to README; no third-party runtime dependency; JSON/XML smoke tests | Imports Sprite Sheet Builder JSON and Sparrow XML; rejects rotated/trimmed JSON frames | **Do not add to production.** Same reason: redundant for current Divslayer workflow. |
| [LimboAI](https://github.com/limbonaut/limboai) | v1.8.1; 3,156 stars / 161 forks; 58 open issues; last push 2026-11-29 | MIT-style license; C++ GDExtension/module; upstream unit tests and Android build workflow | Behavior Trees + hierarchical state machines for enemy AI; more capability than current custom system needs | **Keep only as isolated prototype**. Android emulator test passes; no production dependency until one ordinary enemy shows a measurable benefit. |
| [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | v4.2.0; 4,013 stars / 293 forks; 2 open issues; last push 2026-11-29 | MIT; GDScript; current experiment has 22 sandbox + 38 full-game adapter/UI assertions | Branching dialogue, conditions, localization and story choices | **Continue isolated PR #76 test only**. Do not replace the production dialogue runtime until quest/save/load/touch parity and resource cleanup pass. |
| [Better Terrain](https://github.com/Portponky/better-terrain) | 752 stars / 44 forks; 29 open issues; last push 2026-02-09 | Unlicense; active repository, no current GitHub release found in this check | Godot 4 terrain authoring for TileMap/TileSet workflows | **Not a drop-in fit.** Divslayer terrain uses JSON maps, custom ShaderMaterial, splat maps and tiled painted textures. Migration cost exceeds the likely benefit. |
| [Terrain Autotiler](https://github.com/dandeliondino/terrain-autotiler) | 68 stars / 5 forks; 0 open issues; archived; last push 2024-04-13; v0.3.0 from 2023-09-14 | MIT, but archived/stale | Terrain tile-matching algorithm | **Reject for new integration**: archived and inactive. |
| [Autotiler](https://github.com/itsjavi/autotiler) | 90 stars / 10 forks; 3 open issues; last push 2026-09-26 | MIT; desktop/web generator | Creates 47-tile blob autotile sheets with Godot export | **Optional content-authoring tool only**. It does not improve the existing runtime terrain renderer directly. |
| [GdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) | v6.2.3; 1,322 stars / 83 forks; 36 open issues; last push 2026-11-23 | MIT; substantial test framework | Unit/scene tests and mocking | **Defer**: published v6.2.x compatibility lists Godot up to 4.7.1, not our 4.7.2 target. The current custom test suite is already broad. |
| [Godot MCP](https://github.com/satelliteoflove/godot-mcp) | v4.3.0; 193 stars / 25 forks; source pinned at `d25dfbb1684e890c4f24ec8e761126aa1e907c3d` | MIT; Godot 4.5+ / Node 20+ | Restricted editor/runtime bridge for test agents | **Keep development-only in disposable project copies**, behind the existing narrow player proxy. Never expose unrestricted upstream editor/file/code-execution tools to the model. |

## Free asset sources

### 1. Vinish.Dev — unified 2D packs

Source: [Vinish.Dev Free 2D Game Assets](https://vinish.dev/free-2d-game-assets).

- The catalogue advertises about 3,095 assets across 175 packs, with PNG, JSON and prebuilt Godot `.tres` resources.
- The creator states CC BY 4.0 and requires visible credit in-game and in store descriptions. Keep the creator's current terms and a copy/snapshot of the exact source page with every adopted pack.
- Town NPC pack: eight NPCs, 272×352 sprite sheets, idle/walk/wave/talk clips. The characters are 3D-rendered/high-resolution and cleanly lit rather than the painted, mythic Iranian-fantasy style used by Divslayer.
- Snowy Peaks background: five 1920×1080 parallax layers. This is a side-scroller background composition, not a ready-made top-down map tile set.
- **Decision:** no direct import at this stage. Could be useful for secondary prototype NPCs or a background test, but only after native-scale visual comparison and a credit/rights row. It is not a solution for the missing Mage/Paladin class animations.

### 2. Tiddybub — CC0 discovery index

Source: [Tiddybub/2d-assets](https://github.com/Tiddybub/2d-assets).

- Repository snapshot: 36 stars / 15 forks and 26 commits at the time checked.
- The repository indexes around 1,101 2D game-asset packs and includes a `SOURCE.md` per pack; categories include fantasy, terrain, effects and characters.
- Treat it as a **discovery index**, not as one blanket license for every upstream file. Open the pack's own `SOURCE.md`, source page and original terms. Record the exact provider, author, license and download version before import.
- **Decision:** useful for finding candidate CC0 props/effects/tiles, but no pack has been selected or copied into Divslayer yet.

### 3. Kenney

Source: [Kenney assets](https://kenney.nl/assets).

- Many Kenney packs are CC0 and suitable for commercial use; confirm the license on the exact pack page rather than assuming every item from every site is identical.
- The visual language is often bright, flat, cartoon or pixel-oriented. It is useful for prototypes, icons, simple props and UI placeholders, but it does not automatically match Divslayer's painterly, Iranian-inspired fantasy art direction.
- **Decision:** source for prototypes or low-salience utility elements only, after exact pack/license review. Do not replace distinctive hero, NPC or boss art with generic packs.

### 4. itch.io asset catalogue

Source: [itch.io game assets](https://itch.io/game-assets).

- Free and CC0 filters can narrow discovery, but “free” describes price, not necessarily a reuse license.
- Search results include 1-bit/16×16 pixel art, platformer tiles and unrelated tower-defense packs. These are not automatically compatible with Divslayer's camera, sprite scale or art direction.
- **Decision:** use only for discovery. Evaluate each product page, source archive, license, creator attribution terms, source resolution and commercial-use permission independently.

### 5. OpenGameArt, ambientCG and Freesound

- [OpenGameArt](https://opengameart.org/) has mixed licenses, including CC0, CC-BY and non-commercial/restricted assets. Inspect each individual asset page; never infer the license from the site as a whole.
- [ambientCG](https://ambientcg.com/) offers CC0 PBR materials, primarily useful for 3D workflows or custom material baking. It is not a ready-made 2D sprite source.
- [Freesound](https://freesound.org/) has per-recording licenses. Avoid CC-BY-NC content for a game that may be commercial; retain creator, source URL, license and attribution for every adopted recording.
- **Decision:** no external audio or texture files have been adopted as a result of this audit.

## Why the existing Divslayer importer stays

Current project code already contains a domain-specific importer and test suite:

- `tools/import_animation_atlas.py` accepts a strict 4-column × 3-row attack atlas: directions `down/up/side`; poses `anticipation/windup/contact/recovery`.
- It removes only the intended chroma background, preserves enclosed same-color details by default, uses premultiplied-alpha resizing, applies a common scale, aligns the feet, writes individual transparent PNGs plus a packed review atlas and provenance JSON.
- It detects duplicate frames, flags low motion, checks crop-edge margins and refuses invalid grids or output paths.
- `tools/test_import_animation_atlas.py` covers the grid, alpha, footline, chroma handling, duplicate detection, edge margins and unsafe paths.
- `docs/ANIMATION_ATLAS_IMPORT.md` requires native-resolution and Android-scale visual review. The importer does not invent poses and does not auto-register files in `data/art_manifest.json`.

A generic atlas importer may save work for a new external metadata format, but it cannot replace these gameplay-specific checks.

## Divslayer terrain compatibility

Current `scripts/fx/terrain.gd` and `scripts/world.gd` construct terrain from `data/terrain.json`, a per-map splat texture, shared painted ground textures and a custom shader. Plugins built around TileMap/TileSet autotiling would require a map/terrain migration. Do not add a TileMap terrain plugin simply because it has high stars.

## Asset rights and promotion checklist

Before a file is copied into the game:

1. Record the exact source URL, creator/provider, asset title, original filename, version/download date, license and attribution text.
2. Confirm commercial use, derivative/adaptation permissions, redistribution in a packaged game and any share-alike or attribution requirements.
3. Save a private evidence reference and add one matching row to `docs/ASSET_RIGHTS_REGISTER.csv`.
4. Keep rights state `UNVERIFIED` until the evidence is checked. A site-wide CC0 claim, “free download” label, GitHub MIT badge or high star count is not sufficient proof for an individual art/audio file.
5. Check native resolution, visual consistency, alpha margins, animation frames, footlines, readability and Android performance.
6. Run asset audit, import tests, the four Godot CI shards, Android APK/emulator checks and a physical-device check where relevant.

## Explicit non-adoptions in this review

No third-party art pack, sound, font, terrain plugin or animation plugin was copied into the production project. No third-party addon was enabled in production `project.godot`. That is deliberate: the current candidates either duplicate our existing pipeline, mismatch the art direction, require a terrain architecture migration, or lack an individual asset proof suitable for commercial release.

The only accepted outcomes are the documented isolated development-tool experiments (Godot MCP, LimboAI and Dialogue Manager). They are not production Android dependencies and should remain separate until their own promotion gates pass.
