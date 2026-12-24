# Original Divslayer Pahlavan rig — December 23, 2026

Fresh project-authored procedural replacement for the undocumented `visual3d/hero.scn` mesh, which is deleted from the active game source. No imported model, old vertices, old materials, copied bitmap texture, or external asset was used. Only the existing actor rig's public attachment interfaces (hip/shoulder pivots, overall figure/camera envelope and sword joint) were retained. Native primitives and original color parameters form a stylized teal cuirass with bronze geometric lamellar detailing, red waist sash, gilded cap, dark beard and leather boots. This is fictional Persian-inspired art, not a reconstruction of historical equipment.

## Reproduction

Run from the Godot project root (Godot 4.7.2, Python 3):

```sh
python3 art_source/pahlavan_original/generate_primitives.py
godot --headless --path . --script res://art_source/pahlavan_original/bake_primitives.gd
```

The first command creates the editable native primitive `.tscn` from original numeric parameters; the second reads that scene explicitly and bakes geometry/color/normals into five original ArrayMeshes (one surface per animated limb/torso, one shared vertex-painted material). ResourceSaver formatting/UIDs may vary across Godot versions, so retain the reviewed runtime scene digest below rather than expect byte-identical output from every editor version. Authoring folder is excluded from Godot general scanning and export by `.gdignore` and the release preset `art_source/*`.

- primitive generator SHA256 `ba4421dffef3b4f306711d66eeadee7ea4ce35fc1acc50903017eff553c0d8d6`
- editable primitive scene SHA256 `0d0f535c48fbb2739cb04edc326ce0a6210e77e5ff61116101ff193daeac4ac4`
- offline bake source SHA256 `45c328bbf5ced40114981fbbba45ced569f7afde23e5f7e39b615f381148bed3`
- shipped source `visual3d/pahlavan_original.tscn` SHA256 `dd5230cc287ce537c381fe1897179dfac6fd8c1331137b16dad387786396501b`

Licensing: original project-created asset for Divslayer, `LicenseRef-Divslayer-Assets` under the project rights holder's root LICENSE. No third-party mesh/texture or hidden private commercial proof required for this replacement. The original source and artifact hashes are the provenance evidence. This note does not adjudicate unrelated game content or constitute store approval.

## Native interface and structural budget

`ArmR/L` pivots ±0.31, y1.44 and `LegR/L` pivots ±0.15, y0.89; figure feet y0.02 and head y2.0725. 1.1256×2.0525×0.515 figure bounds fit the existing actor/portrait camera contract. Five MeshInstances / five surfaces / one shared material / 1,767 vertices / 1,824 triangles (old undocumented asset was 5 instances / 23 surfaces / 9 materials / 9,559 vertices / 3,951 triangles). Existing actor's weapon and animation logic unchanged. Headless `pahlavan_original_actor_test.gd` exercises actual walk/attack/dodge, joint poses and restoration, portrait cache, map transition, title cleanup, and non-warrior isolation. Structural counts and headless logic are not measured GPU performance, rendered visual acceptance or phone testing.
