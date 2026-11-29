import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { mkdir, writeFile } from "node:fs/promises";
import { resolve, join } from "node:path";
import process from "node:process";
import { setTimeout as delay } from "node:timers/promises";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

const serverDir = resolve(process.env.GODOT_MCP_SERVER_DIR ?? process.cwd());
const proxyPath = resolve(process.env.GODOT_MCP_PLAYER_PROXY_PATH ?? join(serverDir, "divslayer-player-agent-proxy.mjs"));
const copyPath = resolve(process.env.DIVSLAYER_PLAYER_COPY_PATH ?? "");
const expectedVersion = process.env.GODOT_MCP_EXPECTED_VERSION ?? "4.3.0";
const outDir = resolve(process.env.DIVSLAYER_PLAYER_REPORT_DIR ?? "divslayer-live-player-report");
const classes = ["warrior", "mage", "rogue", "paladin"];
const report = {
  test_kind: "deterministic restricted-input playtest; no LLM/autonomous visual reasoning",
  project_copy: copyPath,
  upstream: "satelliteoflove/godot-mcp@d25dfbb1684e890c4f24ec8e761126aa1e907c3d",
  expected_addon_version: expectedVersion,
  started_at: new Date().toISOString(),
  sessions: [],
  screenshots: [],
  errors: [],
};

assert.ok(copyPath && copyPath !== "/", "DIVSLAYER_PLAYER_COPY_PATH must be an explicit disposable-copy path");
await mkdir(outDir, { recursive: true });

function unwrap(result, label) {
  if (result?.isError) {
    const message = (result.content ?? []).map((item) => item.text ?? "").join("\n");
    throw new Error(label + " failed: " + (message || "MCP tool returned an error"));
  }
  if (result?.structuredContent !== undefined) return result.structuredContent;
  const text = (result?.content ?? []).filter((item) => item.type === "text").map((item) => item.text).join("\n");
  try { return JSON.parse(text); } catch { return text; }
}

function transportFor(args, cwd, env) {
  return new StdioClientTransport({
    command: process.execPath,
    args,
    cwd,
    env: Object.fromEntries(Object.entries(env).filter((entry) => typeof entry[1] === "string")),
    stderr: "inherit",
  });
}

async function startUpstreamHarness() {
  const env = {
    ...process.env,
    GODOT_HOST: "127.0.0.1",
    GODOT_PORT: "6550",
    GODOT_MCP_READ_ONLY: "0",
    GODOT_MCP_USAGE_LOG: "0",
  };
  const transport = transportFor(["dist/cli.js"], serverDir, env);
  const client = new Client({ name: "divslayer-live-copy-harness", version: "1.0.0" }, { capabilities: {} });
  await client.connect(transport);
  const until = Date.now() + 25000;
  let status = null;
  while (Date.now() < until) {
    status = unwrap(await client.callTool({ name: "godot_project", arguments: { action: "addon_status" } }), "addon_status");
    if (status?.connected === true && status?.addon_version && status.addon_version !== "unknown") {
      assert.equal(status.server_version, expectedVersion);
      assert.equal(status.addon_version, expectedVersion);
      assert.equal(status.versions_match, true);
      return client;
    }
    await delay(250);
  }
  await client.close().catch(() => {});
  throw new Error("Godot MCP addon handshake did not finish: " + JSON.stringify(status));
}

async function harnessAction(action, args = {}) {
  const client = await startUpstreamHarness();
  try {
    return unwrap(await client.callTool({ name: "godot_editor_edit", arguments: { action, ...args } }), "godot_editor_edit " + action);
  } finally {
    await client.close();
  }
}

async function startRestrictedAgent() {
  const env = {
    ...process.env,
    GODOT_HOST: "127.0.0.1",
    GODOT_PORT: "6550",
    GODOT_MCP_USAGE_LOG: "0",
    GODOT_MCP_EXPECTED_VERSION: expectedVersion,
    GODOT_MCP_SERVER_DIR: serverDir,
    GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH: copyPath,
  };
  const transport = transportFor([proxyPath], serverDir, env);
  const client = new Client({ name: "divslayer-restricted-player-agent", version: "1.0.0" }, { capabilities: {} });
  await client.connect(transport);
  const tools = await client.listTools();
  const names = tools.tools.map((tool) => tool.name).sort();
  assert.deepEqual(names, ["player_controls", "player_game_control", "player_key_step", "player_screenshot", "player_step"].sort());
  return client;
}

async function agentCall(client, name, args = {}) {
  return unwrap(await client.callTool({ name, arguments: args }), name);
}

async function capture(client, tag) {
  const raw = await client.callTool({ name: "player_screenshot", arguments: {} });
  if (raw?.isError) throw new Error("player_screenshot failed");
  let saved = 0;
  const sha256 = [];
  for (const [index, item] of (raw?.content ?? []).entries()) {
    if (item.type !== "image" || typeof item.data !== "string") continue;
    const bytes = Buffer.from(item.data, "base64");
    const filename = tag + "-" + (index + 1) + ".png";
    await writeFile(join(outDir, filename), bytes);
    report.screenshots.push(filename);
    sha256.push(createHash("sha256").update(bytes).digest("hex"));
    saved += 1;
  }
  if (saved === 0) throw new Error("player_screenshot returned no image content");
  return { saved, sha256, content_types: (raw?.content ?? []).map((item) => item.type) };
}

async function runAgentSession(cls, map) {
  const tag = cls + "-" + map;
  const scene = "res://player_agent_probe/" + tag + ".tscn";
  const session = { class: cls, map, scene, actions: [], screenshots: [] };
  await harnessAction("run", { scene_path: scene, frozen: true });
  let client = null;
  try {
    client = await startRestrictedAgent();
    const controls = await agentCall(client, "player_controls");
    assert.equal(controls?.profile, "player");
    assert.ok(Array.isArray(controls?.allowed_actions));
    assert.ok(Array.isArray(controls?.allowed_keyboard_keys));
    session.allowed_actions = controls.allowed_actions;

    const spawnCapture = await capture(client, tag + "-spawn");
    session.screenshots.push({ stage: "spawn", ...spawnCapture });
    session.initial_screenshot_hashes = spawnCapture.sha256;

    if (map === "village") {
      const walk = await agentCall(client, "player_step", {
        duration_ms: 650,
        inputs: [{ action_name: "move_right", duration_ms: 650 }],
      });
      assert.equal(walk?.completed, true);
      session.actions.push({ action: "move_right", duration_ms: 650, result: walk });
      session.screenshots.push({ stage: "approach-npc", ...(await capture(client, tag + "-npc-approach")) });

      const talk = await agentCall(client, "player_step", {
        duration_ms: 140,
        inputs: [{ action_name: "interact", duration_ms: 120 }],
      });
      assert.equal(talk?.completed, true);
      session.actions.push({ action: "interact", duration_ms: 120, result: talk });
      session.screenshots.push({ stage: "npc-interaction", ...(await capture(client, tag + "-npc-interaction")) });
    } else {
      const approach = await agentCall(client, "player_step", {
        duration_ms: 350,
        inputs: [{ action_name: "move_right", duration_ms: 350 }],
      });
      assert.equal(approach?.completed, true);
      session.actions.push({ action: "move_right", duration_ms: 350, result: approach });

      for (const [action, duration] of [["attack", 140], ["attack", 880], ["dodge", 140], ["block", 420]]) {
        const result = await agentCall(client, "player_step", {
          duration_ms: Math.max(duration + 40, 180),
          inputs: [{ action_name: action, duration_ms: duration }],
        });
        assert.equal(result?.completed, true);
        session.actions.push({ action, duration_ms: duration, result });
      }

      const abilities = ["skill1", "skill2", "ult", "shove", "potion"];
      const inputs = abilities.map((action, index) => ({
        action_name: action,
        start_ms: index * 190,
        duration_ms: 100,
      }));
      const result = await agentCall(client, "player_step", { duration_ms: 1000, inputs });
      assert.equal(result?.completed, true);
      session.actions.push({ action: "class_abilities_and_potion", inputs: abilities, result });
      session.screenshots.push({ stage: "combat-inputs", ...(await capture(client, tag + "-combat")) });
    }

    const finalCapture = await capture(client, tag + "-final");
    session.screenshots.push({ stage: "final", ...finalCapture });
    session.final_screenshot_hashes = finalCapture.sha256;
    session.observation_changed = JSON.stringify(session.initial_screenshot_hashes) !== JSON.stringify(session.final_screenshot_hashes);
    report.sessions.push(session);
  } finally {
    if (client) await client.close().catch(() => {});
    await harnessAction("stop").catch((error) => {
      session.stop_error = String(error);
    });
  }
}

try {
  for (const cls of classes) {
    await runAgentSession(cls, "village");
    await runAgentSession(cls, "forest");
  }
  report.finished_at = new Date().toISOString();
  report.summary = {
    sessions: report.sessions.length,
    classes,
    maps: ["village", "forest"],
    screenshots: report.screenshots.length,
    all_sessions_have_spawn_and_final_screenshots: report.sessions.every((s) => s.initial_screenshot_hashes?.length > 0 && s.final_screenshot_hashes?.length > 0),
    all_sessions_changed_visible_frame: report.sessions.every((s) => s.observation_changed),
    only_restricted_player_tools_exposed: true,
  };
} catch (error) {
  report.errors.push(String(error?.stack ?? error));
  report.finished_at = new Date().toISOString();
  await writeFile(join(outDir, "report.json"), JSON.stringify(report, null, 2));
  throw error;
} finally {
  await writeFile(join(outDir, "report.json"), JSON.stringify(report, null, 2));
}

assert.equal(report.sessions.length, 8, "Expected village + forest sessions for all four classes");
assert.ok(report.sessions.every((session) => session.allowed_actions.includes("interact") && session.allowed_actions.includes("attack")));
console.log("DIVSLAYER_LIVE_PLAYER_REPORT " + JSON.stringify(report.summary));
