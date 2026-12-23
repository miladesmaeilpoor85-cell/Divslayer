# Scene architecture — Godot 2D
The current Android game keeps one persistent `Main`, hero, HUD, and global save/quest services. A map transition now instantiates a distinct **live PackedScene** from `scenes/maps/`, rather than creating an interchangeable `World.new()` for every play area. This is a staged migration: map scene identity, painted ground and the default entry marker are authored per scene; existing maps are not rebuilt or replaced with a different story.

## Main menu scene

`scenes/title_menu.tscn` is loaded by the normal Main startup and returning to title. It owns the decorative Village scene instance, camera, CanvasLayer and menu. Starting/continuing disposes the title scene, retains no extra hero, and uses the existing persistent Main/HUD/save services. The menu lifecycle and independent scene tests run in isolated profiles.

## Playable scenes
| Role | Scene file stem (under scenes/maps/) |
|---|---|
| Town / hub | village |
| Urban side adventure | zabol_caravanserai |
| Story regions and encounters | forest, camp, peaks, shadowfen, sanctum, frostvale, emberforge, damavand, alborz, alborz_eyrie |
| Main story dungeons | dungeon, wyrmhollow, zahhakcave |
| Optional exploration / local puzzle | forest_glen, shrine_glen_storehouse, shrine_crypt_lightgallery |
| Independent challenge | trial |
| Seven original puzzle shrines | shrine_shadows, shrine_embers, shrine_weight, shrine_fuse, shrine_tides, shrine_light, shrine_echoes |

Each of these 26 files contains a real World node, `Ground` texture and `EntryFeet` marker. The registry `scripts/world_scene_registry.gd` maps each unchanged save ID to exactly one path. Only the requested scene is loaded on demand, so the project does not preload every area's ground texture on startup.

## What stays data-driven
Walls, exits, scripted encounters, hazards, art props, quests and puzzle pieces continue to be built from each scene's explicit `scene_data_path` (the established `data/Maps/<id>.json`), together with existing quest data and shared systems. This avoids two conflicting copies of the collision and progression rules. The scene's authored `Ground` and `EntryFeet` are used directly; they are not discarded and replaced by placeholder nodes.

Different quests or chapter steps that occupy the **same physical location** still run as distinct states in that location's scene, not duplicate copies of a village or dungeon. This preserves saves, puzzles and the story. Main/side levels that have their own physical area already instantiate their own map scenes. If a future mission needs an independent playable space, give it a new map ID and scene; if its geography is shared, use a stage-specific controller/component rather than duplicating the map. Further editor-oriented authoring (wall/prop layers or independent quest-stage controllers) is a separate migration, not claimed complete here.

## Maintenance contract
For a new map, create its JSON, ground and scene; add the stable ID/path to the scene registry and its exits to `data/world_graph.json`; add bilingual title if needed and register any new assets. Keep scene ground/scale and default entry marker consistent with the JSON until those fields are deliberately migrated to one source. Do not rename a shipped map ID: saved `map`, quest IDs, exit targets and return feet rely on it. Run the existing `tests/mapintegritytest.gd`; it verifies all registered live map scene identities, ground texture/scale, arrival markers, exit bounds and one persistent hero. An unregistered live exit is rejected before disposal of the active map; an invalid obsolete save location can recover to Zabol without replacing its quest progression.
