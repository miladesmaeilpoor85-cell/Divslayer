# Funplay MCP — isolated vendor snapshot

Upstream repository: https://github.com/FunplayAI/funplay-godot-mcp

Pinned upstream commit: ec595d2d9b3e664bf7d15064f140f121c07e7d97

Release: v0.10.1, published 10 October 2026.

License: MIT. The complete upstream LICENSE is stored beside the addon.

This snapshot is for an editor-only experiment. It is not stored under the active Godot addons directory.

The upstream README advertises 129 tools. Its CI uses Godot 4.6.3, so upstream CI alone does not establish compatibility with Divslayer's Godot 4.7.2. The experiment workflow downloads and verifies the official Godot 4.7.2 editor before booting the plugin in a temporary editor session.

## Security notes

1. The HTTP transport binds to 127.0.0.1, not 0.0.0.0.
2. POST requests require a generated/persisted token; host, origin and referer checks accept loopback hosts only.
3. execute_code is arbitrary GDScript execution. Its safety layer is a string/substring deny-list, not a sandbox; passing safety_checks=false bypasses it. Divslayer's experiment config disables execute_code outright.
4. The upstream core profile is not read-only: it includes script creation/editing, scene saving, project-setting changes, input-map changes, runtime input, and editor node mutations. This experiment disables all 33 non-inspection core tools and exposes only a 45-tool inspection/diagnostics allowlist; CI fails if any non-allowlisted tool appears.
5. The editor plugin is never registered in the committed project.godot. CI temporarily enables it, uses a disposable HOME and restores the original project file afterwards.
6. Runtime bridge installation, Android export and gameplay code are not changed. No files from this experiment are copied into the game's APK by the experiment workflow.

## Promotion gate

Keep this vendor snapshot isolated until the Godot 4.7.2 smoke workflow passes. Any future local use should remain editor-only, use the core profile, retain the blocked-tool list and be performed on a separate Git branch with backups. Passing this smoke test does not authorize merging this plugin to main or prove full Codex/agent workflow usability.
