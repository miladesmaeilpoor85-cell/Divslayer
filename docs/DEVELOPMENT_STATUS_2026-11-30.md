# Divslayer — development status and verified evidence
**Checked: 30 November 2026**

This report is a dated snapshot of repository state and test evidence. A passing CI job, a map-load smoke test, a virtual-input test, an owner-reported phone check, and a production acceptance test are different kinds of evidence. They are labeled separately below.

## 1. Main branch

- Current `main` HEAD: `ec1bbe807e3736c1d204092c6d33f6ab14c77379`.
- Merged importer hardening and unit coverage: [PR #84](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/84), merge commit `9d1c7ab90088c5cc6d361fff848c503098e15e2d`. It rejects source frames touching a cell edge unless explicitly allowed, and adds four synthetic importer tests. No character art or runtime manifest entry was added.
- Merged Android QA documentation refresh: [PR #83](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/83). It documents the current verified QA APK baseline and clarifies that the retained APK is not a production release or a fresh export from current `main`.
- Post-merge main validation: [Godot CI #46319151940](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46319151940) passed all four Godot 4.7.2 headless shards; [Creative Tools #46319151911](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46319151911) passed.
- The latest recorded Android QA artifact remains the debug-signed `0.43.0-qa` APK from [run #46054264277](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46054264277), built from the same gameplay-code baseline. It is not a production-signed package and its screenshot only shows the Godot splash screen.

These merged updates are documentation and QA-tooling work. They do not constitute a new gameplay release or establish full-campaign completion.

## 2. World and class coverage

### 22 maps × 4 classes

[All-class region matrix #46315378126](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46315378126) completed successfully:

- 22 maps × Warrior, Mage, Rogue and Paladin = **88/88 region smoke jobs passed**.
- The manifest validator passed.
- Job-level total: 89 successful jobs, one intentionally skipped separate boss-matrix job, zero failures.
- GitHub retained **88 distinct region artifacts**, one for each map/class pair, with no missing or duplicate combination. Each contains a structured report and two screenshots.
- Final-map samples from `alborz_eyrie` for Mage, Paladin and Rogue reported 12/12 checks, correct class/map identity and no errors.

**Scope:** these are bounded map-load and allowlisted keyboard-input smoke tests in a disposable full-project copy. They do not prove autonomous exploration, combat completion, quest completion, physical touchscreen operation or campaign completion.

The separate [Warrior map-and-boss matrix #46315422751](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46315422751) passed **36/36 jobs** (maps, boss/miniboss arenas and validator).

### Natural Chapter I–II journeys

[Four-class natural journey #46312447763](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46312447763) passed all four class jobs on the current draft player-journey branch:

| Class | Screenshots in report | QA findings |
|---|---:|---:|
| Warrior | 25 | 0 |
| Mage | 51 | 0 |
| Rogue | 24 | 0 |
| Paladin | 23 | 0 |

All four reports reached the Pulad of Ghandi reward checkpoint after the tested encounters and reported a passed journey. Each report explicitly records `full_game_complete=false` and five observed maps. The run is a bounded Chapter I–II journey, not evidence that the full game or all optional content has been completed.

[Chapter I–II boss diagnostics #46312447804](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46312447804) also passed four class jobs; it is a separate preset-based diagnostic, not natural campaign progression.

## 3. Thornwood Toll / Pulad of Ghandi — Dialogue Manager experiment

[PR #76](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/76) remains **Draft and unmerged**. The pinned MIT Dialogue Manager v4.2.0 dependency is staged only in the CI disposable copy; no production addon/autoload/project setting has been enabled.

[Full integration run #46317767140](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46317767140) passed **203 checks, zero failures**:

- Dialogue DSL sandbox: 22/22.
- Full-game UI/adapter/save integration: 38/38.
- Seven Ashkbus parley routes delegated through the adapter to the real `main._parley_resolve()` handler: 83/83.
- Existing Thornwood Toll regression: 60/60.

The seven routes cover pay, fame, Paladin oath, Rogue hand, Mage dragon, ledger and fight, including real game-owned rewards, state changes, mana cost, truce, camp scattering and combat lock.

**Scope:** this does not migrate the live Sindokht interaction to Dialogue Manager. The route report explicitly says `physical_android_touch_verified=false`; phone touch and visual sizing remain outstanding. Keep the experiment Draft until that acceptance and resource/mutation review are complete.

## 4. Player-agent experiments

[PR #79](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/79) remains Draft. The decision-contract and safety tests pass, but the actual vision-driven play job is skipped on pull-request events and only runs on owner-triggered `workflow_dispatch`.

The workflow requires a repository Actions secret named `OPENAI_API_KEY`. The available GitHub connection used for this review cannot create repository secrets or dispatch workflows. After the owner adds the secret in GitHub Settings → Secrets and variables → Actions, the owner must run the workflow manually. Never put the key in chat, commits, issues or PR comments.

The 88-map matrix and natural journeys above are not vision-model-driven human-like play. No actual vision-model play session has been recorded.

## 5. Animation atlas work

- The required Mage Starter and Paladin Starter attack atlases remain outstanding: 4 columns × 3 directions = 12 genuine distinct poses per character, with 160×156 px cells (640×468 px packed atlas).
- The current starter sheets are not full attack atlases. The importer slices and validates supplied artwork; it does not author poses.
- PR #84 added four synthetic unit tests for the importer and a stricter cell-edge safety check. These tests validate the tool, **not** Mage/Paladin art.
- Pixelorama v1.2.4 was evaluated as an external authoring tool. It is not a runtime dependency. The desktop editor has not been installed or launched in this environment.
- A Mage atlas generation attempt was rejected by the connected Fal account with `balance_exhausted`; no image was generated and no atlas frame or manifest entry was committed. Do not substitute duplicate, rotated, recolored or warped frames for genuine animation poses.

Track the art task in [issue #78](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues/78). Visual inspection of all 24 character frames, orientation, attack timing, transparency and provenance must precede manifest registration.

## 6. Asset rights and release readiness

The current `main` rights register contains **403 image rows, all 403 marked `UNVERIFIED`**. Missing fields are:

| Field | Blank rows |
|---|---:|
| Creator/source | 369 |
| Tool/provider | 369 |
| Creation date | 376 |
| License/terms | 369 |
| Private proof reference | 392 |

The 30 soundtrack entries also still require their own per-track evidence and review. Owner statements or paid subscriptions alone are not independent proof that the exact file and generation/download route are cleared for commercial use.

Do not change any status to `VERIFIED` without matching per-file provenance, applicable dated terms and proof to that exact asset. The new [asset-rights evidence checklist](ASSET_RIGHTS_EVIDENCE_REQUEST.md) describes the records required for AI-generated art, Suno/Hoosha music, CC0 ambience/SFX, fonts and icons.

## 7. Other open work and superseded branches

- [PR #64](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/64): enemy spawn collision clearance. The current branch adds a four-region spawn audit (Frostvale, Wyrm's Hollow, Damavand and Zahhak's Cave) alongside the live Frostknight regression. Latest-head CI is being re-run with per-test log summaries; physical-device Wyrm's Hollow visual/touch acceptance remains separate.
- [PR #73](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/73): four-class Chapter I–II journey and gameplay changes. It remains Draft because it includes production gameplay/import policy changes and still needs independent rights evidence and device/performance review.
- [PR #66](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/66) and [PR #67](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/67): Alborz/terrain art work. Automated checks are not a substitute for human visual approval and per-asset rights evidence.
- [PR #58](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/58): older Mage casting-art work; it does not satisfy the 12-frame directional attack-atlas requirement.
- PR #72 was closed as superseded by the threshold implementation carried into #73. PR #60 was closed as superseded: its spawn audit was ported to #64, its older player journey was superseded by #73, and the already-main changes were retained.

## 8. Outstanding acceptance gates

1. Owner configures `OPENAI_API_KEY` and manually dispatches the vision-driven player workflow.
2. Genuine Mage and Paladin attack atlases are authored from approved reference art; connected Fal generation is currently blocked by account balance.
3. The owner performs physical Android touch, layout, performance and Wyrm's Hollow acceptance on the target device(s); CI emulator and virtual pointer input are not equivalent.
4. Per-asset rights evidence is supplied and reviewed for all 403 images and 30 soundtrack tracks; qualified legal review remains necessary before commercial distribution.
5. The full campaign, optional content, all endings and true game completion still require broader player testing. Current automated Chapter I–II evidence explicitly does not claim full-game completion.

No current QA APK or successful CI run is a production release sign-off.
