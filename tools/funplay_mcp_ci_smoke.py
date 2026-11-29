#!/usr/bin/env python3
"""CI smoke for the isolated Funplay MCP plugin. Does not alter committed settings."""
from __future__ import annotations
import argparse, configparser, json, os, re, secrets, shutil, subprocess, sys, tempfile, time
import urllib.error, urllib.request
from pathlib import Path

BLOCKED = [
    "execute_code",
    "plan_script_refactor",
    "open_scene",
    "save_scene",
    "save_scene_as",
    "write_file",
    "create_script",
    "edit_script",
    "patch_script",
    "open_script",
    "enter_play_mode",
    "play_main_scene",
    "exit_play_mode",
    "simulate_action",
    "simulate_key_event",
    "simulate_mouse_button",
    "simulate_mouse_drag",
    "simulate_input_sequence",
    "set_time_scale",
    "request_script_reload",
    "log_message",
    "editor_undo",
    "editor_redo",
    "install_runtime_bridge",
    "remove_runtime_bridge",
    "query_runtime_node",
    "capture_runtime_view",
    "send_runtime_input",
    "generate_project_skills",
    "plan_asset_import",
    "wait_msec",
    "select_node",
    "select_file",
]

SAFE_TOOLS = {
    "get_project_info", "get_scene_info", "get_scene_tree", "get_selection",
    "map_project", "find_usages", "list_scenes",
    "list_files", "search_files", "file_exists", "read_file",
    "list_scripts",
    "get_play_state", "get_time_scale", "get_performance_snapshot",
    "analyze_scene_complexity", "get_console_logs",
    "validate_script", "get_script_errors",
    "list_tool_catalog", "funplay_help", "get_dashboard_status",
    "get_capability_status", "get_editor_protocol_status", "get_release_readiness",
    "get_undo_redo_status", "get_runtime_bridge_status", "get_runtime_events",
    "list_workflow_coverage", "get_project_skills_status",
    "list_project_features", "list_project_settings", "get_project_setting",
    "list_input_actions", "get_input_action", "list_autoloads",
    "assert_node_exists", "assert_node_property", "assert_signal_connected",
    "capture_editor_view", "get_node_info", "list_node_properties",
    "list_node_signals", "list_node_methods", "find_nodes",
}

def request(url: str, payload=None, token=None):
    data = None if payload is None else json.dumps(payload).encode()
    headers = {"Accept": "application/json"}
    if data is not None:
        headers["Content-Type"] = "application/json"
        headers["Host"] = url.split("//", 1)[-1].split("/", 1)[0]
    if token:
        headers["X-Funplay-MCP-Token"] = token
    req = urllib.request.Request(url, data=data, headers=headers, method="GET" if data is None else "POST")
    try:
        with urllib.request.urlopen(req, timeout=5) as res:
            return res.status, json.loads(res.read().decode())
    except urllib.error.HTTPError as err:
        raw = err.read().decode(errors="replace")
        try:
            return err.code, json.loads(raw)
        except json.JSONDecodeError:
            return err.code, {"body": raw}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project", default=".")
    args = parser.parse_args()
    godot = str(Path(args.godot).resolve())
    root = Path(args.project).resolve()
    project_file = root / "project.godot"
    original = project_file.read_text(encoding="utf-8")
    plugin_path = "res://addons/funplay_mcp/plugin.cfg"
    if plugin_path in original:
        raise RuntimeError("The committed project already registers the experimental plugin")

    home = Path(tempfile.mkdtemp(prefix="divslayer-funplay-ci-"))
    env = os.environ.copy()
    env.update({
        "HOME": str(home),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_CACHE_HOME": str(home / ".cache"),
        "GODOT_SILENCE_ROOT_WARNING": "1",
    })
    settings_dir = home / ".local/share/godot/app_userdata/Divslayer"
    settings_dir.mkdir(parents=True, exist_ok=True)
    settings_file = settings_dir / "funplay_mcp_settings.cfg"
    token = secrets.token_urlsafe(32)
    settings_file.write_text(
        "[server]\nenabled=true\nport=18765\nauth_token=\"" + token + "\"\ntool_profile=\"core\"\n"
        "debug_logging_enabled=false\nexecute_code_safety_checks_enabled=true\n\n"
        "[tools]\ndisabled=" + json.dumps(BLOCKED) + "\n",
        encoding="utf-8",
    )
    log_path = home / "godot-editor.log"
    proc = None
    result = {}
    try:
        project_file.write_text(
            original.rstrip() + '\n\n[editor_plugins]\nenabled=PackedStringArray("' + plugin_path + '")\n',
            encoding="utf-8",
        )
        with log_path.open("w+", encoding="utf-8") as log:
            proc = subprocess.Popen(
                [godot, "--headless", "--editor", "--path", str(root)],
                cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT,
            )
            deadline = time.monotonic() + 50
            while time.monotonic() < deadline and not settings_file.exists():
                if proc.poll() is not None:
                    raise RuntimeError("Godot editor exited before the MCP settings appeared")
                time.sleep(0.25)
            if not settings_file.exists():
                raise TimeoutError("MCP settings were not created")
            cfg = configparser.ConfigParser()
            cfg.read(settings_file, encoding="utf-8")
            token = cfg.get("server", "auth_token", fallback="").strip().strip('"')
            if not token:
                raise RuntimeError("No generated MCP auth token was persisted")

            port = 18765
            health = None
            candidates = (18765, 8765, 8766)
            deadline = time.monotonic() + 90
            while health is None and time.monotonic() < deadline:
                for candidate in candidates:
                    try:
                        code, body = request(f"http://127.0.0.1:{candidate}/health")
                        if code == 200 and body.get("name") == "Funplay MCP Server - Godot":
                            port, health = candidate, body
                            break
                    except Exception:
                        pass
                if health is not None:
                    break
                if proc.poll() is not None:
                    log.flush()
                    debug_log = log_path.read_text(encoding="utf-8", errors="replace")
                    raise RuntimeError(f"Godot editor exited with code {proc.returncode} before MCP startup.\n" + debug_log[-12000:])
                time.sleep(0.25)
            if health is None:
                log.flush()
                debug_log = log_path.read_text(encoding="utf-8", errors="replace")
                raise TimeoutError("MCP HTTP health endpoint did not start within 90 seconds.\n" + debug_log[-12000:])
            if not health.get("auth_required", False):
                raise RuntimeError("The MCP endpoint does not require authentication")

            endpoint = f"http://127.0.0.1:{port}/"
            unauthorized_status, _ = request(endpoint, {
                "jsonrpc": "2.0", "id": 1, "method": "tools/list", "params": {}
            })
            if unauthorized_status != 401:
                raise RuntimeError(f"Unauthenticated POST returned {unauthorized_status}, expected 401")

            code, initialized = request(endpoint, {
                "jsonrpc": "2.0", "id": 2, "method": "initialize",
                "params": {
                    "protocolVersion": "2025-11-25",
                    "capabilities": {},
                    "clientInfo": {"name": "Divslayer-CI-Smoke", "version": "1.0"},
                },
            }, token)
            if code != 200 or "result" not in initialized:
                raise RuntimeError(f"MCP initialize failed: {initialized}")

            code, listed = request(endpoint, {
                "jsonrpc": "2.0", "id": 3, "method": "tools/list", "params": {}
            }, token)
            tools = listed.get("result", {}).get("tools", []) if code == 200 else []
            names = {item.get("name") for item in tools}
            required = {"get_project_info", "get_scene_tree", "map_project", "read_file"}
            if required - names:
                raise RuntimeError(f"Missing read/diagnostic tools: {sorted(required - names)}")
            unexpected = sorted(names - SAFE_TOOLS)
            missing_safe = sorted(SAFE_TOOLS - names)
            if unexpected:
                raise RuntimeError(f"Non-allowlisted tools remain exposed: {unexpected}")
            if missing_safe:
                raise RuntimeError(f"Expected inspection tools are missing: {missing_safe}")
            if set(BLOCKED) & names:
                raise RuntimeError(f"Blocked mutating tools still exposed: {sorted(set(BLOCKED) & names)}")

            blocked_write_status, blocked_write = request(endpoint, {
                "jsonrpc": "2.0", "id": 6, "method": "tools/call",
                "params": {
                    "name": "write_file",
                    "arguments": {
                        "path": "res://__funplay_mcp_blocked_write_probe__.txt",
                        "content": "This file must never be written by the smoke test.",
                    },
                },
            }, token)
            blocked_write_error = "error" in blocked_write or bool(blocked_write.get("result", {}).get("isError", False))
            if blocked_write_status != 200 or not blocked_write_error:
                raise RuntimeError(f"Disabled write_file invocation was not rejected: {blocked_write}")
            if (root / "__funplay_mcp_blocked_write_probe__.txt").exists():
                raise RuntimeError("The disabled write_file tool created a probe file")

            blocked_exec_status, blocked_exec = request(endpoint, {
                "jsonrpc": "2.0", "id": 7, "method": "tools/call",
                "params": {"name": "execute_code", "arguments": {"code": "print('must not execute')"}},
            }, token)
            blocked_exec_error = "error" in blocked_exec or bool(blocked_exec.get("result", {}).get("isError", False))
            if blocked_exec_status != 200 or not blocked_exec_error:
                raise RuntimeError(f"Disabled execute_code invocation was not rejected: {blocked_exec}")

            code, read_result = request(endpoint, {
                "jsonrpc": "2.0", "id": 4, "method": "tools/call",
                "params": {
                    "name": "read_file",
                    "arguments": {"path": "res://README.md", "max_chars": 2000},
                },
            }, token)
            chunks = read_result.get("result", {}).get("content", [])
            read_text = "\n".join(str(x.get("text", "")) for x in chunks if isinstance(x, dict))
            if code != 200 or read_result.get("result", {}).get("isError") or "Divslayer" not in read_text:
                raise RuntimeError("Read-only MCP file inspection failed: " + json.dumps(read_result)[:2000])

            code, info = request(endpoint, {
                "jsonrpc": "2.0", "id": 5, "method": "tools/call",
                "params": {"name": "get_project_info", "arguments": {}},
            }, token)
            if code != 200 or info.get("result", {}).get("isError"):
                raise RuntimeError("Godot project information query failed: " + json.dumps(info)[:2000])

            result = {
                "success": True,
                "godot": subprocess.check_output([godot, "--version"], text=True).strip(),
                "auth_required": True,
                "unauthenticated_post_status": unauthorized_status,
                "tool_count": len(tools),
                "allowlisted_tool_count": len(SAFE_TOOLS),
                "blocked_write_probe": "PASS",
                "blocked_execute_probe": "PASS",
                "blocked_tools_absent": BLOCKED,
                "read_project_file": "PASS",
                "query_project_info": "PASS",
            }
    finally:
        if proc is not None and proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
        project_file.write_text(original, encoding="utf-8")
        logs = log_path.read_text(encoding="utf-8", errors="replace") if log_path.exists() else ""
        if re.search(r"SCRIPT ERROR:|Parse Error:|Failed to load script", logs):
            print(logs[-8000:], file=sys.stderr)
            raise RuntimeError("Godot emitted script load/parse errors")
        shutil.rmtree(home, ignore_errors=True)
    print(json.dumps(result, indent=2))
    if not result.get("success"):
        raise RuntimeError("Funplay MCP smoke did not complete successfully")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("Funplay MCP smoke failed:", exc, file=sys.stderr)
        raise
