# Roadmap | نقشه راه

Planning document, not a promise of delivery dates. این سند برنامه‌ریزی است و تعهدی درباره تاریخ انتشار ایجاد نمی‌کند.

## 1. Repository and source integrity / زیربنای مخزن

- [x] Public source-available repository and bilingual project overview.
- [x] Godot source imported; Android signing material and private export preset excluded from the public tree.
- [x] Godot, GDScript, Python, image/map, audio, and Android QA workflows established.
- [x] Artwork inventory and one-to-one coverage check created.
- [ ] Complete legal review of the provisional proprietary license and draft CLA.
- [ ] Confirm old-clone and GitHub cache/credential follow-up is fully closed.

## 2. Gameplay and Chapter IV / گیم‌پلی و فصل چهارم

- [x] Deterministic warning/active/rest wind controller with bounded drift and safe reset.
- [x] Weather-aware ambient drift, directional dodge trails, and the Thornwood parley/fight persistence fix integrated into `main` through PR #38.
- [x] Alborz map, wind shelters, guard encounter, scout rescue, save-backed chapter flow, and return route integrated into `main`.
- [x] High Eyrie side-area and three-phase Gale Warden encounter integrated through PR #37.
- [x] Owner-reported physical Android smoke test of the integrated Alborz route recorded in PR #38; repeat the full acceptance route on each release candidate.
- [ ] Replace temporary/reused Alborz ground, scout visuals, props, route markers, and ambience with dedicated, rights-reviewed production assets.
- [ ] Tune wind, collision, damage, and combat readability at native mobile scale for all four classes.

## 3. Character animation / انیمیشن شخصیت‌ها

- [x] Audit all 12 hero appearances and the 36 directional attack clips.
- [x] Add validated attack-atlas import, runtime loading, frame-level contact timing, and animation review tools.
- [x] Integrate four-frame, three-direction light attacks for Warrior Starter (12 transparent PNGs).
- [x] Integrate four-frame, three-direction light attacks for Rogue Starter (separate atlas loaded from Base64 resource parts).
- [x] Add class-specific melee contact VFX and cancelable attack-anticipation cues; these are presentation effects, not authored sprite frames.
- [ ] Create and review genuine four-frame attack art for Mage Starter and Paladin Starter.
- [ ] Extend class-specific light-attack art to Warrior, Mage, Rogue, and Paladin Mid/Endgame looks.
- [ ] Produce dedicated heavy attack, hit/stagger, block, dodge, and death animation sets for all four classes.
- [ ] Complete native Android-scale visual review, gameplay timing checks, provenance records, and asset-rights verification for each accepted animation batch.

See [animation pipeline](docs/ANIMATION_PIPELINE.md), [production plan](docs/ANIMATION_PRODUCTION_PLAN.md), and [visual upgrade program](docs/VISUAL_UPGRADE_PROGRAM.md).

## 4. Dedicated environment art / گرافیک اختصاصی محیط

- [ ] Replace the Alborz prototype's Frostvale ground with a dedicated Alborz ground asset.
- [ ] Create the scout sprite/look and dialogue portrait; replace reused props and route markers.
- [ ] Review procedural wind cues against final art and add dedicated ambient wind audio if needed.
- [ ] Register every new art/audio file with source, terms, commercial-use status, and private evidence reference.

See [Alborz art production brief](docs/ALBORZ_ART_PRODUCTION_BRIEF.md).

## 0. Verified QA evidence — 30 November 2026

- [x] Complete bounded region smoke matrix: 22 maps × 4 classes = 88/88 jobs passed; all 88 distinct class/map report artifacts are retained ([run 46315378126](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46315378126)).
- [x] Separate Warrior map and boss smoke matrix: 36/36 jobs passed ([run 46315422751](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46315422751)).
- [x] Four-class Chapter I–II natural-player journey passed with zero QA findings; five maps observed per report, full-game completion not confirmed ([run 46312447763](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46312447763)).
- [x] Thornwood Toll / Pulad of Ghandi Dialogue Manager experiment: 203 integration/regression checks passed, including all seven Ashkbus parley routes ([run 46317767140](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46317767140)); this remains an isolated experiment and physical Android touch is unverified.
- [ ] Vision-driven human-like play has not run; owner secret and manual workflow dispatch are required.
- [ ] Genuine Mage and Paladin Starter attack atlases remain uncreated; the connected generation account is blocked by exhausted balance.
- [ ] Physical Android device, performance, touch and full-campaign acceptance remain outstanding.
- [ ] All 403 image rights entries remain `UNVERIFIED`; per-track music rights evidence and qualified legal review remain outstanding.

See [the full dated evidence report](docs/DEVELOPMENT_STATUS_2026-11-30.md).

## 5. Asset rights and legal readiness / حقوق دارایی‌ها

- [x] Create a per-image rights register covering the current image files.
- [ ] Verify provenance and commercial-use status for all 403 currently registered image entries.
- [ ] Collect Suno/Hoosha receipts, generation IDs, dates, paid-plan evidence, API/download authorization, and dated terms for all 30 soundtrack tracks; current commercial-use evidence remains unverified.
- [ ] Verify CC0 source/notice for each ambience and SFX file without extending those terms to unrelated assets.
- [ ] Obtain qualified legal review of the license, CLA, privacy statements, and distribution terms before public contributions or commercial release.

## 6. Secure Android release / انتشار امن اندروید

- [x] Isolated Android QA export and signature-verification workflow.
- [x] Export, package identity, and APK signature verification succeeded for the latest main QA build; the emulator installed the APK and left the Godot activity in the foreground.
- [x] Merge the corrected Godot 4.7.2 Android QA startup assertion via PR #56.
- [x] Verify Android QA on the current `main` commit `6fdc3c5176fbf87b07d59e1910fcdce26ebf4df2`; [run 44906428530](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/44906428530) passed emulator install/launch, setup-marker, foreground, fatal-log and artifact-upload checks. Artifact [14707913866](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/44906428530/artifacts/14707913866) expires 5 December 2026; SHA-256 `2fbddeaff8576041590ce6d9db4d9c67b9b42ed3dcdf29c492df59a1824aa751`.
- [ ] Complete physical-device testing and obtain external tester reports for 0.43.0-qa; emulator success is not device acceptance.
- [ ] Verify production package ID and export settings from the owner's private export preset.
- [ ] Generate a new production signing/upload key locally and keep two secure offline backups.
- [ ] Decide on Google Play App Signing and preserve package/update continuity if already distributed.
- [ ] Produce and verify a production AAB; do not substitute the QA package or key.
- [ ] Complete physical-device install/update/save/lifecycle/touch/performance tests and owner approval before release.

## 7. Art, audio, and performance quality / کیفیت هنری، صوتی و کارایی

- [x] Krita, Audacity, LMMS, and Blender smoke-test workflow available in CI.
- [ ] Establish consistent visual review and texture/overdraw budgets for each new asset batch.
- [ ] Create and review final area-specific ambience/music rather than relying on temporary aliases.
- [ ] Maintain the target mobile frame-time budget during combat and high-particle scenes.
