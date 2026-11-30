import { readFileSync } from "node:fs";

const raw = readFileSync(process.argv[2], "utf8");
let payload;
try { payload = JSON.parse(raw); }
catch (error) {
  console.error("Inspector did not return valid JSON:", error.message);
  process.exit(1);
}
function findTools(value, seen = new Set()) {
  if (!value || typeof value !== "object" || seen.has(value)) return null;
  seen.add(value);
  if (Array.isArray(value.tools) && value.tools.every((tool) => tool && typeof tool.name === "string")) return value.tools;
  for (const child of Object.values(value)) {
    const found = findTools(child, seen);
    if (found) return found;
  }
  return null;
}
const tools = findTools(payload);
if (!tools) {
  console.error("Could not locate an MCP tools array in Inspector output.");
  process.exit(1);
}
const actual = new Set(tools.map((tool) => tool.name));
const expected = new Set([
  "get_debug_output", "stop_project", "get_godot_version", "list_projects", "get_project_info",
  "run_interactive", "send_input", "game_state", "find_nodes", "game_screenshot",
  "send_key", "send_mouse_click", "send_mouse_motion", "send_mouse_drag",
  "wait_for_signal", "wait_for_node", "get_performance_metrics", "get_runtime_errors",
  "send_key_sequence", "send_joypad_button", "send_joypad_motion",
  "get_scene_insights", "get_node_insights"
]);
const forbidden = [
  "call_method", "evaluate_expression", "execute_script", "set_property",
  "reset_scene", "pause_game", "subscribe_signals", "get_signal_events",
  "launch_editor", "run_project", "capture_screenshot", "run_and_capture",
  "write_script", "validate_script", "create_scene", "add_node", "remove_node",
  "set_node_properties", "attach_script", "export_project", "install_asset",
  "manage_autoloads", "edit_project_settings"
];
const unexpected = [...actual].filter((name) => !expected.has(name));
const missing = [...expected].filter((name) => !actual.has(name));
const exposedForbidden = forbidden.filter((name) => actual.has(name));
console.log(JSON.stringify({ count: actual.size, tools: [...actual].sort(), unexpected, missing, exposedForbidden }, null, 2));
if (unexpected.length || missing.length || exposedForbidden.length) {
  console.error("Restricted MCP tool registry did not match the reviewed allowlist.");
  process.exit(1);
}
