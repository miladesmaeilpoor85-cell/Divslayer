import { existsSync, readFileSync } from "node:fs";
import { isAbsolute, resolve, join } from "node:path";
import process from "node:process";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";
import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { CallToolRequestSchema, ListToolsRequestSchema } from "@modelcontextprotocol/sdk/types.js";

const EXPECTED_VERSION = process.env.GODOT_MCP_EXPECTED_VERSION ?? "4.3.0";
const SERVER_DIR = resolve(process.env.GODOT_MCP_SERVER_DIR ?? process.cwd());
const SERVER_ENTRY = join(SERVER_DIR, "dist", "cli.js");
const PROJECT_NAMES = new Set(["Divslayer", "Divslayer MCP Isolated Sandbox"]);
const GAME_ACTIONS = [
  "move_left", "move_right", "move_up", "move_down",
  "attack", "interact", "scroll", "block", "sneak", "shove",
  "dodge", "potion", "skill1", "skill2", "ult", "mana",
  "ui_accept", "ui_cancel", "ui_left", "ui_right", "ui_up", "ui_down",
];
// Raw keyboard events are restricted to controls already used by Divslayer's InputMap.
const GAME_KEYS = new Set([
  "a", "d", "w", "s", "space", "j", "k", "c", "n", "e", "q",
  "shift", "1", "l", "x", "2", "i", "r", "3", "u", "t", "z",
  "ctrl", "b", "f", "h",
]);

if (!existsSync(SERVER_ENTRY)) {
  throw new Error(`Pinned Godot MCP server entry was not found: ${SERVER_ENTRY}`);
}

function unwrap(result, toolName) {
  if (result?.isError) {
    const message = (result.content ?? []).map((item) => item.text ?? "").join("\n");
    throw new Error(`${toolName} failed: ${message || "MCP tool returned an error"}`);
  }
  if (result?.structuredContent !== undefined) return result.structuredContent;
  const text = (result?.content ?? [])
    .filter((item) => item.type === "text")
    .map((item) => item.text)
    .join("\n");
  try {
    return JSON.parse(text);
  } catch {
    return text;
  }
}

function fail(message) {
  throw new Error(message);
}

function assertPlainObject(value, label) {
  if (value === null || typeof value !== "object" || Array.isArray(value)) {
    fail(`${label} must be an object`);
  }
}

function assertOnlyKeys(value, allowed, label) {
  const extra = Object.keys(value).filter((key) => !allowed.has(key));
  if (extra.length > 0) fail(`${label} contains unsupported fields: ${extra.join(", ")}`);
}

function buildToolList(allowedActions) {
  const actionInput = {
    type: "object",
    properties: {
      action_name: { type: "string", enum: allowedActions },
      strength: { type: "number", minimum: 0, maximum: 1 },
      start_ms: { type: "integer", minimum: 0, maximum: 1000 },
      duration_ms: { type: "integer", minimum: 0, maximum: 1000 },
    },
    required: ["action_name"],
    additionalProperties: false,
  };
  return [
    {
      name: "player_controls",
      description: "List the human-style game controls available to the player agent. This reports only a fixed allowlist; it does not expose Godot internals.",
      inputSchema: { type: "object", properties: {}, additionalProperties: false },
    },
    {
      name: "player_game_control",
      description: "Freeze, inspect, or resume the running game clock. The agent cannot launch, stop, restart, or edit the project.",
      inputSchema: {
        type: "object",
        properties: { action: { type: "string", enum: ["freeze", "status", "thaw"] } },
        required: ["action"],
        additionalProperties: false,
      },
    },
    {
      name: "player_step",
      description: "Advance a short, bounded gameplay window with real named InputMap actions. Each call is at most 1000 ms or 60 frames. Inputs are allowlisted and can only contain action_name/strength/timing; no GDScript, arbitrary keys, script probes, or report expressions are accepted. Supply exactly one of duration_ms or frames.",
      inputSchema: {
        type: "object",
        properties: {
          duration_ms: { type: "integer", minimum: 1, maximum: 1000 },
          frames: { type: "integer", minimum: 1, maximum: 60 },
          inputs: { type: "array", items: actionInput, maxItems: 16 },
        },
        additionalProperties: false,
      },
    },
    {
      name: "player_key_step",
      description: "Press one or two allowlisted real keyboard keys (WASD and Divslayer's mapped combat keys) for up to one second. This sends actual keyboard events through Godot's InputMap; no raw keycodes, arbitrary text, scripts, or mouse controls are exposed.",
      inputSchema: {
        type: "object",
        properties: {
          keys: { type: "array", items: { type: "string", enum: [...GAME_KEYS] }, minItems: 1, maxItems: 2 },
          duration_ms: { type: "integer", minimum: 0, maximum: 1000 },
        },
        required: ["keys"],
        additionalProperties: false,
      },
    },
    {
      name: "player_observe",
      description: "Read a sanitized snapshot of visible entities' broad type and on-screen position. Node paths, groups, script state, hidden quest state, health, saves, and game-manager telemetry are removed.",
      inputSchema: { type: "object", properties: {}, additionalProperties: false },
    },
    {
      name: "player_screenshot",
      description: "Capture one screenshot of the running game for visual inspection. The screenshot is read-only.",
      inputSchema: { type: "object", properties: {}, additionalProperties: false },
    },
  ];
}

const upstreamTransport = new StdioClientTransport({
  command: process.execPath,
  args: [SERVER_ENTRY],
  cwd: SERVER_DIR,
  env: {
    ...process.env,
    GODOT_HOST: "127.0.0.1",
    GODOT_PORT: process.env.GODOT_PORT ?? "6550",
    GODOT_MCP_READ_ONLY: "0",
    GODOT_MCP_USAGE_LOG: "0",
  },
  stderr: "inherit",
});
const upstream = new Client(
  { name: "divslayer-player-agent-proxy-upstream", version: "1.0.0" },
  { capabilities: {} },
);

let proxyServer;
let isClosing = false;

async function callUpstream(name, args) {
  return await upstream.callTool({ name, arguments: args });
}

async function waitForCompatibleGodot(timeoutMs = 20000) {
  const deadline = Date.now() + timeoutMs;
  let latest = null;
  while (Date.now() < deadline) {
    latest = unwrap(
      await callUpstream("godot_project", { action: "addon_status" }),
      "godot_project addon_status",
    );
    const versionKnown =
      typeof latest?.addon_version === "string" &&
      latest.addon_version !== "" &&
      latest.addon_version !== "unknown";
    if (latest?.connected === true && versionKnown) {
      if (
        latest.server_version !== EXPECTED_VERSION ||
        latest.addon_version !== EXPECTED_VERSION ||
        latest.versions_match !== true ||
        latest.server_build?.stale === true
      ) {
        fail(
          `Refusing to expose player tools: incompatible/stale Godot MCP bridge. ` +
          `Expected ${EXPECTED_VERSION}; received server=${latest.server_version}, ` +
          `addon=${latest.addon_version}, versions_match=${latest.versions_match}, ` +
          `server_build_stale=${latest.server_build?.stale}.`,
        );
      }
      return latest;
    }
    await new Promise((resolveDelay) => setTimeout(resolveDelay, 250));
  }
  fail(`Refusing to expose player tools: Godot MCP handshake did not complete. Last status: ${JSON.stringify(latest)}`);
}

async function initialize() {
  await upstream.connect(upstreamTransport);
  // The MCP stdio server starts before its background WebSocket connection.
  // Wait for a completed, compatible addon handshake before issuing get_info;
  // otherwise an immediate tool call can race the asynchronous Godot connect.
  await waitForCompatibleGodot();
  const project = unwrap(
    await callUpstream("godot_project", { action: "get_info" }),
    "godot_project get_info",
  );
  const projectName = String(project?.name ?? "");
  if (!PROJECT_NAMES.has(projectName)) {
    fail(`Refusing to expose player tools to unapproved project: ${projectName || "unknown"}`);
  }

  // Project name alone is not a security boundary: a production project and
  // its disposable copy can share the same name. Require the harness/operator
  // to provide the exact absolute disposable-copy path, and fail closed when
  // it is missing or differs from the path reported by the live editor.
  const allowedProjectPath = process.env.GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH;
  if (!allowedProjectPath || !isAbsolute(allowedProjectPath)) {
    fail("GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH must be set to an absolute disposable-project path");
  }
  const actualProjectPath = resolve(String(project?.path ?? ""));
  const expectedProjectPath = resolve(allowedProjectPath);
  const pathsMatch = process.platform === "win32"
    ? actualProjectPath.toLowerCase() === expectedProjectPath.toLowerCase()
    : actualProjectPath === expectedProjectPath;
  if (!pathsMatch) {
    fail(
      `Refusing to expose player tools outside the approved disposable copy. ` +
      `Expected path=${expectedProjectPath}; connected path=${actualProjectPath || "unknown"}.`
    );
  }

  const markerPath = join(actualProjectPath, "player-agent-sandbox.json");
  if (!existsSync(markerPath)) {
    fail("Refusing to expose player tools: disposable-copy marker is missing");
  }
  let sandboxMarker;
  try {
    sandboxMarker = JSON.parse(readFileSync(markerPath, "utf8"));
  } catch {
    fail("Refusing to expose player tools: disposable-copy marker is invalid JSON");
  }
  if (
    sandboxMarker?.format_version !== 1 ||
    sandboxMarker?.purpose !== "disposable-player-agent-test-copy" ||
    sandboxMarker?.repository !== "miladesmaeilpoor85-cell/Divslayer" ||
    sandboxMarker?.project_name !== projectName
  ) {
    fail("Refusing to expose player tools: disposable-copy marker does not match this project");
  }

  // The probe exists only in the disposable MCP sandbox. It is never present in
  // a normal Divslayer project, so it cannot appear in a real play session.
  const allowedActions = [...GAME_ACTIONS];
  if (projectName === "Divslayer MCP Isolated Sandbox") {
    allowedActions.push("mcp_probe");
  }

  const toolList = buildToolList(allowedActions);
  proxyServer = new Server(
    {
      name: "divslayer-player-agent",
      title: "Divslayer Human-Input Player Agent Gateway",
      version: "1.0.0",
      description: "A fail-closed allowlist gateway for bounded human-style Divslayer playtesting.",
    },
    {
      capabilities: { tools: {} },
      instructions:
        "You are a player, not a developer or game debugger. Use only the exposed player tools. " +
        "Observe visible screens, make a decision, send a short bounded input step, then observe again. " +
        "Do not assume hidden quest, enemy, health, inventory, save, or objective state. " +
        "Use screenshots and visible UI; do not invent success. The harness controls game launch and stop. " +
        "You cannot execute scripts, inspect files, edit scenes, or call arbitrary Godot tools.",
    },
  );

  proxyServer.setRequestHandler(ListToolsRequestSchema, async () => ({ tools: toolList }));
  proxyServer.setRequestHandler(CallToolRequestSchema, async (request) => {
    const { name, arguments: args = {} } = request.params;
    try {
      assertPlainObject(args, `${name} arguments`);
      switch (name) {
        case "player_controls": {
          assertOnlyKeys(args, new Set(), "player_controls");
          const payload = {
            profile: "player",
            allowed_actions: allowedActions.filter((action) => !action.startsWith("ui_")),
            allowed_keyboard_keys: [...GAME_KEYS],
          };
          return {
            content: [{ type: "text", text: JSON.stringify(payload) }],
            structuredContent: payload,
          };
        }
        case "player_game_control": {
          assertOnlyKeys(args, new Set(["action"]), "player_game_control");
          if (!["freeze", "status", "thaw"].includes(args.action)) {
            fail("player_game_control.action must be freeze, status, or thaw");
          }
          return await callUpstream("godot_game_time", { action: args.action });
        }
        case "player_step": {
          assertOnlyKeys(args, new Set(["duration_ms", "frames", "inputs"]), "player_step");
          const hasDuration = Number.isInteger(args.duration_ms);
          const hasFrames = Number.isInteger(args.frames);
          if (hasDuration === hasFrames) {
            fail("Supply exactly one of duration_ms or frames");
          }
          if (hasDuration && (args.duration_ms < 1 || args.duration_ms > 1000)) {
            fail("duration_ms must be between 1 and 1000");
          }
          if (hasFrames && (args.frames < 1 || args.frames > 60)) {
            fail("frames must be between 1 and 60");
          }
          const inputs = args.inputs ?? [];
          if (!Array.isArray(inputs) || inputs.length > 16) {
            fail("inputs must be an array with at most 16 entries");
          }
          if (hasFrames && inputs.length > 0) {
            fail("Inputs require duration_ms; frame-only stepping cannot carry timed inputs");
          }
          for (let index = 0; index < inputs.length; index++) {
            const input = inputs[index];
            assertPlainObject(input, `inputs[${index}]`);
            assertOnlyKeys(
              input,
              new Set(["action_name", "strength", "start_ms", "duration_ms"]),
              `inputs[${index}]`,
            );
            if (!allowedActions.includes(input.action_name)) {
              fail(`inputs[${index}].action_name is not allowlisted`);
            }
            if (input.strength !== undefined && (typeof input.strength !== "number" || input.strength < 0 || input.strength > 1)) {
              fail(`inputs[${index}].strength must be between 0 and 1`);
            }
            const start = input.start_ms ?? 0;
            const duration = input.duration_ms ?? 0;
            if (!Number.isInteger(start) || start < 0 || start > args.duration_ms) {
              fail(`inputs[${index}].start_ms is outside the step window`);
            }
            if (!Number.isInteger(duration) || duration < 0 || duration > 1000 || start + duration > args.duration_ms) {
              fail(`inputs[${index}].duration_ms exceeds the step window`);
            }
          }
          const stepArgs = { action: "step" };
          if (hasDuration) stepArgs.duration_ms = args.duration_ms;
          if (hasFrames) stepArgs.frames = args.frames;
          if (inputs.length > 0) stepArgs.inputs = inputs;
          // Deliberately do not forward arbitrary fields such as GDScript
          // report expressions, step_until predicates, or custom paths.
          return await callUpstream("godot_game_time", stepArgs);
        }
        case "player_key_step": {
          assertOnlyKeys(args, new Set(["keys", "duration_ms"]), "player_key_step");
          if (!Array.isArray(args.keys) || args.keys.length < 1 || args.keys.length > 2) {
            fail("keys must contain one or two allowlisted keyboard keys");
          }
          for (const key of args.keys) {
            if (typeof key !== "string" || !GAME_KEYS.has(key)) {
              fail("keys contains a keyboard key that is not allowlisted");
            }
          }
          const duration = args.duration_ms ?? 0;
          if (!Number.isInteger(duration) || duration < 0 || duration > 1000) {
            fail("duration_ms must be an integer between 0 and 1000");
          }
          // The proxy emits actual key events, not direct Player method calls or a synthetic test action.
          return await callUpstream("godot_input", {
            action: "sequence",
            inputs: args.keys.map((key) => ({ key, duration_ms: duration })),
          });
        }
        case "player_observe": {
          assertOnlyKeys(args, new Set(), "player_observe");
          const raw = unwrap(
            await callUpstream("godot_runtime_state", {
              action: "digest",
              select: "visible",
              max_nodes: 80,
            }),
            "godot_runtime_state digest",
          );
          const entities = Array.isArray(raw?.entities)
            ? raw.entities.map((entity) => ({
                type: typeof entity?.type === "string" ? entity.type : "VisibleObject",
                position: entity?.pos && Number.isFinite(entity.pos.x) && Number.isFinite(entity.pos.y)
                  ? { x: entity.pos.x, y: entity.pos.y }
                  : null,
                rotation: Number.isFinite(entity?.rot) ? entity.rot : null,
              }))
            : [];
          const payload = { visible_entity_count: entities.length, entities };
          return {
            content: [{ type: "text", text: JSON.stringify(payload) }],
            structuredContent: payload,
          };
        }
        case "player_screenshot": {
          assertOnlyKeys(args, new Set(), "player_screenshot");
          return await callUpstream("godot_editor_read", {
            action: "screenshot_game",
            max_width: 640,
          });
        }
        default:
          fail(`Tool is not exposed by the player gateway: ${name}`);
      }
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      return { content: [{ type: "text", text: `Rejected by player-agent gateway: ${message}` }], isError: true };
    }
  });

  await proxyServer.connect(new StdioServerTransport());
  console.error(`Divslayer player-agent gateway ready for ${projectName}; exposed tools: ${toolList.map((tool) => tool.name).join(", ")}`);
}

async function shutdown() {
  if (isClosing) return;
  isClosing = true;
  try {
    if (proxyServer) await proxyServer.close();
  } catch {
    // Best-effort shutdown; the upstream client is closed below.
  }
  try {
    await upstream.close();
  } catch {
    // The parent harness owns cleanup if the upstream editor disconnected.
  }
}

process.on("SIGINT", () => void shutdown());
process.on("SIGTERM", () => void shutdown());

initialize().catch((error) => {
  console.error(error instanceof Error ? error.stack ?? error.message : String(error));
  void shutdown().finally(() => process.exit(1));
});
