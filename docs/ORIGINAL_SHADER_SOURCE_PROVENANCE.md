# Original project-specific shader replacements — 2026-12-23

These six shader bodies were freshly authored in the authorized Divslayer task from the functional requirements in existing caller scripts, the hero mask-generation documentation, terrain configuration, uniform declarations, and existing tests. No third-party shader code, library, texture, asset download or external hash implementation was incorporated. Existing shader resource paths/uniform names, types/defaults and caller contracts were retained. This records the provenance of the **new** bytes, not a retroactive clearance of superseded shader sources. Rights/license treatment remains with the project rights holder under the project source terms.

Exact base commit 2b0c0e68a9166312443753dce632f1f709c8eeca, tree 4023296896c405953eef475d647d516fb7efd739. Native 4.7.2 import and material tests passed (29 new, 100 prior); dummy renderer cannot verify real fragment pixels, full GPU compilation, perceived visual parity or Android performance. Real WebGL/Android checks remain release gates.

| Path | New SHA-256 | Bytes | Functional contract |
|---|---|---:|---|
| `scripts/fx/hero_look.gdshader` | `a1c9317b5a2d4c0206ffcd33767c3bc2a1152b6f13ca3e6760c3e1caf2b0b980` | 1073 | Source art RGB luminance calibrated by existing mask generator; full R, half G; three-color palette; preserve alpha/modulation. |
| `scripts/fx/terrain.gdshader` | `7ea0e7f2080d03313e0b8d38ca7ceef6e237bbd8ae9e9b96fd5284ddbf2e9a9d` | 3223 | Existing map-space data, RGB masks, noise and texture gains; cheap one sample/layer, full two samples/layer; no new textures. |
| `shaders/alborz_wind_parallax.gdshader` | `91eb0418f1014a27cc98d031f7cee5659fde3e22c8ef81f264a37d595b4e492a` | 1595 | Actual direction, speed, phase alpha/tint; deterministic elementary lane arithmetic; no texture or third-party hash. |
| `shaders/divslayer_combat_sprite.gdshader` | `8c2477f45032ae877f3281fb0a6e4f65eaec08d91ea269265aabf174073ae606` | 3437 | Source-alpha preservation with optional cardinal/diagonal alpha-neighbor compositing; ordinary hit/rage independent; no new uniforms. |
| `shaders/divslayer_dissolve_ember.gdshader` | `6fd1d618c32064e6fd337ae50736718a5213af9121185e9ed052c585526bb424` | 947 | One noise threshold; progress0 exact base, progress1 transparent; bounded edge glow. |
| `shaders/divslayer_foliage_wind.gdshader` | `5bc4c044d2e54c7189e816d41e4c9c9d1ea744fe96f6c6771944b60e04630617` | 537 | Elementary sine sway with quadratic height; base stationary; no fragment modification. |

Compatibility correction (same project-authored shader): the built-in canvas TEXTURE is sampled directly within each of the eight bounded taps, instead of being passed as a sampler function argument. The original authored functional contract, uniforms and outline compositing are preserved. Previous revision SHA-256: `04705e637cf0f877bcd8d1b95bff39fa45a76cc9c75f33b80cc4f611c2813cb1`.
