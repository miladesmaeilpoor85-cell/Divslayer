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
| Rostam optional tutorial | The drill controller and actual post become a scene in phase 3 below; shared-map individual drill substeps/acceptance remain in training.gd, tutorial.gd |
| Chapter 2 and Hom follow-ups | Sorush, three Wyrm Key shard routes, Wyrm encounter, frost-heart and journal page finish/rewards in chapter2.gd, vault.gd |
| Jamshid / Thornwood side chains | Core, Anvil Ward and Ignarok forge chain in Game/Main; toll, parley and rewards in toll.gd and Game/Main |
| Chapter 3 | Damavand jewels, Qaren’s guard quest, Kavian's banner and Zahhak binding in chapter3.gd, altars.gd |
| Chapter 4 | Alborz guard rescue, scout report, optional Gale Warden in chapter4.gd and encounter/map systems |
| Independent challenge / puzzle controllers | Seven canonical shrines plus the two optional halls; bounty contracts (shrine.gd, Game/Main); Trial and Boss Rush receive their own controller/variant migrations below. Their physical rooms are separate map scenes already; internal controller phases remain scripted. |

Future migrations should extract the actual controller node, authored world pieces and activation contract into reusable stage scenes, not create unused marker resources for every dialogue line. Keep stable progression IDs and save shape, and retain real runtime regression coverage before retiring the old builder.

## Live mission controller scenes (phase 3)

Four existing shared-map mechanical controllers now instantiate genuine independent PackedScenes under scenes/stages/controllers/ instead of procedural root construction:

| Scene | Runtime owner and authored contents |
|---|---|
| rostam_training.tscn | Training in Zabol; actual strike/dodge post, whose authored feet are read by all drill geometry |
| memory_vault.tscn | Vault in Crystal Sanctum; all five actual rimeglass nodes and painted Memory chest |
| damavand_fire_temple.tscn | Altars on Damavand; three real painted braziers, flame nodes, carved floor rings and sealed treasure chest |
| trial_of_embers.tscn | Trial on the Trial Grounds; active wave controller with authored countdown/rest timing and fallback spawn marker |

World instantiates the appropriate controller at the same setup point as before. Training, vault and altar world pieces are moved from their scene root into the original world/YSort parent so their render depth and interaction behavior stay identical; the controller root remains alive under World. Vault collision rectangles and saved broken-cell IDs, and altar gameplay geometry, still follow the existing map data. Scene/data parity is checked before use in debug builds and by the native regression. Trial's scene configuration is actually read by the wave timer and fallback spawn. Controller lifetime, existing signals, stage/puzzle rules, rewards and save fields are unchanged. The hero remains the same single instance.

The scenes contain the real existing mission components, not empty alternate maps. Drill steps, individual Trial waves, quest accept/turn-in dialogues, and other state transitions inside these controllers still use the established progression state. No additional Scene is required for every generated Trial wave. Remaining future work includes independent controller extraction for Toll/parley, main bosses and remaining chapter quests/NPC conversations; Boss Rush receives its own migration in phase 4 below. The nine shrine rooms already use separate physical scenes and retain their existing puzzle builder; no duplicate shrine kit is introduced in this tranche.

tests/controller_scene_test.gd runs in the isolated standard CI suite and verifies the four live controller identities, exact authored piece adoption, one persistent hero, native post strikes, Trial timing, and release on leaving. Existing gameplay suites still cover the complete drills, Vault, Fire Temple, wave and settlement behavior.

## Boss Rush battle variants (phase 4)

The seven recalled battles now load distinct inherited arena Scenes under scenes/rush_memories/:

| Boss key | Memory scene | Reused physical arena |
|---|---|---|
| boss | boss.tscn | Sunken Crypt |
| boss2 | boss2.tscn | Ashen Peaks |
| matriarch | matriarch.tscn | Shadowfen |
| arbiter | arbiter.tscn | Crystal Sanctum |
| ignarok | ignarok.tscn | Forge of the First Flame |
| glaciertitan | glaciertitan.tscn | Hoarfrost Vale |
| ancientwyrm | ancientwyrm.tscn | Wyrm's Hollow |

Each memory Scene inherits the genuine map scene and owns its actual CanvasModulate cold tint, MemoryArrival hero-entry marker, and MemoryBossFeet boss marker. The registry selects by the active Game.rush map/type and validates both markers against the canonical Rush.ORDER entry and authored enemy spawn. Main's normal Rush transition uses the memory arrival marker; manually positioned engineering test callers keep their requested feet. World creates one initial memory boss from the marker, with no ordinary exit areas, story NPCs, pickups, or story-entry progression. Boss-generated minions remain part of the actual combat mechanics. Normal story visits still create their original world scene and gates.

The persistent controller `scenes/stages/controllers/boss_rush_run.tscn` owns the existing Rush script and WakeFeet return marker, validated against WAKE. ORDER, scaling, clock, resource pouch, settlement, achievement and kept-save behavior remain the same single run implementation; no independent copy of these fields is stored in each arena Scene. The seven-scene registry describes variants, not a second run sequence. The existing native rushtest now verifies every actual memory identity, tint/spawn marker use, one boss/same run/same player, absence of story nodes and NG+ story-state isolation; it retains all prior victory/death/reward checks. It runs in an isolated profile.

## Maintenance contract
For a new map, create its JSON, ground and scene; add the stable ID/path to the scene registry and its exits to `data/world_graph.json`; add bilingual title if needed and register any new assets. Keep scene ground/scale and default entry marker consistent with the JSON until those fields are deliberately migrated to one source. Do not rename a shipped map ID: saved `map`, quest IDs, exit targets and return feet rely on it. Run the existing `tests/mapintegritytest.gd`; it verifies all registered live map scene identities, ground texture/scale, arrival markers, exit bounds and one persistent hero. An unregistered live exit is rejected before disposal of the active map; an invalid obsolete save location can recover to Zabol without replacing its quest progression.

For a new data-defined mission point, author its stage PackedScene and register map/point path and logical stage grouping in scripts/quest_stage_scene_registry.gd; keep coordinate and point identity synchronized with data/quest_points.json until a deliberate single-source migration. tests/quest_stage_scene_test.gd runs in the standard suite and checks both registry/data directions, actual resource identities and scene positions, conditional activation, localization, no duplicate points and the unchanged single player/map across shared-location stage changes.

## Thornwood Toll encounter (phase 5)

The camp loads an independent active controller `scenes/stages/controllers/thornwood_toll.tscn`, containing the existing encounter logic and authored 190-pixel parley radius. Its local noticed/parley/truce state is accessed through World's existing interface; it does not duplicate the persistent Game.toll() record. The controller creates only available stage components, using the independent `scenes/stages/thornwood_toll/strongbox.tscn` and `ledger.tscn` respectively. Each owns its actual painted item, exact feet (251,282 and 900,300) and TalkHint, validated against the camp JSON; both attach to original YSort, preserving contextual Talk and shadow. The strongbox appears only during the active stage; the ledger only while uncollected. Collection, parley choices, stealth/fight outcome, return to Sindokht, currency and reward/save behavior still use the established progression and dialogue paths. No extra player or map reload is created for the individual stages. The extended native tolltest checks actual resource identities, unique live components and the old outcomes. Sindokht's merchant conversation remains shared with the ordinary village shop.

## Phase 6 — story encounters and additional side/puzzle scenes

The story encounter registry loads 12 actual boss actor Scenes from `scenes/encounters/story/`: Arzhang, Ashen Peak King, Matriarch, Toadking, Arbiter, Glacier Titan, Anvilward, Ignarok, Kondrow, Zahhak, Ancient Wyrm and Gale Warden. Existing story gates and defeated flags determine if each actor may spawn; the scene-authored position is used by the live actor. Rush and dev rehearsal retain separate spawning; the captain belongs to Thornwood Toll. When moving a boss scene in the editor, update the corresponding world-graph compass pin and encounter geometry/telegraphs too.

Lost Expedition has three independent page pickup scenes and the actual Hom review scene. These retain original page IDs, pickup and settlement paths, and are not separate duplicate terrains. The nine dungeon puzzle controllers each have a separate PackedScene using authored render layers and piece anchors with JSON/grid parity; see [SHRINE_SCENES.md](SHRINE_SCENES.md).

All stable save/map IDs remain unchanged; ordinary narrative handoffs sharing a location are still governed by the existing chapter state machines. Further migration can move those handoffs into real separately authored interaction/controller scenes without cloning map terrain or global progress.

## Phase 7 — map-authored story handoff actors

All twelve map-authored NPCs now have actual independent, editor-previewable and runtime-instantiated PackedScenes under `scenes/stages/actors/<map>/<id>.tscn`:

| Location | Actors |
|---|---|
| Zabol | Zal, Kavian, Sindokht, Rudabeh, Shade of Jamshid, Rostam, Siavash, Gordafarid |
| Crystal Sanctum | Sorush |
| Hoarfrost Vale | Hom |
| Damavand | Qaren |
| Alborz | Alborz Scout |

Each scene owns the existing full atlas-based directional walk/idle/attack SpriteFrames, exact art/pivot/scale/tint, position, stable NPC identity, nameplate and actual proximity Talk cue plus quest-news marker where applicable. World instantiates the scene through StoryActorRegistry, validates map/id/name/look/feet against JSON, adopts it in shared YSort and retains the existing shared news update, localization and interaction signals. Actor scenes are real live interaction components, not copies of a map or entire mission. Updating an actor's position or art requires keeping the map JSON and art manifest compatible; the native story_actor_scene_test checks both registry/data directions, each frame against the original Sheets builder including atlas region/texture/speed/loop, and actual scene lifecycle/interaction. The existing Main dialogue dispatcher and Game/Chapter state machines remain responsible for acceptance, shared NPC choices, turn-ins, rewards and saved IDs. A dialogue line or transient state transition does not create a duplicate NPC or new map scene.

## Phase 8 — optional caravan cargo relay and permanent Grove waymark

The Caravanserai's independent `scenes/stages/caravan_relay/caravan_relay.tscn` owns the west/east cargo feet and central weighing marker. Its registered `caravan_relay_start.tscn` is a real contextual interaction board available only after the existing fund reward is claimed. The two reusable visual scenes under `scenes/stages/visuals/` own the crate and station symbols; they are non-colliding presentations, not reward or proximity authorities. The live controller detects the hero walking over the source, weighing pad and destination in order. Provisions runs west to east, contract reverses it. Both fund rewards remain unchanged; relay start/settlement adds only a lazy `caravan_relay` save field and one atomic five-gold reward. Leaving/reloading or speaking to the board resets the transient carry attempt; completed cargo persists. A failed delivery checkpoint requires stepping off the pad and retrying, not an automatic award. No duplicate progress state in the PackedScenes. The native relay and independent cargo suites exercise real game input, both routes, old saves and failure cases.

The `forest_glen` map directly instances `storehouse_trail_marker.tscn`, a permanent localized directional plaque using the existing registered sign art. Its arrows are fixed geometry rather than bidi text; it has no collision, interaction or progress state. This makes the storehouse discoverable even on previously completed saves without rewriting seen flags. The native trail-marker suite checks actual routes, old saves and mobile label geometry.

## Phase 9 — Reedward Basin environmental traversal

The new `shadowfen_reedward` map is a separate 1200×1000 playable side area, linked from Shadowfen by a physical eastern gate and an unchanged return to the parent region. Its existing-source marsh artwork and four rock barriers match the actual map geometry. The authored `reedward_basin.tscn` controller owns two precisely bounded poison channels and their shared visual/damage clock; safe, warning and active phases have distinct bilingual labels, shapes and remaining-time bars. The eastern `reedward_seal.tscn` is a registered live quest-point scene. It requires actual west-to-east traversals of both channels on the current visit, without adding campaign state. A successful atomic save awards 10 gold and one potion, persists `reedward_sealed`, and permanently silences both hazards for the return. Unsealed saved positions can return to the western banks and retry; no distant or repeated claim. The world atlas projects the side area onto Shadowfen while the local map has its own localized title; existing music and water ambience are reused, with no unpredictable fog obscuring the timing cues. The native regression fixtures verify physical entry/return, hazard boundaries and phase timing, both languages, all classes, and save recovery.

## Phase 10 — Alborz Highland Watch

The independent 2000×1500 `alborz_highland.tscn` map connects through the physical northern Alborz gate and projects onto the original region in the world atlas. Its new licensed terrain and exact source provenance are documented in [ALBORZ_HIGHLAND_ART_PROVENANCE.md](ALBORZ_HIGHLAND_ART_PROVENANCE.md). The independent `highland_patrol.tscn` controller and four authored marker Scenes under `scenes/stages/highland/` implement an optional choice at the fork, a covered western ranged encounter or open eastern melee-heavy encounter, then an opposite-archetype reinforcement at the beacon. The five enemies use the normal combat actor and actual death lifecycle without campaign or per-kill reward credit. Only the atomic beacon claim awards 15 gold and a potion; the saved route and completion survive loading, while unclaimed combat resets when leaving. Original Alborz progression is independent. A bounded wall-aware compass guides the return past the ridge and cover walls; native fixtures cover both encounters with every class, retry, save rollback, one-time reward and actual obstacle-aware movement.

## Phase 11 — Emberforge Three Bellows

An optional environmental mechanism in the existing Emberforge map is available after both Forge bosses and Jamshid's completed Forge quest. The independently authored `scenes/stages/controllers/emberforge_bellows.tscn` owns the recessed floor, directional cues and live quantity meters. Four independently authored marker scenes in `scenes/stages/bellows/` provide three actual valve interactions and a separate console. They share the original YSort interaction and localized label system; no new map, enemy, wall, lava or exit coordinate is introduced. Every valid transfer moves one heat unit to the next reservoir around a cycle, conserves six units, and respects capacity four. The single Game state owns the saved heat and one-time settlement, with the console offering explicit reset or a two-obsidian claim after balance. A failed save rolls back the move/reset/claim and saved feet. The optional activity never replaces the campaign compass or awards boss progression. Ordinary Forge enemies remain part of the original map. Native regression tests exercise the transition graph, all classes' local Talk inputs, the save path, and the original Forge story. The existing touch label planner treats the gauge rectangles as scene-scoped blockers rather than overlaying readable labels.

## Phase 12 — Ice Archive beneath Crystal Sanctum

The new optional `shrine_sanctum_icearchive` map has its own 1800×1280 PackedScene and controller with 35 authored piece anchors (17 interactive pieces and 18 water markers). Its real northern entry connects the parent Sanctum's southern edge; both return stairs arrive on the tested dry east edge at feet (725,965). The original boss, NPC, exits, pickups and ice patches remain unchanged; an active same-world Arbiter cannot use the new archive gate as an escape. The native shrine runtime freezes two successive channel rows, offers a mid-channel dry refuge and recharge source, then melts a real icewall and opens the plate-controlled final vault.

The archive uses the ordinary elemental strike interface for every class and preserves the canonical shrine sequence, gifts and rewards. Its full-body thaw recovery returns to the latest actual dry bank without HP loss; the wet checkpoint never advances through an unsolved gate. Melting and plate opening are persisted atomically, and the optional cache awards exactly 20 gold once after actual nearby interaction. A failed write rolls back rather than duplicating rewards or bypassing the gate. The archive's separate ice warning uses crack shape and a steady remaining-time strip, not a rapid blink. Its local bilingual tablets describe each chamber. The scene uses the existing shrine score and an indoor cave/water ambience, avoids storm overlays, and projects onto Sanctum in the world atlas. Guidance is deliberately limited to the real reachable dry vault or north return; no compass arrow points through unfrozen water. The full actual native route, failure recoveries, both exits, original shrine regressions and local compass fixture are separately registered.

## Phase 13 — Road-Ward of the Four Callings

The existing Thornwood Camp keeps every authored map, physical wall, entrance, grass patch and Toll quest anchor. After Sindokht's completed Toll settlement, `scenes/stages/controllers/roadward.tscn` owns the optional local rite, original neutral floor atlas and branch-specific dynamic cue; the three separately authored console/grounding-stone Scenes participate in the ordinary proximity and localized Talk system. Only the current chosen route is visible; the completed beacon persists. The class route is selected explicitly, with a two-stone ordinary fallback for any class, equal one-time 15-gold reward, explicit cancel/retry and no new campaign flag. Unclaimed attempts reset on leaving; reward and checkpoint feet roll back if saving fails.

- Warrior: actual native Lasso chooses the marked effigy, applies real stun/knock and must pull it into the binding ring. Merely casting or hitting another target cannot pass.
- Mage: a tagged real projectile travels down the ritual lane. Only a fresh actual Simorgh ward consumed by native hit resolution on the disc completes it. Missed, unwarded or invulnerable contacts are harmless and do not award success.
- Rogue: the actual Khadang arrow must leave genuine existing Camp grass while hidden and the sentinel unalerted, then hit that target by the native projectile path. Snapshot launch metadata and attempt token before the existing sneak release. Stale, visible and missed arrows cannot count.
- Paladin: a fresh actual Fire-walk cast from the west bank must protect the hero from the native freeze status while the complete body crosses the cold strip east. Walking around, casting without crossing, and wrong-direction movement do not count.

The scoped `roadward_effigy` property retains native detection, status and knockback but removes ordinary enemy reward/campaign/alert/contact behavior. It is not the Highland flag. Native Player/Caster/BossFx/Spells handlers notify only the local active controller, and existing regular combat keeps its original path. Normal melee and spell impact on an effigy cannot farm damage rewards, ordinary achievements, MP/ultimate charge, lifesteal or drops. Independent tests cover real native inputs and wrong-action negatives, stale tokens, partial attempts, fallback and durable reward; the scene geometry fixture independently verifies live branch visibility and authentic grass/cold scope.
