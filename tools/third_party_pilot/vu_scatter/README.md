# Vu Scatter 2D Lite — isolated editor pilot

This is a **disposable evaluation project**, not a game dependency and not part of the production project.

## Upstream source pinned for this pilot
- Repository: https://github.com/Trixt33r/vu-scatter-2d-lite
- Commit: `9cce95f74d7b1eee13a6ecf19df7f918c5c90a71`
- Add-on license: MIT (upstream `addons/vu_scatter_2d/LICENSE.txt`)
- Upstream README claims support for Godot 4.4–4.7. This pilot independently checks Godot 4.7.2 only.
- Upstream reports demo props as CC0. This pilot does not use or import those demo props.

## What the pilot checks
1. Download the pinned upstream add-on into this temporary test project in CI.
2. Replace only the add-on's editor icon with a tiny locally authored pilot icon. The upstream icon contains a C2PA manifest identifying a different AI vendor; the pilot does not need that file.
3. Start Godot 4.7.2 headless in editor mode with the add-on enabled. This catches parse/import/editor-plugin startup errors.
4. Instantiate `ScatterLayer2D`, build one texture-based prop using the upstream `Placer`, and verify node type, position, source metadata, layer enumeration, and the sampler's spacing contract.
5. Keep the whole project under this directory. The root Divslayer project, release APK, map JSON, collisions, NPCs, spawns, and assets are not modified.

## Why this is isolated
Divslayer creates its maps from JSON at runtime and puts visual objects under its own Y-sort layer. Vu Scatter paints ordinary nodes into editor scenes; it does not directly author Divslayer's map JSON. Therefore, its result would need a separate approved decoration scene or a deterministic JSON export bridge before it could be useful to the game.

## Strict JSON export prototype

A small standalone helper in `tests/divslayer_decoration_exporter.gd` converts painted `Sprite2D` children into a limited `objects` payload compatible with the shape of Divslayer map-object records.

It accepts only:
- A source path explicitly present in an allowlist that maps to a `g_*` map-object sprite ID and one of `tree`, `pine`, `bush`, or `rock`; the sprite ID must also exist in the real Divslayer `map_object_sprites.json` snapshot.
- A texture-backed `Sprite2D` whose texture resource path matches the recorded `vu_scatter` source metadata.
- Unit scale, zero rotation, no flips, and coordinates inside the declared map dimensions.

The output includes only decorative object fields: `sprite`, `x`, `y`, `sort`, `kind`, `isWall=false`, `animated=false`, and `smoke=null`. It never writes to the production map files. Unsupported transforms and unlisted source paths are rejected rather than approximated. Walls, exits, NPCs, spawns, pickups, hazards and interactive objects are outside this export surface.

The headless test loads the current Divslayer base-map metadata snapshot, verifies that `g_oak` has the dimensions and pivot fields consumed by `world.gd`, checks a successful allowlisted record and JSON round-trip, rejects an unknown sprite ID, and rejects a scaled node. The snapshot is pinned to base commit `ecffceaa2fc41873f127a357e2c1fc60656c8dbd`. This still does not validate the actual in-editor brush workflow or a real map's collision/path layout.

## Acceptance boundary
A passing headless test proves that the pinned add-on starts in a Godot 4.7.2 editor process, its placement/sampling helpers behave as expected in the fixture, and the strict decoration-only JSON bridge accepts a simple known prop and rejects an unsupported transform. It does **not** prove interactive brush UX, hand-painted map quality, visual style fit, performance on Android, actual map Y-sort/collision clearance, or whole-map export safety.

No third-party plug-in code is committed here; CI downloads the pinned source transiently. SVG fixture/icon sources are stored as `.svg.template` and materialized only in the temporary CI workspace so they are not classified as game artwork. This folder can be deleted without affecting the game.
