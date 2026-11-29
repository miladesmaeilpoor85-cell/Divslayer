# Third-party Godot tools audit — 29 November 2026

This document records repository reuse decisions for Divslayer. Popularity metrics are discovery signals, not proof of code quality, security or compatibility.

## Candidate status

| Project | Stars / forks | Last push | Open issues | License | Release / engine fit | Decision |
|---|---:|---|---:|---|---|---|
| Funplay MCP for Godot | 59 / 6 | 10 Oct 2026 | 0 | MIT | v0.10.1; README says Godot 4.2+, its CI uses 4.6.3; must verify on 4.7.2 | Isolated editor experiment |
| Dialogue Manager | 4,012 / 293 | 25 Nov 2026 | 2 | MIT | v4.2.0 for Godot 4.7 | Godot 4.7.2 smoke passed in PR #75; no integration yet; keep current dialogue UI |
| LimboAI | 3,148 / 160 | 28 Nov 2026 | 61 | MIT | v1.8.1 release; README currently says supported Godot 4.6 | Not selected until 4.7.2 and Android GDExtension compatibility are proved |
| GUT | 2,798 / 157 | 18 Aug 2026 | 83 | Not confirmed in this audit | 9.7.1 branch/tag supports Godot 4.7.x | Not selected; Divslayer already has an extensive in-house GDScript CI suite |

## Why Funplay MCP is being tested

Divslayer currently has its own test scripts, four-shard Godot CI, Android QA export, a custom player journey agent, project scripts and art validation. It does not have the same integrated editor-side MCP control surface. Funplay offers editor scene/script inspection, project mapping, diagnostics, runtime input simulation, screenshots and client configuration. It is not a game-runtime feature and should never be bundled as gameplay functionality.

The upstream snapshot is pinned at ec595d2d9b3e664bf7d15064f140f121c07e7d97 (v0.10.1). Source and MIT license are kept under experiments/godot-tools/funplay-mcp/, outside Godot's active addons directory.

## Security and integration boundaries

- The HTTP server binds to loopback and authenticates POST calls with a generated token.
- The upstream execute_code guard is a heuristic source-text deny-list, not a security sandbox. This experiment disables the tool rather than trusting that guard.
- The upstream core profile is not read-only: it also contains scene/script saving and editing, project/input settings mutations, runtime input, and editor-node changes. The smoke configuration disables all 33 non-inspection core tools and enforces a 45-tool inspection/diagnostics allowlist; CI fails closed if any unexpected tool is exposed.
- Plugin registration is transient in CI; the committed project.godot is not enabled for MCP.
- No game scripts, scenes, art, gameplay autoloads, export presets or APK settings are modified.
- All changes are isolated on experiment/funplay-mcp-isolated-20261129; no merge to main is performed by this experiment.

## Remaining gates

1. Pass the Godot 4.7.2 editor/MCP smoke test: token required, unauthenticated POST rejected, read-only project inspection succeeds and high-risk tools are absent.
2. Review editor logs for script-load errors and inspect generated test output.
3. Test the actual supported MCP client handshake and Codex interoperability in a controlled editor session.
4. Only then consider a separate human-reviewed test on a disposable working copy. Keep the tool disabled in production exports.
5. Evaluate Dialogue Manager independently against Divslayer's Persian/English dialogue, quest-choice, portrait and save-state behavior. No dialogue addon has been integrated in this PR.
