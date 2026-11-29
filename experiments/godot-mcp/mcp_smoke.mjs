import assert from "node:assert/strict";
import { mkdir, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import process from "node:process";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

const reportPath = process.env.GODOT_MCP_SMOKE_REPORT ?? "godot-mcp-smoke-report.json";
const expectedVersion = process.env.GODOT_MCP_EXPECTED_VERSION ?? "4.3.0";
const report = {
  upstream: "satelliteoflove/godot-mcp@d25dfbb1684e890c4f24ec8e761126aa1e907c3d",
  started_at: new Date().toISOString(),
  checks: [],
  error: null,
};

let readOnlyClient;
let fullClient;
let proxyClient;
let gameStarted = false;

function check(name, passed, details = null) {
  report.checks.push({ name, passed: Boolean(passed), details });
  console.log(`${passed ? "PASS" : "FAIL"} ${name}${details == null ? "" : ` — ${JSON.stringify(details)}`}`);
  assert.ok(passed, `${name}${details == null ? "" : `: ${JSON.stringify(details)}`}`);
}

function unwrap(result) {
  if (result?.isError) {
    throw new Error((result.content ?? []).map((item) => item.text ?? "").join("\n") || "MCP tool returned an error");
  }
  if (result?.structuredContent !== undefined) return result.structuredContent;
  const text = (result?.content ?? []).filter((item) => item.type === "text").map((item) => item.text).join("\n");
  try {
    return JSON.parse(text);
  } catch {
    return text;
  }
}

async function startClient(readOnly) {
  const env = {
    ...process.env,
    GODOT_HOST: "127.0.0.1",
    GODOT_PORT: "6550",
    GODOT_MCP_USAGE_LOG: "0",
    GODOT_MCP_READ_ONLY: readOnly ? "1" : "0",
  };
  const transport = new StdioClientTransport({
    command: process.execPath,
    args: ["dist/cli.js", ...(readOnly ? ["--read-only"] : [])],
    cwd: process.cwd(),
    env: Object.fromEntries(Object.entries(env).filter((entry) => typeof entry[1] === "string")),
    stderr: "inherit",
  });
  transport.onerror = (error) => console.error(`MCP transport error: ${error.stack ?? error.message}`);
  transport.onclose = () => console.error("MCP transport closed by child process");
  const client = new Client(
    { name: "divslayer-godot-mcp-isolated-smoke", version: "0.1.0" },
    { capabilities: {} },
  );
  console.log(`Starting pinned MCP server in ${process.cwd()} (readOnly=${readOnly})`);
  await client.connect(transport);
  console.log("MCP server handshake completed");
  return client;
}

async function call(client, name, args) {
  return unwrap(await client.callTool({ name, arguments: args }));
}

async function startProxyClient() {
  const proxyPath = process.env.GODOT_MCP_PLAYER_PROXY_PATH;
  const serverDir = process.env.GODOT_MCP_SERVER_DIR;
  assert.ok(proxyPath, "GODOT_MCP_PLAYER_PROXY_PATH must point to the allowlist proxy");
  assert.ok(serverDir, "GODOT_MCP_SERVER_DIR must point to the pinned upstream server");
  const env = {
    ...process.env,
    GODOT_HOST: "127.0.0.1",
    GODOT_PORT: "6550",
    GODOT_MCP_USAGE_LOG: "0",
    GODOT_MCP_EXPECTED_VERSION: expectedVersion,
    GODOT_MCP_SERVER_DIR: serverDir,
    GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH: resolve(
      process.env.GITHUB_WORKSPACE,
      "experiments/godot-mcp/sandbox",
    ),
  };
  const transport = new StdioClientTransport({
    command: process.execPath,
    args: [proxyPath],
    cwd: process.cwd(),
    env: Object.fromEntries(Object.entries(env).filter((entry) => typeof entry[1] === "string")),
    stderr: "inherit",
  });
  transport.onerror = (error) => console.error(`Player proxy transport error: ${error.stack ?? error.message}`);
  transport.onclose = () => console.error("Player proxy transport closed");
  const client = new Client(
    { name: "divslayer-player-proxy-smoke", version: "0.1.0" },
    { capabilities: {} },
  );
  console.log("Starting restricted Divslayer player-agent proxy");
  await client.connect(transport);
  return client;
}

async function waitForCompatibleAddon(client, timeoutMs = 20000) {
  const end = Date.now() + timeoutMs;
  const startedAt = Date.now();
  let lastStatus = null;
  while (Date.now() < end) {
    lastStatus = await call(client, "godot_project", { action: "addon_status" });

    // A WebSocket being OPEN is not proof that the Godot addon's version
    // handshake has completed. In particular, addon_status can briefly report
    // connected=true with addon_version=unknown while the handshake is pending.
    const addonVersion = lastStatus?.addon_version;
    const serverVersion = lastStatus?.server_version;
    const hasAddonVersion =
      typeof addonVersion === "string" &&
      addonVersion.trim() !== "" &&
      addonVersion !== "unknown";
    const hasServerVersion =
      typeof serverVersion === "string" &&
      serverVersion.trim() !== "" &&
      serverVersion !== "unknown";

    if (lastStatus?.connected === true && hasAddonVersion && hasServerVersion) {
      if (addonVersion !== serverVersion) {
        throw new Error(
          `Godot MCP version mismatch: addon=${addonVersion}, server=${serverVersion}. ` +
          `Expected both to be ${expectedVersion}. Last status: ${JSON.stringify(lastStatus)}`
        );
      }
      if (serverVersion !== expectedVersion || lastStatus.versions_match !== true) {
        throw new Error(
          `Godot MCP did not match the pinned release ${expectedVersion}. ` +
          `Last status: ${JSON.stringify(lastStatus)}`
        );
      }
      return { ...lastStatus, handshake_wait_ms: Date.now() - startedAt };
    }
    await delay(300);
  }
  throw new Error(
    `Timed out waiting for a completed, compatible Godot MCP version handshake. ` +
    `A WebSocket connection alone is insufficient. Last status: ${JSON.stringify(lastStatus)}`
  );
}

try {
  // First connect in read-only mode. It must not advertise input injection,
  // editor mutation, or in-game script execution.
  readOnlyClient = await startClient(true);
  const readOnlyTools = await readOnlyClient.listTools();
  const readOnlyNames = new Set(readOnlyTools.tools.map((tool) => tool.name));
  check("read_only_keeps_project_observation", readOnlyNames.has("godot_project"));
  check("read_only_hides_input_injection", !readOnlyNames.has("godot_input"));
  check("read_only_hides_editor_mutation", !readOnlyNames.has("godot_editor_edit"));
  check("read_only_hides_in_game_code_execution", !readOnlyNames.has("godot_exec"));
  await waitForCompatibleAddon(readOnlyClient);
  const readOnlyInfo = await call(readOnlyClient, "godot_project", { action: "get_info" });
  check("read_only_reads_sandbox_project", JSON.stringify(readOnlyInfo).includes("Divslayer MCP Isolated Sandbox"));
  await readOnlyClient.close();
  readOnlyClient = null;
  await delay(350);

  // The second session is driven by this fixed smoke script, not by an LLM.
  // It only calls project inspection, starting/stopping, timed input and state
  // observation; it never invokes godot_exec or any project-edit operation.
  fullClient = await startClient(false);
  const fullTools = await fullClient.listTools();
  const fullNames = new Set(fullTools.tools.map((tool) => tool.name));
  check("full_mode_exposes_player_input", fullNames.has("godot_input"));
  check("full_mode_exposes_deterministic_game_time", fullNames.has("godot_game_time"));
  check("full_mode_exposes_runtime_observation", fullNames.has("godot_runtime_state"));

  const status = await waitForCompatibleAddon(fullClient);
  check("server_version_matches_pinned_release", status.server_version === expectedVersion, {
    expected_version: expectedVersion,
    server_version: status.server_version,
    handshake_wait_ms: status.handshake_wait_ms,
  });
  check("addon_version_matches_pinned_release", status.addon_version === expectedVersion, {
    expected_version: expectedVersion,
    addon_version: status.addon_version,
  });
  check("version_handshake_completed_and_matched",
    status.connected === true &&
    status.versions_match === true &&
    status.addon_version === status.server_version, {
      addon_version: status.addon_version,
      server_version: status.server_version,
      versions_match: status.versions_match,
      handshake_wait_ms: status.handshake_wait_ms,
    });

  const info = await call(fullClient, "godot_project", { action: "get_info" });
  check("project_metadata_matches_sandbox", JSON.stringify(info).includes("Divslayer MCP Isolated Sandbox"), info);

  await call(fullClient, "godot_editor_edit", { action: "run", frozen: true });
  gameStarted = true;
  await delay(500);

  const step = await call(fullClient, "godot_game_time", {
    action: "step",
    duration_ms: 250,
    inputs: [{ action_name: "mcp_probe", duration_ms: 150 }],
  });
  check("controlled_game_time_step_completed", step?.completed === true || JSON.stringify(step).toLowerCase().includes("completed"), step);

  const digest = await call(fullClient, "godot_runtime_state", {
    action: "digest",
    select: "group",
    group: "mcp_watch",
  });
  const digestText = JSON.stringify(digest);
  const hitsMatch = digestText.match(/"probe_hits"\s*:\s*(\d+)/);
  const hits = hitsMatch ? Number(hitsMatch[1]) : 0;
  check("injected_input_reached_running_game", hits >= 1, { probe_hits: hits, digest });

  await call(fullClient, "godot_editor_edit", { action: "stop" });
  gameStarted = false;
  check("sandbox_game_stopped_cleanly", true);

  // The harness, not the agent, launches the game. The proxy must be the only
  // interface visible to the player agent while the game is running.
  await call(fullClient, "godot_editor_edit", { action: "run", frozen: true });
  gameStarted = true;
  await delay(500);
  await fullClient.close();
  fullClient = null;
  // The upstream Godot addon accepts one WebSocket client at a time. Let the
  // harness-owned MCP child finish its graceful shutdown and release that slot.
  await delay(750);

  proxyClient = await startProxyClient();
  const proxyTools = await proxyClient.listTools();
  const proxyNames = new Set(proxyTools.tools.map((tool) => tool.name));
  const expectedProxyNames = [
    "player_controls",
    "player_game_control",
    "player_step",
    "player_key_step",
    "player_observe",
    "player_screenshot",
  ];
  check(
    "player_proxy_exposes_only_the_six_player_tools",
    proxyNames.size === expectedProxyNames.length &&
      expectedProxyNames.every((name) => proxyNames.has(name)),
    [...proxyNames],
  );
  check(
    "player_proxy_hides_all_raw_godot_tools",
    [...proxyNames].every((name) => !name.startsWith("godot_")),
    [...proxyNames],
  );
  check(
    "player_proxy_has_no_launch_stop_or_project_edit_tools",
    !proxyNames.has("player_launch") &&
      !proxyNames.has("player_stop") &&
      !proxyNames.has("godot_editor_edit") &&
      !proxyNames.has("godot_exec"),
  );

  const stepSchema = proxyTools.tools.find((tool) => tool.name === "player_step")?.inputSchema;
  const stepProperties = stepSchema?.properties ?? {};
  const inputProperties = stepProperties.inputs?.items?.properties ?? {};
  check(
    "player_proxy_step_schema_excludes_code_and_raw_keys",
    !("report" in stepProperties) &&
      !("until" in stepProperties) &&
      !("code" in stepProperties) &&
      !("report" in inputProperties) &&
      !("key" in inputProperties),
    { step_properties: Object.keys(stepProperties), input_properties: Object.keys(inputProperties) },
  );
  const keySchema = proxyTools.tools.find((tool) => tool.name === "player_key_step")?.inputSchema;
  const keyProperties = keySchema?.properties ?? {};
  check(
    "player_proxy_key_step_uses_fixed_keyboard_allowlist",
    Array.isArray(keyProperties.keys?.items?.enum) &&
      keyProperties.keys.items.enum.includes("w") &&
      keyProperties.keys.items.enum.includes("d") &&
      !keyProperties.keys.items.enum.includes("f12") &&
      keyProperties.duration_ms?.maximum === 1000,
    { key_properties: Object.keys(keyProperties), key_allowlist: keyProperties.keys?.items?.enum },
  );
  check(
    "player_proxy_inputs_are_named_action_only",
    ["action_name", "strength", "start_ms", "duration_ms"].every((key) => key in inputProperties) &&
      inputProperties.action_name?.enum?.includes("mcp_probe") === true &&
      inputProperties.action_name?.enum?.includes("move_left") === true,
    inputProperties,
  );

  const controls = await call(proxyClient, "player_controls", {});
  check(
    "player_controls_exposes_only_player_level_controls",
    controls?.profile === "player" &&
      !("project_path" in controls) &&
      !("project_name" in controls) &&
      !("sandbox_marker_verified" in controls) &&
      Array.isArray(controls?.allowed_actions) &&
      controls.allowed_actions.includes("mcp_probe") &&
      Array.isArray(controls?.allowed_keyboard_keys) &&
      controls.allowed_keyboard_keys.includes("w"),
    controls,
  );

  const forbiddenExec = await proxyClient.callTool({
    name: "godot_exec",
    arguments: { code: "OS.execute('whoami', [], [])" },
  });
  check("player_proxy_rejects_raw_godot_exec", forbiddenExec.isError === true);

  const forbiddenReport = await proxyClient.callTool({
    name: "player_step",
    arguments: {
      duration_ms: 250,
      inputs: [{ action_name: "mcp_probe", duration_ms: 150 }],
      report: ["OS.execute('whoami', [], [])"],
    },
  });
  check("player_proxy_rejects_gdscript_report_injection", forbiddenReport.isError === true);

  const forbiddenAction = await proxyClient.callTool({
    name: "player_step",
    arguments: { duration_ms: 250, inputs: [{ action_name: "not_a_game_action" }] },
  });
  check("player_proxy_rejects_unlisted_input_actions", forbiddenAction.isError === true);

  const forbiddenKey = await proxyClient.callTool({
    name: "player_key_step",
    arguments: { keys: ["f12"], duration_ms: 100 },
  });
  check("player_proxy_rejects_unlisted_keyboard_keys", forbiddenKey.isError === true);

  await call(proxyClient, "player_game_control", { action: "freeze" });
  const proxyStep = await call(proxyClient, "player_step", {
    duration_ms: 250,
    inputs: [{ action_name: "mcp_probe", duration_ms: 150 }],
  });
  check(
    "player_proxy_forwards_bounded_real_input",
    proxyStep?.completed === true &&
      proxyStep?.events_fired >= 1 &&
      proxyStep?.frozen === true,
    proxyStep,
  );

  const observation = await call(proxyClient, "player_observe", {});
  check(
    "player_proxy_observes_visible_runtime_only",
    observation !== null &&
      typeof observation === "object" &&
      Array.isArray(observation.entities) &&
      observation.entities.every((entity) =>
        !("path" in entity) && !("groups" in entity) && !("state" in entity)
      ),
    observation,
  );

  const screenshot = await proxyClient.callTool({
    name: "player_screenshot",
    arguments: {},
  });
  check(
    "player_proxy_forwards_read_only_game_screenshot",
    screenshot.isError !== true &&
      (screenshot.content ?? []).some((part) => part.type === "image"),
    (screenshot.content ?? []).map((part) => part.type),
  );

  await proxyClient.close();
  proxyClient = null;

  // Only the fixed test harness reconnects with the upstream full client to stop
  // the game. The player-facing proxy deliberately has no stop operation.
  fullClient = await startClient(false);
  await waitForCompatibleAddon(fullClient);
  await call(fullClient, "godot_editor_edit", { action: "stop" });
  gameStarted = false;
  check("test_harness_stops_game_outside_player_proxy", true);
} catch (error) {
  report.error = error instanceof Error ? error.stack ?? error.message : String(error);
  console.error(report.error);
  process.exitCode = 1;
} finally {
  if (fullClient && gameStarted) {
    try {
      await call(fullClient, "godot_editor_edit", { action: "stop" });
    } catch (error) {
      report.cleanup_error = String(error);
    }
  }
  for (const client of [proxyClient, fullClient, readOnlyClient]) {
    if (client) {
      try {
        await client.close();
      } catch {
        // The server process may already have exited after a failed handshake.
      }
    }
  }
  proxyClient = null;
  fullClient = null;
  readOnlyClient = null;
  if (gameStarted) {
    try {
      // Reconnect with a fresh harness-owned client after closing any possibly
      // stale MCP transport. The player proxy never receives a stop operation.
      const cleanupClient = await startClient(false);
      await waitForCompatibleAddon(cleanupClient);
      await call(cleanupClient, "godot_editor_edit", { action: "stop" });
      await cleanupClient.close();
      gameStarted = false;
    } catch (error) {
      report.cleanup_error = String(error);
    }
  }
  report.finished_at = new Date().toISOString();
  await mkdir(dirname(reportPath), { recursive: true });
  await writeFile(reportPath, JSON.stringify(report, null, 2) + "\n", "utf8");
  console.log(`GODOT_MCP_SMOKE_REPORT ${JSON.stringify(report)}`);
}
