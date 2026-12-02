# Godot MCP v4.3.0 — isolated live-bridge experiment

**Status: draft experiment. This is not a production integration.**

This experiment evaluates [satelliteoflove/godot-mcp](https://github.com/satelliteoflove/godot-mcp) as a local bridge that lets an MCP-compatible AI client inspect a running Godot game, inject player input, control simulation time, and read structured runtime state.

## Upstream review (checked 2026-11-29)

- Repository: https://github.com/satelliteoflove/godot-mcp
- Pinned release: `godot-mcp-v4.3.0`
- Pinned source commit: `d25dfbb1684e890c4f24ec8e761126aa1e907c3d`
- License: MIT (upstream root LICENSE; retain its notice if code is ever redistributed)
- Popularity at review: 193 stars / 25 forks. These are discovery signals, not proof of quality.
- Last pushed: 2026-11-27
- Latest published release: v4.3.0, 2026-11-16
- Open issues at review: 0; two open pull requests (#418 and #419)
- Latest observed upstream CI runs on 2026-11-27: successful
- Requirements: Godot 4.5+ and Node.js 20+. Divslayer currently uses Godot 4.7.2.
- README surface: 21 MCP tools / 86 actions. The release includes server unit/schema tests, a wire-protocol smoke test, and an agentic evaluation harness.

## Why this candidate

The bridge exposes the operations needed for an agent to play and observe a game instead of relying on code inspection alone:

- `godot_input`: timed keyboard, named action, mouse and controller input injection
- `godot_game_time`: freeze, advance exact frames/milliseconds, or advance until a game-state predicate is true
- `godot_runtime_state`: read live entity values and custom `_mcp_state()` data as JSON
- `godot_editor_read`: editor logs, state and screenshots
- `godot_profiler`: runtime performance measurements

The deterministic clock is especially useful for reproducible combat checks: an agent can advance the game a known number of frames, issue dodge/attack input during that exact window, and inspect health, enemy phase, animation and position before deciding what to do next.

## Safety and privacy boundary

- The upstream addon and MCP server are staged **only in this disposable sandbox** during CI. No upstream source is copied into the active Divslayer project or committed to this repository.
- The experiment does not edit the production `project.godot`, scenes, scripts, save format, assets or Android export settings.
- The bridge binds to `127.0.0.1` by default. Do not expose it on a LAN or public interface.
- The MCP server's `--read-only` mode exposes observation tools only; it deliberately removes game-running and input-injection operations, so it cannot perform a playthrough.
- Full upstream mode is used only as a private child process of `player_agent_proxy.mjs`. The model-facing client does **not** connect to it and never receives its tool list.
- The player proxy exposes exactly five operations: `player_controls`, `player_game_control` (freeze/status/thaw only), `player_step` (short bounded steps), `player_key_step` (up to two allowlisted keyboard keys for one second), and `player_screenshot`. There is no `player_observe` or hidden entity/state interface; screenshots are the only observation surface.
- The proxy has no launch/stop/restart, project editing, scene/node/resource editing, raw Godot tool forwarding, shell, or filesystem operation. The test harness, not the agent, starts and stops the game.
- Project-name checking alone is not treated as isolation: before exposing any tools, the proxy requires `GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH` to be an explicit absolute path and compares it exactly with the live editor's project path. It also requires a matching `player-agent-sandbox.json` marker in that project root. A production project with the same name but a different path or without the marker is rejected.
- `player_step` accepts only an allowlisted `action_name`, optional numeric strength, and bounded timing. It rejects unknown fields and action names. The proxy never forwards the upstream `godot_game_time.step_until` predicate or its optional GDScript `report` expressions.
- The hidden execution surfaces were explicitly checked: full upstream mode includes `godot_exec`, editor/project mutation, and `godot_input.report` evaluates GDScript. The upstream denylist is an accident guard, **not a security boundary**. The proxy intentionally does not expose any of those surfaces.
- The CI session contains no LLM. It proves the tool gateway's allowlist and a deterministic input round-trip, not that an autonomous agent can complete the game.
- The proxy binds its upstream Godot connection to `127.0.0.1`; do not enable WSL/custom/LAN binding for agent runs.
- Run it against a disposable project copy, never the working project or valuable saves. The production Divslayer project is not loaded or edited by this PR.
- The local usage log is enabled by default and stays on the machine. The experiment sets `GODOT_MCP_USAGE_LOG=0`.
- The bridge itself is local and does not provide an LLM. Any model calls, data handling and token charges depend on the MCP client/agent connected to it.

## What CI verifies

1. The pinned upstream Node.js server builds.
2. Upstream unit/coverage and stdio protocol tests pass.
3. Godot 4.7.2 imports the addon inside the disposable sandbox.
4. MCP read-only mode omits input and editor-mutation tools.
5. The smoke client waits for the Godot WebSocket **and** a completed addon/server version handshake; `connected=true` by itself is not accepted.
6. The reported server and addon versions must both equal the pinned `4.3.0` release and `versions_match` must be `true`.
7. The local MCP client connects to the sandbox editor and reads project metadata.
8. The fixed smoke client injects a test action during a controlled game-time step and confirms that the running game's `_mcp_state()` reports the input.
9. The harness starts the sandbox game, closes its unrestricted client, then starts the model-facing allowlist proxy as a separate process.
10. The proxy refuses startup unless the live editor's absolute project path exactly matches the explicit disposable-copy path and a repository/purpose marker inside the copy validates.
11. The proxy exposes exactly five player tools, not the upstream `godot_*` tool list; CI tries raw `godot_exec`, GDScript `report`, and an unlisted input action and expects rejection.
12. The proxy successfully forwards bounded named actions and real allowlisted keyboard events; screenshot capture is the only model-visible observation channel. Only the test harness can stop the game.

This is a bridge integration test, **not** evidence that an agent can finish Divslayer or behave like a human player. No LLM is used in CI, no real Divslayer asset or save is loaded, and the smoke game is intentionally tiny and deterministic.

## CI result (2026-11-29)

Successful run: [Godot MCP isolated bridge experiment #46226112653](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46226112653).

- Both jobs passed: upstream build/unit/coverage/protocol and the Godot 4.7.2 live bridge probe.
- The smoke report records **13/13 assertions passed**.
- Read-only mode hid input injection, editor mutation, and in-game GDScript execution.
- The full session connected, read the Godot 4.7.2 sandbox project, started the game, advanced 253 ms / 137 frames with two input events, and observed `probe_hits: 1` from the running scene's `_mcp_state()`.
- The sandbox game stopped cleanly; no script/parse errors were found in the editor log.
- The evidence artifact is retained by GitHub until 2026-12-06.

**Version-handshake gate:** the smoke test distinguishes an open WebSocket from completion of the Godot addon handshake. It waits while metadata is `unknown` and fails on a real mismatch or unless both versions equal the pinned `4.3.0` and `versions_match=true`. The new proxy gate separately proves that a model-facing player client cannot call upstream developer tools.

**Important correction about real Divslayer input:** `project.godot` has no static keyboard `[input]` section, but the `Game` autoload calls `_setup_input()` from `_ready()` and dynamically registers the player's action names in `InputMap`. It maps movement to WASD/arrow keys and maps attack, dodge, potion, interact, skills, block, sneak, scroll and signature actions to keyboard keys. `player.gd` consumes those actions in its normal `_physics_process()` path. Therefore the named actions exposed by the proxy match an existing real keyboard input path; no replacement for the touch pad or new InputMap is required. The MCP smoke test has not yet exercised those actions in a live Divslayer copy: its successful input round-trip still uses the disposable sandbox's synthetic `mcp_probe`. The bridge does not fake touchscreen taps or invoke `player.attack()`/other game methods.

This pass validates the isolated bridge and security boundary. It does not yet prove actual Divslayer movement, combat, quests, any of the four player classes, saves, Android runtime input, or autonomous human-like completion.

## Promotion gates for Divslayer

Do not activate this addon in the production project until all of these are done in a disposable copy:

1. Verify the addon import and runtime bridge against the exact Divslayer Godot 4.7.2 project.
2. Use `player_agent_proxy.mjs` as the only model-facing gateway. It already blocks `godot_exec`, `type_text`, all editor/project mutation, arbitrary GDScript expressions, raw keys, shell and filesystem tools. Keep launch/stop under the test harness rather than the agent.
3. Launch the copied Divslayer project through the editor and inject the already-registered named keyboard actions. Verify actual hero movement, attack/charge, dodge, block and interaction through the visible game and screenshots. Do not replace the game's touch pad or call player methods directly from the agent.
4. Then test a bounded route through the actual village, forest, camp and boss arenas for Warrior, Mage, Rogue and Paladin.
5. Compare the agent's visual observations with test-harness assertions and capture per-stage screenshots/reports.
6. Confirm no writes to project settings, game files, assets or saves outside the disposable copy.
7. Measure run cost and reliability before deciding whether this should become a maintained developer tool.

## Reproduction

The workflow checks out the pinned upstream commit, downloads the project's exact Godot 4.7.2 build (SHA-256 verified), stages the addon into `experiments/godot-mcp/sandbox/addons/`, and runs the smoke client. Evidence is uploaded as a GitHub Actions artifact.

No production dependency is added by this experiment.


## Updated screenshot-only agent direction (2026-11-29)

The player gateway contract has since been tightened: **`player_observe` is not exposed**. The current five-tool allowlist is `player_controls`, `player_game_control`, `player_step`, `player_key_step`, and `player_screenshot`. The screenshot is the sole observation source; the proxy does not return entities, node paths, health, quest flags, or inventory telemetry.

A new vision-policy runner lives in `visual_player_agent.mjs`, with the strict JSON/action contract in `visual_agent_core.mjs` and offline validation tests in `visual_agent_core.test.mjs`. The model receives one screenshot at a time and may propose up to three actions; each action is capped at two keys and 1000 ms. Keys outside the project's fixed input allowlist and arbitrary fields are rejected. Completion is accepted only with explicit evidence visible on the screen.

The manual workflow `.github/workflows/divslayer-visual-player-agent.yml` builds a fresh disposable project copy, starts the editor, and lets the harness launch/stop the game. To run a live vision session, configure the repository Actions secret `OPENAI_API_KEY`, then dispatch that workflow with a class, start area, vision-capable model, and turn limit. The API secret is kept out of the child MCP process. The PR validation job runs the decision-contract unit tests without making external model calls.

**Not yet proven:** autonomous game completion, full map traversal, successful quest completion, reliable loot pickup, or Android touch interaction. Those require an actual live vision-agent run and inspection of its screenshots and report. The deterministic four-class input matrix remains a different test and must not be described as autonomous play.
