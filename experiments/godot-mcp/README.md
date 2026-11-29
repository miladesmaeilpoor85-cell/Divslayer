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
- The fixed CI smoke client uses full mode only because it must inject one deterministic test input. No LLM or autonomous agent is connected to that session, and the script calls only a small, hard-coded set of operations.
- Full mode still advertises the upstream tool surface, including `godot_exec` (in-game GDScript execution), editor/project mutation, and other powerful tools. The upstream denylist is an accident guard, **not a security boundary**. A fixed client script is not a sandbox for a model. Do not give full mode directly to an autonomous player agent.
- Important hidden execution surface: `godot_input`'s optional `report` expressions are evaluated as GDScript. A future player-agent proxy must remove that field (and unneeded actions such as `type_text`) rather than forwarding the upstream input schema unchanged.
- Before any autonomous play session, put a separate MCP allowlist proxy in front of the server. Expose only narrowly validated input, deterministic game-time control, runtime-state observation, and screenshot capture. Do not expose `godot_exec`, scene/node/resource/editor mutation, arbitrary GDScript expressions, shell commands, or filesystem access to the agent. Run it against a disposable copy, not the working project or its saves.
- Keep the bridge bound to `127.0.0.1`; do not enable WSL/custom/LAN binding for agent runs.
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
8. The fixed smoke client launches the sandbox scene frozen, injects a test action during a controlled game-time step, and confirms that the running game's `_mcp_state()` reports the input.

This is a bridge integration test, **not** evidence that an agent can finish Divslayer or behave like a human player. No LLM is used in CI, no real Divslayer asset or save is loaded, and the smoke game is intentionally tiny and deterministic.

## CI result (2026-11-29)

Successful run: [Godot MCP isolated bridge experiment #46226112653](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46226112653).

- Both jobs passed: upstream build/unit/coverage/protocol and the Godot 4.7.2 live bridge probe.
- The smoke report records **13/13 assertions passed**.
- Read-only mode hid input injection, editor mutation, and in-game GDScript execution.
- The full session connected, read the Godot 4.7.2 sandbox project, started the game, advanced 253 ms / 137 frames with two input events, and observed `probe_hits: 1` from the running scene's `_mcp_state()`.
- The sandbox game stopped cleanly; no script/parse errors were found in the editor log.
- The evidence artifact is retained by GitHub until 2026-12-06.

**Version-handshake gate:** the smoke test now distinguishes the open WebSocket from completion of the Godot addon handshake. It polls while addon metadata is still `unknown`, but fails on a real mismatch or if the server/addon versions do not both equal the pinned `4.3.0`. This closes the earlier false-green gap where `connected=true` was incorrectly treated as proof of compatibility. The updated CI run must pass this new gate before the experiment can advance.

This pass validates only the isolated bridge. It does not yet test Divslayer maps, combat, quests, any of the four player classes, saves, mobile input, or autonomous human-like decision-making.

## Promotion gates for Divslayer

Do not activate this addon in the production project until all of these are done in a disposable copy:

1. Verify the addon import and runtime bridge against the exact Divslayer Godot 4.7.2 project.
2. Put an allowlist proxy between the agent and Godot MCP. Permit only narrowly validated player input (without the `report` GDScript expression field), bounded game-time control, runtime-state observation and screenshots. Keep `godot_exec`, `type_text`, all editor/project mutation, arbitrary script execution, shell and filesystem tools unavailable. Keep launch/stop under the test harness rather than the agent.
3. Run a bounded route through the actual village, forest, camp and boss arenas for Warrior, Mage, Rogue and Paladin.
4. Compare the agent's observations with the existing game-state assertions and capture the screenshots/reports.
5. Confirm no writes to project settings, game files, assets or saves outside the disposable copy.
6. Measure run cost and reliability before deciding whether this should become a maintained developer tool.

## Reproduction

The workflow checks out the pinned upstream commit, downloads the project's exact Godot 4.7.2 build (SHA-256 verified), stages the addon into `experiments/godot-mcp/sandbox/addons/`, and runs the smoke client. Evidence is uploaded as a GitHub Actions artifact.

No production dependency is added by this experiment.
