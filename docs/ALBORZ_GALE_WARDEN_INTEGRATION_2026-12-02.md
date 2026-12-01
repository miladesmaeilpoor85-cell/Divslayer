# Alborz and Gale Warden visual integration — 2026-12-02

## Scope

This integration branch builds on the current terrain/world-depth revision and carries only the Alborz chapter-specific art and runtime support needed for the High Eyrie encounter.

Included:
- Dedicated Alborz Pass and High Eyrie ground illustrations.
- Alborz-specific cairn, scree boulder, shelter wall, streamer pole, and Eyrie spire props.
- A dedicated three-direction Alborz Scout sprite atlas and dialogue portrait.
- A four-pose Gale Warden atlas: idle/spread, anticipation/upstroke, downstroke, and recovery/fold.
- Manifest, map-object, loader, dialogue, boss animation, and regression-test support for these assets.

The existing map JSON remains authoritative for walls, exits, wind zones, shelters, hazards, NPC positions, and boss spawns. Ground illustrations are visual only; they do not create collision geometry.

## Deliberate exclusions

This branch does not copy PR #66 wholesale. It excludes that branch's separate Zabol and Whispering Forest tiled-terrain experiment, duplicate editor/CI pipeline changes, and unrelated portrait behavior. The current terrain/world-depth implementation remains the source of truth for Zabol, Whispering Forest, and Ashen Peaks.

The Scout portrait and the Gale Warden atlas remain separate art assets. The Warden's SVG is kept as a fallback; the runtime prefers the four-part lossless WebP atlas.

## Runtime and test contract

- The Alborz Scout is registered as a dedicated NPC look, not Hesk.
- The Gale Warden uses four distinct authored poses at the declared 2× source density.
- The attack animation transitions through anticipation, downstroke, and recovery before returning to idle.
- Dedicated ground and prop assets must load through Godot's normal resource path and be included in Android packaging.
- Chapter IV and portrait regression tests check the map art, Scout sprite/portrait, Warden frame count and animation transitions.

Automated CI is necessary but does not replace inspection on a physical Android device at the smallest intended display scale.

## Rights and release status

All 18 newly added or specifically registered Alborz asset records are kept **UNVERIFIED**. The Warden and Scout WebP parts derive from user-supplied image sources whose original creator/provider terms were not provided in the repository evidence. The SVG assets were authored as project artwork, but applicable provider terms and commercial-use status still require owner review.

Do not change any record to VERIFIED without evidence tied to the exact file: creator/provider, source, date, applicable terms/license, and a private proof reference.

## Acceptance still required

1. Godot 4.7.2 headless test shards and asset-integrity checks on this exact branch head.
2. Android QA export, install, and runtime checks for the dedicated Scout and Warden paths.
3. Visual review at native atlas size and actual handset scale, including readability of Scout portrait versus the game's existing painterly dialogue portraits.
4. Owner-side rights review for every Alborz image and Base64 payload.
5. Physical-device confirmation of the Alborz pass and High Eyrie, including path readability and collision alignment.

This is an integration candidate for review, not final art approval or a commercial release clearance.
