# Godot Open-Source Tool Audit — 2026-11-29

> **Scope:** engineering evaluation for Divslayer on Godot 4.7.2. This is an evidence snapshot, not an endorsement of every upstream package. Stars and forks change over time and are discovery signals only.

## Executive decisions

| Candidate | Upstream snapshot | Divslayer evidence | Decision |
|---|---|---|---|
| [Godot MCP](https://github.com/satelliteoflove/godot-mcp) | 193 stars / 25 forks; MIT; v4.3.0; last push 2026-11-27; Godot 4.5+ and Node 20+ | PR [#79](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/79): pinned release; isolated bridge 3/3; restricted player input 6/6; world/boss smoke matrix 36/36 | **Keep as a development-only agent bridge**, run only against a marked disposable copy through the five-tool allowlist proxy. Do not expose full upstream tools to the model or connect it to the working project. |
| [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | 4,011 stars / 293 forks; MIT; v4.2.0 for Godot 4.7; last push 2026-11-29; 2 open issues | PR [#75](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/75): isolated 12/12 assertions. PR [#76](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/76): adapter/UI proof 22/22 sandbox assertions and 26/26 full-game UI assertions | **Best candidate for branching dialogue**, but keep in the disposable integration experiment until every Thornwood Toll outcome, save/load, touch input, resource cleanup and a dialogue-mutation allowlist pass. Do not replace the current dialogue UI. |
| [LimboAI](https://github.com/limbonaut/limboai) | 3,148 stars / 160 forks; MIT-style license; v1.8.1; 58 open issues; last push 2026-11-29 | PR [#79](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/79): isolated Godot 4.7.2 behavior-tree test and Android emulator export both passed | **Keep as an optional AI tool for a future ordinary enemy prototype.** Do not replace the existing bespoke enemy/boss logic; the current test does not prove a production gameplay integration. |
| [Funplay MCP](https://github.com/FunplayAI/funplay-godot-mcp) | 59 stars / 6 forks; MIT; v0.10.1; no open issues; last push 2026-10-10; Godot 4.2+ | PR [#74](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/74): isolated Godot 4.7.2 editor test passed; unauthenticated requests rejected; 45 inspection/diagnostics tools allowlisted; write/execute probes rejected | **Do not install in the production project.** Retain only as a comparison candidate. Its authenticated feature set includes high-impact editor automation and `execute_code`; the safer Godot MCP proxy is the preferred player-agent path. |
| [GdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) | 1,322 stars / 83 forks; MIT; latest stable v6.2.3; 36 open issues; last push 2026-11-23 | No Divslayer compatibility run yet | **Defer adoption.** Its published v6.2.x compatibility table explicitly lists Godot 4.7 and 4.7.1, but not 4.7.2. First run a disposable 4.7.2 smoke test and compare its value with the existing custom GDScript test suite. |

## Upstream review notes

### 1. Godot MCP — player-agent tooling

- Pinned release: [v4.3.0](https://github.com/satelliteoflove/godot-mcp/releases/tag/godot-mcp-v4.3.0), source commit `d25dfbb1684e890c4f24ec8e761126aa1e907c3d`.
- License: MIT. Requirements in upstream README: Godot 4.5+ and Node.js 20+.
- The upstream project exposes editor operations, runtime inspection, input injection and deterministic game-time controls. Full upstream mode also includes high-impact execution/editor-mutation surfaces.
- Divslayer's proxy deliberately exposes only five bounded player operations. It does not expose upstream `godot_exec`, arbitrary GDScript reports, editor/file mutation or a way for the agent to stop/restart the game. The proxy checks an explicit absolute disposable-project path and a sandbox marker.
- Current-head evidence on `a6992647`: [bridge run #46299762633](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46299762633), [player-input run #46299762635](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46299762635), [region/boss run #46299762629](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46299762629).
- **Important limitation:** [visual-agent run #46299762714](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46299762714) passed its contract/safety job, but the actual vision-driven play job was skipped. It is not evidence of autonomous exploration or a completed playthrough.

### 2. Dialogue Manager — branching narrative

- Pinned release/source used by the experiment: [v4.2.0](https://github.com/nathanhoad/godot_dialogue_manager/releases/tag/v4.2.0), commit `bbf9d2a5f6a9eaa276310eea8b1379a936239d2e`; MIT license.
- The upstream README describes a stateless branching dialogue editor/runtime for Godot 4.6+, with conditions, mutations, localization and custom integration APIs.
- The Divslayer adapter maps the addon's dialogue lines/responses to the current `scripts/dialogue.gd` interface and existing `Game.t`, `Game.toll()` and `Game.toll_set()` contracts. It preserves the current Persian RTL UI.
- CI on the PR #76 head passed: [Dialogue Manager experiment #46222297262](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46222297262), [Godot CI #46222297239](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46222297239), plus creative-tools and multi-tool pipelines.
- Remaining gate: test fight, bargain, stealth, ledger, reward, save/load and physical touch interactions through the adapter. Review all authored mutations against an explicit allowlist. Investigate the reported non-fatal resource-in-use warning before promotion.

### 3. LimboAI — complex enemy behavior

- Pinned release: [v1.8.1](https://github.com/limbonaut/limboai/releases/tag/v1.8.1); license text is MIT-style.
- The upstream project combines behavior trees and hierarchical state machines, with custom GDScript tasks/states, editor tooling and a demo/tutorial.
- Divslayer's isolated prototype downloads the official GDExtension package during CI; it does not commit the binary or activate the addon in the production project.
- [LimboAI/Android run #46299762660](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46299762660) passed the prototype headless behavior test and Android emulator export/load checks on Godot 4.7.2.
- A passing movement prototype does not show that current boss state machines should be rewritten. Any next step should target one ordinary non-boss enemy in a disposable copy and compare behavior, performance, Android packaging and maintainability against the current implementation.

- **Final Android prototype verification — 2026-11-29:** latest run [#46311429661](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46311429661) completed successfully on the current PR #79 head. The workflow exported and signature-verified the debug QA APK, installed and launched it on an Android 35 x86_64 emulator, and the actual Android logcat recorded `LIMBOAI_SMOKE_PASS distance=96.0 elapsed=3.203445`. The captured emulator screenshot shows `LimboAI 1.8.1 | BTPlayer: ACTIVE` and the enemy 91 px from the player after the runtime test. No fatal exception, native signal, GDExtension load error, or script/parse error was found in the captured log.
- The APK contains the official `android.template_release` binaries for both arm64 and x86_64, not editor-only binaries. APK SHA-256: `b2f9782083b81a6b912354a0526da2959fb7f0629cea3435bff4d40610ca7b4f`. The installable prototype artifact is [15329897832](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46311429661); retention ends 13 December 2026.
- This remains a deliberately tiny prototype with synthetic shapes and one approach task. It proves that the pinned GDExtension loads and its BTPlayer executes on this Android emulator; it does not prove that the Divslayer campaign, current bosses, touch controls, or production Android build should depend on LimboAI.

### 4. Funplay MCP — alternative editor automation

- Pinned experiment upstream: [FunplayAI/funplay-godot-mcp](https://github.com/FunplayAI/funplay-godot-mcp), [v0.10.1](https://github.com/FunplayAI/funplay-godot-mcp/releases/tag/v0.10.1); MIT license.
- The upstream README documents local `127.0.0.1` binding and per-project authentication, but also states that authenticated clients can invoke high-impact editor tools, including `execute_code`.
- The Divslayer experiment disables non-inspection core tools and tests that unauthenticated POST, `write_file` and `execute_code` attempts are rejected. [Funplay MCP experiment run #46221360665](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46221360665) passed.
- The current Godot MCP player proxy is the better fit for bounded screenshot-driven playtesting. Do not enable either editor automation plugin in the production project merely to make the experiment pass.

### 5. GdUnit4 — possible test framework

- Latest stable release: [v6.2.3](https://github.com/godot-gdunit-labs/gdUnit4/releases/tag/v6.2.3); MIT license.
- It provides embedded unit/scene testing, assertions, mocking and test tooling. Its current published compatibility table lists the stable v6.2.x line through Godot 4.7.1, not 4.7.2.
- Divslayer already has a broad custom GDScript test suite and four-shard Godot CI. Adding a framework creates maintenance and migration work; it should be justified by a concrete coverage gap, not its star count.
- Next experiment, only if needed: pin v6.2.3 in a disposable copy, run import and a minimal test suite on exactly Godot 4.7.2, and compare runtime, reporting and scene-test capabilities with the existing harness. Keep it out of the active addons directory until that succeeds.

## Divslayer-side constraints

1. The repository's own LICENSE is a provisional proprietary/source-available notice, not an open-source license. Public visibility does not grant permission to reuse Divslayer code or assets. Third-party components remain governed by their individual licenses.
2. Keep every upstream package pinned to a release and immutable commit/checksum. Preserve the upstream LICENSE and attribution when redistributing any component. Re-check the license for demo assets separately; a code license does not grant art/audio rights.
3. Run third-party tools in isolated copies first. Do not expose arbitrary shell, filesystem, GDScript execution, project mutation, secrets or production saves to an autonomous agent.
4. Keep production game dependencies separate from development/QA tools. A bridge or test framework should not become an Android runtime dependency.
5. A green CI run is evidence only for the assertions it executed. It is not visual approval, rights clearance, physical-device approval, full campaign coverage or proof that an autonomous player finished the game.

## Next acceptance order

1. Complete the manual vision-agent run on the marked disposable copy (requires an owner-configured `OPENAI_API_KEY` Actions secret and manual workflow dispatch; never place the key in source/chat/artifacts).
2. Dispatch the prepared four-class region/boss matrix and inspect the reports/screenshots for all four classes. The current 36/36 result is the default Warrior matrix, not the full four-class matrix.
3. Finish the Dialogue Manager end-to-end Thornwood Toll outcomes and save/load/touch/mutation review before considering runtime promotion.
4. Only then select one ordinary enemy for a LimboAI comparison. Preserve all bespoke boss state machines unless a measured, isolated test proves a net benefit.
5. Revisit GdUnit4 only if the existing test harness has a demonstrated coverage/maintenance gap and the 4.7.2 compatibility smoke passes.

**Current branch boundary:** this audit is committed only to the open Draft PR #79 experiment branch. It does not install or activate any third-party addon in the production project and does not change `main`.


## Additional upstream candidate — Pixelorama (30 November 2026)

- Upstream: [Orama-Interactive/Pixelorama](https://github.com/Orama-Interactive/Pixelorama), MIT, latest stable release **v1.2.4** (published 3 November 2026), 11,251 stars, 622 forks, 84 open issues; latest push observed 29 November 2026. Stars/forks are popularity signals, not quality or security proof.
- The upstream README documents a layered animation timeline, onion skinning, frame tags, audio synchronization, spritesheet and animated-image/video export, plus command-line batch export. It is an external art-authoring application, not a Godot runtime addon.
- **Divslayer fit:** useful optional authoring tool for the missing genuine Mage Starter and Paladin Starter attack atlases tracked by [Issue #78](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues/78). An artist can make and review the 3-direction × 4-pose sheet, export a lossless PNG, and pass it through the existing [atlas import contract](ANIMATION_ATLAS_IMPORT.md) and `tools/import_animation_atlas.py`.
- **Decision:** recommend a small local authoring pilot only. Do not copy Pixelorama's application code into Divslayer, install an editor plugin, or bundle Pixelorama into Android. Validate one disposable 4×3 export against the importer's grid, frame-margin, alpha and foot-baseline checks before relying on it for production art.
- **Rights boundary:** Pixelorama's MIT license covers Pixelorama's code, not artwork drawn in it, source references, character designs, or any third-party brush/template/media pack. Every generated/imported asset still needs its own creator/source/date/license evidence in `docs/ASSET_RIGHTS_REGISTER.csv`; leave it `UNVERIFIED` until reviewed.
- **Verification boundary:** this candidate was evaluated from the upstream repository metadata, release listing and README. Pixelorama was **not downloaded, launched or run through a Divslayer-specific export test in this environment**. No integration or successful art export is claimed.

## Verification and promotion refresh — 30 November 2026

- Production `main` is now at `a24cacde44221aaaefcd511a5cdc2ace63b0cb1c`. Godot CI [#46312856632](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46312856632) passed all four Godot 4.7.2 headless shards, including import/resource parsing and the complete headless test suite. The latest changes between the last tested game-code baseline and this documentation HEAD were documentation-only.
- PR [#79](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/79) remains **open, Draft and unmerged**. Its latest inspected head `60403acb` passed the Godot CI, isolated Godot MCP bridge, bounded real-copy input, multi-tool, creative-tools and LimboAI prototype workflows. The visual-agent safety/contract job passed, but the actual vision-driven job was **skipped** because `OPENAI_API_KEY` is not configured. Do not describe this as autonomous visual play.
- The all-class boss matrix has a recorded **52/52** pass across Warrior, Mage, Rogue and Paladin. The all-class 88-map/region matrix is not complete; the latest PR validation contains queued/in-progress jobs. Keep its map-coverage claim open until all 88 scenarios finish and their artifacts are reviewed.
- PR [#76](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/76) remains **open, Draft and unmerged**. Its latest Dialogue Manager run passed 22/22 sandbox assertions and 38/38 disposable full-game UI/adapter/save/branch assertions. Virtual pointer input passed; `physical_touch_verified=false`. Complete live Thornwood Toll outcome parity and a physical Android touch/device check remain outstanding. Shutdown still reported 26 ObjectDB instances and 12 resources in use; investigate before any promotion.
- The production branch remains free of the experimental Dialogue Manager, LimboAI and MCP addon dependencies. Do not promote any of them based only on isolated prototypes.
- `gdUnit4` remains deferred: the stable v6.2.3 compatibility table lists Godot through 4.7.1, not the project's 4.7.2 target. The current custom test suite already runs in four shards, so there is no evidence-based reason to add an unverified test-framework dependency.
- PR #79's base was `9fc428df`; `main` has since advanced through documentation-only commits to `a24cacde`. Synchronize and re-run the intended gates before considering any merge. None of the audit updates here changes production game code, assets, project settings or Android exports.
