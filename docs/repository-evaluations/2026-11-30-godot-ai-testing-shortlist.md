# Godot Repository Evaluation — 2026-11-30

Scope: first-pass evaluation of reusable Godot AI and automated-testing repositories for Divslayer (Godot 4.7.2, GDScript, Android/GL Compatibility). This is an evaluation record, not an endorsement to import dependencies blindly.

## Decision summary

| Repository | Purpose | Evidence snapshot | Fit for Divslayer | Decision |
|---|---|---|---|---|
| [bitwes/Gut](https://github.com/bitwes/Gut) | GDScript unit/integration test framework | 2,799 stars, 157 forks, MIT, 83 open issues; latest release v9.7.1 (2026-07-10); README explicitly maps v9.7.1 to Godot 4.7.x; latest commit 2026-08-18 | Strong candidate for a small CI-only pilot. It supports CLI, input simulation, parameterized tests and JUnit XML. Divslayer already has a large custom test runner, so wholesale replacement would add risk and duplicate coverage. | **Pilot only**, in a disposable branch/workflow; do not replace current tests. |
| [bitbrain/beehave](https://github.com/bitbrain/beehave) | Behavior-tree addon for NPC and boss AI | 3,336 stars, 176 forks, MIT, 28 open issues; latest release observed v2.9.3 (2026-08-18); latest commit 2026-09-20; 4.x branch | Conceptually relevant for complex enemy/boss behavior and has editor debug/performance views and automated tests. Divslayer's current enemy/boss AI is already custom and integrated with telegraphs, stagger, status effects, arena objects and class combat. Migrating it wholesale is high-risk. README compatibility wording and release tag/version wording are not fully aligned. | **Prototype before adoption**; test a single isolated enemy archetype in a throwaway copy and pin an exact release/commit. No production import yet. |
| [godot-gdunit-labs/gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) | Embedded Godot test framework | 1,323 stars, 83 forks, MIT, 36 open issues; latest release v6.2.3 (2026-11-01); latest commit 2026-11-22 | Strong feature set (scene runner, input simulation, mocks, parameterized tests, JUnit/HTML reports). However, the v6.2.x compatibility table explicitly lists Godot through 4.7.1, while this project currently builds with 4.7.2. v7 is a moving development line. | **Do not add yet**; revisit when a stable release explicitly supports the project's exact Godot version. |

Counts and timestamps are a GitHub API snapshot taken 2026-11-30. Stars/forks are popularity signals only, not proof of quality or compatibility.

## Divslayer architecture observations

- `project.godot` identifies Godot 4.7 and uses GDScript with GL Compatibility.
- The current project has an established custom test suite under `tests/` and `tools/run_all_tests.sh`, including headless test sharding and an autotest pass.
- `scripts/enemy.gd` owns the shared enemy movement/awareness/combat loop. `scripts/boss.gd` extends it with boss phases, telegraphs, stagger, status interactions and per-boss mechanics.
- The offline player agent in `experiments/offline-agent/` is opt-in and uses structured in-game state. It is not screenshot-based visual perception.
- No third-party behavior-tree or unit-test addon is present in the inspected project root/addons path at this branch snapshot.

## Recommended next actions

1. Preserve the existing custom test suite as the required baseline.
2. Run a GUT 9.7.1 pilot against one isolated GDScript test in a disposable CI workspace. Compare setup cost, runtime, failure exit codes and JUnit output. Do not copy it into the production project unless the pilot adds measurable value.
3. Build a throwaway Beehave integration sample with one non-critical enemy archetype. Verify Godot 4.7.2 parsing, lifecycle, deterministic behavior, performance and license notices before considering any production migration.
4. Keep current boss combat logic intact during the prototype. Do not alter boss HP, damage, telegraph timing or player stats to make tests pass.
5. For any adopted dependency, pin a release/commit, preserve its LICENSE/copyright notices, record transitive dependencies and add regression tests before merging.

## Source links

- Beehave README: https://github.com/bitbrain/beehave/blob/godot-4.x/README.md
- Beehave releases: https://github.com/bitbrain/beehave/releases
- Beehave open issues: https://github.com/bitbrain/beehave/issues
- GUT README and Godot compatibility table: https://github.com/bitwes/Gut
- GUT releases: https://github.com/bitwes/Gut/releases
- GdUnit4 README and compatibility table: https://github.com/godot-gdunit-labs/gdUnit4
- GdUnit4 releases: https://github.com/godot-gdunit-labs/gdUnit4/releases


## Second-pass: visual automation, MCP runtime and screenshot tools

| Repository | Evidence snapshot | Useful capability | Risks / fit | Decision |
|---|---|---|---|---|
| [Erodenn/godot-mcp-runtime](https://github.com/Erodenn/godot-mcp-runtime) | 103 stars, 22 forks, MIT, 0 open issues; pushed 2026-11-13; TypeScript | Runtime screenshots, input simulation, UI discovery, profiling and live scene inspection; no project addon required. | README explicitly says the server does not sandbox anything and exposes arbitrary live GDScript with full SceneTree access. A tool allowlist is not documented in the inspected README. | **Do not use as the first POC**; retain as a reference only unless a separately audited isolation layer is proven. |
| [Vollkorn-Games/godot-mcp](https://github.com/Vollkorn-Games/godot-mcp) | 8 stars, 3 forks, MIT, 0 open issues; pushed 2026-08-09; no GitHub releases observed; TypeScript | README claims 75 tools, interactive playtesting, screenshots, state queries and 184 automated tests against a real headless Godot engine. It documents toolset filtering, per-tool exclusions and read-only mode. | Very small adoption footprint; requires Node.js 20+, pnpm and an MCP-compatible client. Filtering must be verified against the actual tool registry; README feature claims are not independently validated yet. | **Preferred candidate for a tightly restricted disposable CI POC**, not a game dependency. |
| [caiizilaz/godot-agent-harness](https://github.com/caiizilaz/godot-agent-harness) | 10 stars, 1 fork, 0 open issues; pushed 2026-11-14; Python; GitHub reports license as NOASSERTION | Multi-agent worktree orchestration, bounded process/log handling, pinned Godot checks, headless tests and screenshot evidence. | README states parts of the overhaul still need remote CI verification. No recognized license was declared in repository metadata, so code reuse is not approved. | **Study workflow ideas only**; do not copy code until licensing is clarified and CI evidence is independently reproduced. |
| [Nokorpo/GDSnap](https://github.com/Nokorpo/GDSnap) | 18 stars, 2 forks, MIT, 2 open issues; last push 2025-05-14 | Screenshot baseline/diff testing with CLI support; could catch visual regressions in stable scenes. | Repository is comparatively quiet and visual diffs can be noisy across renderer/driver changes. | **Optional later experiment** for fixed UI/menu scenes, not combat perception. |
| [matt-s-clark/godot-gdextension-opencv](https://github.com/matt-s-clark/godot-gdextension-opencv) | 51 stars, 8 forks, MIT, 6 open issues; last push 2025-01-15 | Native OpenCV GDExtension starting point. | README calls it early-stage, targets Godot 4.2.2/OpenCV 4.9.0 and explicitly flags possible OpenCV patent/licensing considerations. Native Android builds and ABI packaging would add substantial complexity. | **Reject for current phase**; use pure-Python OpenCV in CI first if image matching becomes necessary. |

## Source-level security review of the Godot MCP candidate

Pinned upstream source reviewed on 2026-11-30: `Vollkorn-Games/godot-mcp@632530638448ea3e79394fbf74e9a5c92c4b67e5`.

The source confirms 75 tool definitions and three filters in `src/tool-router.ts`: category allowlisting (`MCP_TOOLSETS`), exact-name exclusion (`MCP_EXCLUDE_TOOLS`), and the `readOnly` metadata flag (`MCP_READ_ONLY`). The upstream `test/integration/filtering.test.ts` exercises those filters, but it does not prove that our own runtime configuration is correct; our POC therefore checks the actual `tools/list` response against a strict expected set.

Important caveat: `run_and_capture` is declared `readOnly: true`, yet its handler writes temporary scripts/config and edits `project.godot` before restoring it. Consequently, the metadata-only read-only filter is not a sufficient source-immutability guarantee. Both disk screenshot tools (`capture_screenshot` and `run_and_capture`) are excluded from the initial allowlist. The runtime-control tool `run_interactive` itself injects a temporary receiver and modifies the disposable project's autoload configuration, so it must only ever receive a throwaway copy.

The first allowlist is restricted to:
- process cleanup and log inspection (`stop_project`, `get_debug_output`)
- Godot/project identification (`get_godot_version`, `get_project_info`)
- bounded runtime input and observation (`run_interactive`, input/key/mouse/gamepad tools, state, runtime-error, signal-wait and performance inspection)
- static scene/script analysis (`get_scene_insights`, `get_node_insights`)

Explicitly excluded: arbitrary method calls, expression/script execution, property mutation, scene reset/pause, signal subscription, editor/project execution paths, disk screenshot tools, and all project-editing/export/asset-installation categories. The allowlist is a capability filter, not an operating-system sandbox; the MCP server still runs with the workflow user's filesystem/process permissions. The POC therefore uses a disposable GitHub-hosted runner, a disposable project copy, read-only GitHub permissions, no secrets, and a pinned upstream commit.

An external third-party scanner currently reports a caution-grade assessment and dependency advisories for this candidate. This is a lead for our own pinned-lockfile audit, not a substitute for validating the advisories or their production/dev dependency scope. The POC records `pnpm audit --prod` output for review.

The new workflow `.github/workflows/godot-mcp-restricted-poc.yml` builds the pinned source, runs its upstream test suite, records a production dependency audit, asks the official MCP Inspector CLI for the actual exposed tool registry, checks the registry against `experiments/godot-mcp/check_restricted_registry.mjs`, and calls only harmless version/project-inspection tools. This stage verifies server build, upstream tests, registry filtering and basic protocol calls; it does **not** yet claim a visual gameplay session or successful player input. A later stage must test bounded input, screenshot capture, cleanup and an unchanged disposable source tree before the candidate can be approved for visual QA.

## Revised implementation order

1. Keep the existing deterministic offline agent as the no-cost baseline.
2. Run a no-secrets, disposable CI proof-of-concept for `Vollkorn-Games/godot-mcp`: verify its actual tool registry, enable only the minimum runtime/input/screenshot/read-only tools, explicitly exclude script execution and state mutation tools, then test screenshot capture, a bounded input sequence, state inspection and clean shutdown. If exclusions cannot be proven effective, stop the experiment.
3. Keep `Erodenn/godot-mcp-runtime` as a reference only; its README says it does not sandbox execution and exposes arbitrary GDScript, so it is not an acceptable unattended-agent candidate without an independently audited sandbox.
4. Use GUT 9.7.1 only as a CI pilot on a single existing logic case; keep Divslayer's current custom suite authoritative.
5. Prototype Beehave in a disposable copy only if a concrete enemy/boss behavior refactor is scheduled. Do not migrate current boss logic as a speculative cleanup.
6. Defer OpenCV native integration. First test image matching with Python/OpenCV on GitHub-hosted Linux runners, producing evidence artifacts without shipping native libraries in the Android APK.

## Safety and evidence gates

- No third-party agent receives GitHub write credentials, repository secrets, API keys or production signing material.
- Any runtime control experiment runs against a disposable checkout/copy and is destroyed after the job.
- Arbitrary GDScript execution is disabled or made unreachable; only explicitly approved input, screenshot and read-only observation operations are allowed.
- Every candidate is pinned to an immutable release/tag or commit before execution.
- A README claim, star count or green badge is not treated as proof; the candidate must pass a reproducible Divslayer-specific test.

## Restricted Godot MCP POC — final runtime result (2026-11-30)

The disposable CI proof of concept completed successfully on Divslayer commit `89b3b56ecaefa5f0e05d682530f17182e8c2a53b`, using the pinned upstream Godot MCP commit `632530638448ea3e79394fbf74e9a5c92c4b67e5` and Godot `4.7.2`.

- Upstream test suite: passed (184 automated tests, 21 test files).
- Live MCP registry: exactly 23 exposed tools; no unexpected, missing, or forbidden tools.
- Harmless inspection calls: Godot version and Divslayer project metadata returned successfully.
- Disposable project: imported with Godot before launch; interactive launch succeeded after passing the Xvfb display variables through the bounded child-process environment.
- Input: the harness sent and released the `right` key.
- Observation: live game state returned; screenshot was a valid 854x400 PNG. The captured frame is the Divslayer main menu, not a combat encounter. This proves tool transport/input/screenshot plumbing, not player navigation or combat competence.
- Runtime errors: zero entries reported by `get_runtime_errors`.
- Cleanup: `project.godot` restored byte-for-byte; temporary `.mcp_input_receiver.gd` removed; original repository checkout unchanged.
- Evidence artifact: [Divslayer restricted Godot MCP POC](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46352918740/artifacts/15347117285).

### Security gate — do not adopt upstream dependency yet

The pinned upstream production dependency audit completed, but it reported 41 advisories across 27 production dependencies: 17 high, 23 moderate, and 1 low; zero critical. The report lists findings in `axios` (34 advisories), `@modelcontextprotocol/server` (4), `form-data` (1), `zod` (1), and `follow-redirects` (1). The audit is an automated advisory snapshot, not proof of exploitability in this exact workflow; nevertheless, the count and severity are material.

**Decision:** keep this as an isolated, no-secrets CI POC only. Do not install it as a trusted developer service, connect it to credentials, or enable unattended production use until the upstream dependencies are updated and re-audited, and the relevant code paths receive a fresh review. The strict allowlist and disposable-project boundary remain mandatory even after that gate is met.

### Next validation boundary

The next visual-testing phase must explicitly navigate from the main menu into a controlled gameplay scene, then prove player movement, enemy/boss recognition, telegraph response, and screenshot/state correlation. The current POC must not be described as having passed gameplay or combat tests.

## Offline player-agent Rogue correction — four-class runtime matrix (2026-11-30)

A later live runtime run exposed that the Rogue policy was walking into melee despite having a 460 px Khadang Arrow. The observation contract now identifies bosses explicitly; against bosses, Rogue uses its stealth arrow and maintains a ranged spacing band (retreat below 205 px, approach above 265 px, hold between). The Python policy core mirrors the runtime rule and includes a regression test. No boss/player balance values were changed.

The four-class Godot 4.7.2 runtime matrix then passed on commit `ebb879e3121e40178fcdbfb35a2f3dc4904c0c63`:

| Class | Outcome | Time | HP remaining | Dodges |
| --- | --- | ---: | ---: | ---: |
| Warrior | Boss defeated | 15.22 s | 64 / 64 | 3 |
| Mage | Boss defeated | 8.73 s | 48 / 48 | 2 |
| Rogue | Boss defeated | 33.45 s | 62 / 62 | 10 |
| Paladin | Boss defeated | 19.93 s | 68 / 68 | 6 |

The run's `OFFLINE_AGENT_CLASS_MATRIX` reported `all_defeated: true`; each class finished with `boss_defeated` and the player alive. This validates the controlled Anvil-Warden Trial encounter only, not the campaign or screenshot-based perception.
CI evidence: https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46353459681

## Final offline-agent and teardown verification

The latest verbose runtime run on commit `9a15e54334c49c8b67af3882db34a452adbdb75b` passed the full four-class Anvil-Warden matrix again:

| Class | Outcome | Time | HP remaining | Dodges |
| --- | --- | ---: | ---: | ---: |
| Warrior | Boss defeated | 15.42 s | 64 / 64 | 3 |
| Mage | Boss defeated | 11.33 s | 48 / 48 | 4 |
| Rogue | Boss defeated | 20.72 s | 54 / 54 | 6 |
| Paladin | Boss defeated | 15.46 s | 60 / 60 | 4 |

Rogue's final policy keeps the boss as its movement objective, attacks summoned adds only when they enter melee range, and uses its stealth arrow and available Bolt/Nova spells between safe spacing adjustments. It finished with zero damage taken in this run. The matrix reported `all_defeated: true`.

The playtest teardown now stops and releases SFX/Music autoload players and cached streams after removing the final boss/adds. The verbose Godot log from this run contained no ObjectDB leak or resource-still-in-use warnings (the earlier run had 34 leaked ObjectDB instances and 14 retained audio resources).

Final runtime evidence: https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46355527271



## Independent follow-up: additional Godot MCP candidates (2026-11-30)

This pass compared three additional candidates against the already-tested Vollkorn POC. Counts below are GitHub API snapshots on 2026-11-30; capability/test counts are claims from the candidate README unless explicitly stated as tested in Divslayer.

| Repository | GitHub snapshot | Project evidence and compatibility | Risks / decision |
|---|---|---|---|
| [TomasLucasUTN/godot-mcp-bridge](https://github.com/TomasLucasUTN/godot-mcp-bridge) | MIT; 17 stars, 3 forks, 1 open issue; pushed 2026-11-01; release v1.3.0 (2026-11-01). | README claims 231 tools, 526 GDScript checks, 147 Node tests and 43 tests against a real Godot editor on Godot 4.5 and 4.7. The project requires an editor-connected workflow and includes runtime/debugger controls. | **Best next external comparison candidate**, not yet tested against Divslayer. Its broad debugger/evaluation and mutation surface needs a strict tool allowlist and disposable editor project. Do not install into the production project yet. |
| [yurineko73/Godot-MCP-Native](https://github.com/yurineko73/Godot-MCP-Native) | MIT; 885 stars, 75 forks, 19 open issues; last push 2026-08-03. | README version 1.0.8 claims 155 tools, an in-editor addon, HTTP/stdio transports and direct scene/script/resource editing. Native plugin does not require Node.js. | Despite high popularity, the source has been quiet for nearly four months and the broad script execution / project mutation feature set is too privileged for unattended use. **Do not select based on stars**; retain as a reference only unless it passes a fresh Godot 4.7.2 security and CI test. |
| [wgt19861219/godot-mcp-enhanced](https://github.com/wgt19861219/godot-mcp-enhanced) | 107 stars, 12 forks, 0 open issues; pushed 2026-11-27; release v0.41.2 (2026-11-27). GitHub API reports license `NOASSERTION`, while the package metadata and repository LICENSE declare MIT. | README/package advertise 46 MCP tools / 279 actions, Node.js >=20 and extensive unit/integration checks. The repository has CI workflows and a large test directory. | `THIRD_PARTY_NOTICES.md` itself identifies imported code from `NPGameDev/godot-mcp-server` whose GitHub license is unverified / `NOASSERTION`, and says its relicensing compatibility needs manual confirmation. **Do not copy or install until that provenance issue is resolved** and the security claims are independently verified. |
| [Vollkorn-Games/godot-mcp](https://github.com/Vollkorn-Games/godot-mcp) | MIT; 8 stars, 3 forks, 0 open issues; last push 2026-08-09; no GitHub releases observed. Pinned to `632530638448ea3e79394fbf74e9a5c92c4b67e5`. | Its restricted POC is the only one of these external MCP candidates actually exercised against Divslayer so far: 184 upstream tests passed; the exposed registry contained exactly 23 expected tools; one right-key input and live state query worked; an 854×400 main-menu screenshot was produced; the original checkout was unchanged after cleanup. | The pinned production dependency audit reported 41 advisories across 27 production dependencies (17 high, 23 moderate, 1 low). This is an automated advisory report, not proof every item is exploitable, but the result is material. **Keep the POC isolated; do not adopt it as a trusted local service or production dependency yet.** |

### Updated decision

1. **Do not add an MCP addon or a third-party agent runtime to Divslayer's production project at this stage.** The game already has custom GDScript enemy/boss logic, dialogue UI and a large test harness; a privileged editor bridge would add another control plane without yet proving a proportionate gameplay benefit.
2. Keep the **API-free offline player agent** as the preferred current QA path. Its current PR evidence demonstrates the controlled Anvil-Warden Trial encounter with Warrior, Mage, Rogue and Paladin, with the player alive and the boss defeated. This is meaningful class coverage, but it does not prove full campaign completion, all boss mechanics, exploration, or visual recognition.
3. Keep the **Vollkorn MCP** as a no-secrets, disposable CI experiment only while its dependency advisories are unresolved. The existing allowlist, source-copy boundary, exact tool-registry assertion and byte-for-byte cleanup check remain mandatory.
4. If another external visual/editor runner is needed, test **godot-mcp-bridge v1.3.0** next in a separate disposable workflow. Verify the actual tool registry, Godot 4.7.2 behavior, headless/editor startup requirements, Android-independent project integrity, and cleanup before comparing it with Vollkorn. Do not copy its addon into the shipping project.
5. Keep **Godot MCP Native** and **Godot MCP Enhanced** out of the production project for now: the former has not shown recent maintenance in this snapshot; the latter has unresolved third-party license provenance despite the repository's MIT declaration.

No production game scripts, assets, project settings, autoloads, Android export settings or gameplay balance were changed by this follow-up. This section records an evaluation and does not approve any new runtime dependency.


## Source-level review: TomasLucasUTN/godot-mcp-bridge v1.3.0

Pinned release source reviewed on 2026-11-30: `TomasLucasUTN/godot-mcp-bridge@dcaed680bc3bb696fd423ad7a1ddadc94d4e019c`. GitHub snapshot: MIT, 17 stars, 3 forks, 1 open issue; latest push and v1.3.0 release were 2026-11-01.

### Compatibility and operating model
- Node.js >=18; the server talks to a **running Godot editor** through a local WebSocket addon (port 6505 by default). This is not a headless Godot MCP runner.
- README says Godot 4.5+ and claims CI coverage on Godot 4.5 and 4.7. Divslayer uses Godot 4.7.2, so the declared engine range is compatible, but that is not yet a Divslayer integration result.
- MIT license is present. Package dependencies include MCP SDK 1.30 and ws 8.18; dependency audit and a Divslayer live-editor test have not yet been run.

### Security finding that blocks unattended use
The source review of `mcp-server/src/index.ts` and `mcp-server/src/tools/index.ts` found that toolsets are **visibility groups, not an execution authorization boundary**:
- `GODOT_MCP_TOOLSETS` controls the names shown by `tools/list`.
- The source comment explicitly states that `executeToolCall` still executes any known tool regardless of whether its toolset is enabled.
- The default `core` set already includes mutating operations such as `create_scene`, `add_node`, `remove_node`, `set_node_properties`, `attach_script`, `edit_script`, `delete_file`, `run_scene` and `restart_editor`.
- The `runtime` set includes `game_eval`, `call_method_runtime` and `set_runtime_property`, in addition to input and observation tools. `game_eval` executes a GDScript snippet inside the running game.
- The project SECURITY.md says a process that completes the localhost WebSocket handshake can issue tool calls that write into the project and evaluate GDScript. An optional shared secret/project binding is available, but this does not convert toolset visibility into a per-tool authorization policy.

**Decision:** do not connect this server directly to an unattended agent or to a trusted production project. It is suitable for a developer-supervised local editor workflow, but not approved as the autonomous Divslayer QA runtime in its present form. A future disposable CI experiment would need a separate MCP proxy that enforces a positive per-tool allowlist at the actual `tools/call` boundary (not just `tools/list`), binds the addon to a disposable copy, uses a dedicated shared secret, and proves that a direct call to a hidden write/eval tool is rejected before reaching the editor. Do not copy the addon into Divslayer's production project for this test.

### Updated external-tool selection
- Keep the already-tested Vollkorn POC isolated: it enforces a narrow visible registry in the experiment, but its source-level dependency audit still has 41 advisories and its read-only metadata is not a filesystem sandbox.
- Do not use Godot MCP Bridge as a security substitute; its toolset groups are not ACLs.
- Keep the API-free offline player agent as the current no-cost QA path, and extend its real-gameplay matrix before adopting another privileged editor bridge.
