# Alborz and Gale Warden visual integration — updated 2026-12-02

## Scope

This integration carries the Alborz chapter-specific environment and runtime support for the High Eyrie encounter.

Included:
- Dedicated Alborz Pass and High Eyrie ground illustrations, with an additional hand-authored layer of geological strata, scree and wind-scoured snow detail.
- Alborz-specific cairn, scree boulder, shelter wall, streamer pole and Eyrie spire props.
- A dedicated three-direction Alborz Scout sprite atlas.
- A four-pose Gale Warden atlas: idle/spread, anticipation/upstroke, downstroke and recovery/fold.
- Manifest, map-object, loader, boss-animation and regression-test support for these assets.

The Alborz Scout dialogue portrait deliberately uses a crop from the Scout's own idle sprite. The separate square portrait draft was not connected to runtime or referenced by tests, so its SVG and four Base64 payload parts have been removed rather than shipped as dead assets.

The existing map JSON remains authoritative for walls, exits, wind zones, shelters, hazards, NPC positions and boss spawns. Ground illustrations and their decorative details are visual only; they do not create collision geometry.

## Visual refinement and constraints

- The Alborz Pass received additional bedrock strata, fractures, scree clusters and snow shelves around the perimeter. The main trail remains visually readable.
- High Eyrie's perimeter gained rock and snow detail. The center arena and the entry lane are intentionally kept open for boss telegraphs and player movement.
- These are visual-only SVG edits; map dimensions, exits, collision data and walkable geometry were not changed.
- The Gale Warden's four supplied WebP frames remain a **2×** atlas (148×156 pixels per 74×78 logical frame). The SVG fallback is authored at **3×** density. The WebP frames were not artificially enlarged: interpolation would increase file dimensions without restoring source detail. A genuine 3× source atlas and final style convergence with the painterly enemy roster are still required for final art approval.

## Runtime and test contract

- The Alborz Scout is registered as a dedicated NPC look, not Hesk.
- The Scout's dialogue face is cropped from its own idle sprite; there is no separate portrait asset in the runtime.
- The Warden keeps four distinct authored poses and its attack sequence transitions through anticipation, downstroke and recovery before returning to idle.
- Dedicated ground and prop assets must load through Godot's normal resource path and be included in Android packaging.
- Chapter IV and portrait regression tests check the map art, Scout sprite/fallback, Warden frame count and animation transitions.

## Rights and release status

All remaining Alborz-specific art and user-supplied Warden payload records remain **UNVERIFIED**. The four Warden WebP parts derive from a user-supplied image whose original creator and source terms were not supplied in the repository evidence. The SVGs are project-authored vector artwork, but provider terms and commercial-use status still require owner-side review.

Do not change any record to VERIFIED without evidence tied to the exact file: creator/provider, source, date, applicable terms/license and a private proof reference. Removing the unused Scout portrait files does not clear the rights status of any remaining asset.

## Acceptance status

- Godot 4.7.2 headless tests, Android QA export/signature/package checks, Creative Tools smoke tests and Multi-tool validation passed on the previously reviewed commit `d6480cb2ff2f2a1ae274c50636b22081303257f5`.
- The user subsequently downloaded, installed and launched that exact QA APK on a physical Android phone and reported no issue.
- The updated SVG and cleanup changes still require a fresh exact-head CI run.
- Physical-device confirmation of Alborz Pass and High Eyrie gameplay, at-size map detail, Scout dialogue readability and Warden telegraph readability remains outstanding.
- The rights evidence review remains outstanding; commercial release is not cleared by CI or by a successful APK launch.

**Superseded asset notice (2026-12-23):** The historical user-supplied atlas described above was replaced in both SVG and four base64 payloads by fresh original project artwork. See [ALBORZ_GALE_WARDEN_ART_REPLACEMENT_2026-12-23.md](ALBORZ_GALE_WARDEN_ART_REPLACEMENT_2026-12-23.md) for the current exact assets and provenance. The older assets are not shipped.
