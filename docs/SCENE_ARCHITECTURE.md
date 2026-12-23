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

Different quests or chapter steps that occupy the **same physical location** still share its map scene, rather than duplicate copies of a village or dungeon; their stage components can load independently. Main/side levels that have their own physical area instantiate their own map scenes. If a future mission needs an independent playable space, give it a new map ID and scene; if its geography is shared, use a stage-specific controller/component rather than duplicating the map.

## Data-defined mission stage scenes (phase 2)

All 16 live interaction points in data/quest_points.json have separately authored PackedScenes in scenes/stages/:

| Folder | Logical stage(s) | Actual scene resources |
|---|---|---|
| q1_forest_clues/ | Q1 forest investigation, two of three clues | forest_wagon, forest_banner, forest_stone |
| q1_crypt_inscription/ | Q1 inscription before Arzhang | crypt_inscription |
| hom_wolf_trail/ | tracks and shelter-bank side stages | hom_tracks_old, hom_tracks_fresh, hom_bank_cairn |
| deep_grove/ | optional fork, route choice and refuge | glen_fork, glen_north, glen_south, glen_refuge |
| caravan_fund/ | optional perspectives, decision and settlement | caravan_merchant, caravan_porter, caravan_steward, caravan_provisions, caravan_contract |

Each point scene owns its actual authored position, stable map/point identifier, logical stage grouping, marker glyph node, bilingual label affordance and TalkHint. Runtime QuestStageSceneRegistry loads the individual scene when the existing availability rule first becomes true; it rejects mismatched IDs, positions, types or groupings instead of creating an anonymous marker. QuestStagePoint supplies the existing glyph drawing, label font/style, talk cue and shadow. World attaches each scene directly to its shared YSort so character depth, contextual Talk, and mobile clue label avoidance remain unchanged. After a step advances the current scene can remain hidden and outside the NPC interaction group until the map is disposed; no map reload or duplicate player occurs. Existing Game/Ch2 state and JSON remain the sole authority for conditions, branching, rewards, dialogue text and saves.

These are sixteen independently instantiated **mission-point components**, not sixteen complete standalone missions. The data-defined interaction layer is migrated; the remaining bespoke encounter controllers and non-point NPC conversations are not yet standalone stage scenes:

| Future controller migration | Existing code / scope |
|---|---|
| Main chapter 1 | Zal acceptance/return and rewards, crypt combat encounter and remaining Zal hunts in game.gd, main.gd, boss.gd |
| Rostam optional tutorial | Training-yard props, strike/heavy/roll/block/spell drills in training.gd, tutorial.gd |
| Chapter 2 and Hom follow-ups | Sorush, three Wyrm Key shard routes, rimeglass vault, Wyrm encounter, frost-heart and journal page finish/rewards in chapter2.gd, vault.gd |
| Jamshid / Thornwood side chains | Core, Anvil Ward and Ignarok forge chain in Game/Main; toll, parley and rewards in toll.gd and Game/Main |
| Chapter 3 | Damavand jewels, three timed temple altars, Qaren’s guard quest, Kavian's banner and Zahhak binding in chapter3.gd, altars.gd |
| Chapter 4 | Alborz guard rescue, scout report, optional Gale Warden in chapter4.gd and encounter/map systems |
| Independent challenge / puzzle controllers | Seven canonical shrines plus the two optional halls; Trials, Boss Rush and bounty contracts (shrine.gd, trial.gd, rush.gd, Game/Main). Their physical rooms are separate map scenes already; internal controller phases remain scripted. |

Future migrations should extract the actual controller node, authored world pieces and activation contract into reusable stage scenes, not create unused marker resources for every dialogue line. Keep stable progression IDs and save shape, and retain real runtime regression coverage before retiring the old builder.

## Maintenance contract
For a new map, create its JSON, ground and scene; add the stable ID/path to the scene registry and its exits to `data/world_graph.json`; add bilingual title if needed and register any new assets. Keep scene ground/scale and default entry marker consistent with the JSON until those fields are deliberately migrated to one source. Do not rename a shipped map ID: saved `map`, quest IDs, exit targets and return feet rely on it. Run the existing `tests/mapintegritytest.gd`; it verifies all registered live map scene identities, ground texture/scale, arrival markers, exit bounds and one persistent hero. An unregistered live exit is rejected before disposal of the active map; an invalid obsolete save location can recover to Zabol without replacing its quest progression.

For a new data-defined mission point, author its stage PackedScene and register map/point path and logical stage grouping in scripts/quest_stage_scene_registry.gd; keep coordinate and point identity synchronized with data/quest_points.json until a deliberate single-source migration. tests/quest_stage_scene_test.gd runs in the standard suite and checks both registry/data directions, actual resource identities and scene positions, conditional activation, localization, no duplicate points and the unchanged single player/map across shared-location stage changes.
