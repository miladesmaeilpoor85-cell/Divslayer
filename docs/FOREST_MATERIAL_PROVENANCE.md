# Whispering Forest material art provenance

Candidate only, base main 883492246f1148ff855c40c7a5600fc79f0f7b30. Verified 2026-12-23 from official provider pages and API. All source textures are free CC0-1.0, including commercial use and redistribution; provider license: https://polyhaven.com/license. Project-authored arrangement remains under the existing Divslayer asset license; no claim to ownership of third-party originals.

## Exact sources (1K diffuse JPG)

- leafy_grass: Charlotte Baglioni; https://polyhaven.com/a/leafy_grass
  - URL: https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/leafy_grass/leafy_grass_diff_1k.jpg
  - 1195394 bytes; MD5 0dbc071e91d6905edfcfbe8eb785a1ab; SHA-256 cfa40bc9d9417d1852db8753a8d5917f110c40101179f63543c382e39bc05e4a

- forest_floor: eye-candy.xyz; https://polyhaven.com/a/forest_floor
  - URL: https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/forest_floor/forest_floor_diff_1k.jpg
  - 1329853 bytes; MD5 d67f308e4b8be6a65989e8dc76ec40fe; SHA-256 f12e5adea1741f9eb7a528bfc621f8267885b9530b74c3a8afdb823899bdbf0b

- forest_leaves_02: Rob Tuytel; https://polyhaven.com/a/forest_leaves_02
  - URL: https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/forest_leaves_02/forest_leaves_02_diffuse_1k.jpg
  - 437891 bytes; MD5 13e9bfac07cb72ca143e153cc2f589a8; SHA-256 2bac85cdc76927fa7dc311037bbbc4dfa2633ea56eb0a24c9cabe163a68c9aa5

- grass_path_2: Rob Tuytel; https://polyhaven.com/a/grass_path_2
  - URL: https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/grass_path_2/grass_path_2_diff_1k.jpg
  - 716010 bytes; MD5 48cebe95af233211c9469a9bfe2f42f2; SHA-256 7f30b163739435c11f500f3818c7bb4922bab5f2734cc9ba6dd36817f0c9a8ab

## Derivation

The exact width-43, width-43 and width-34 trail geometry is extracted from existing authored forest_ground.svg. Its new material raster uses diffuse tiles blended and graded for top-down 2D play: grassy ground, moss at authored tree coordinates, leaf-packed trail shoulders, worn path. Broad shade and soft path edges replace disconnected vector motifs; no raw SVG artwork is baked into the new material apart from its path geometry. Existing objects, walls, quest points and spawn locations are untouched. Only the derived raster is shipped; source JPGs are not added to game payload. The original SVG remains tracked as the authoring reference and fallback.

Derivative: 901334 bytes, SHA-256 35096b139ac1228f82f0c9bc6a59b07ef6b636745941c20fd23b80ffc14deb95, WebP 2200x1700, forest logical size 1100x850 at groundScale 2. CPU composite inspected, not a native Android screenshot.

Deep Grove forest_glen_ground.webp reuses the same four original texture files; independently authored North, South and return path/ridge masks. Output 2000x1450 RGB, 737912 bytes, SHA256 883bd3b7fef741262b9f7cf995d2c9beb65632ec3db2ee8e9fc2540a37f41cb6; no new external source.

Witness-cover overlay `glen-witness-grass.webp`: lossless RGB 98×72, 9334 bytes, SHA256 7306dd94ee82d0e98de262f2559f12f5d20df144927941336c55ae47c4a6bf02. Derived exclusively from decoded coordinates (990,232)-(1088,304) of the existing Deep Grove WebP by a local green tint, feathered inside its boundary; outside pixels remain unchanged. Exact art aligns to real grass rectangle, under 4 reused g_fern sprites; strongbox pickup uses the existing verified `assets/art/Items/strongbox.png`. No new provider or external content. Offline composited comparison only, not a native Android capture.
