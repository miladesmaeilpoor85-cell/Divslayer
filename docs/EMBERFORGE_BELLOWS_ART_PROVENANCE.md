# Emberforge Three Bellows floor art

New original, hand-authored SVG for Divslayer: `assets/art/Maps/emberforge-bellows-floor.svg` (360×185 world units, SHA-256 `451db61a31b460d6e82eaa5322ee480dae79a252be3c64b112ee78e33ecdeabf`). No external media or paid generation. Project asset license applies, with existing Emberforge tiles and scenery retained under their existing separate provenance.

The texture is recessed copper conduit and three low floor plates, centered on station feet A (480,800), B (620,800), C (760,800) and the separate command console (660,690); sprite at (440,670), native size, z-index -8. It adds no physics, no arrows or heat status independent of the runtime, and no new collision. The actual live controller and localized scene marker interactions own heat status, numeric values and direction. Existing boss, wall, lava, pickup and exit coordinates remain unchanged. Lowest drawn pipe pixels are below the floor plates and above the original southern lava at y=860.

Imported vector rendering and physical-device readability are separate checks; the project's native tests exercise mechanics without implying actual Android visual performance.
