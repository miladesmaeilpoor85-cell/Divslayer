#!/usr/bin/env node
import { spawn } from "node:child_process";
import { createHash } from "node:crypto";
import { createReadStream, existsSync, readFileSync, statSync } from "node:fs";
import { createInterface } from "node:readline";
import { setTimeout as delay } from "node:timers/promises";

const [serverPath, projectPath, godotPath, screenshotPath] = process.argv.slice(2);
if (![serverPath, projectPath, godotPath, screenshotPath].every(Boolean)) {
  throw new Error("Usage: node run_bounded_visual_session.mjs <server> <project> <godot> <screenshot>");
}
const projectFile = `${projectPath}/project.godot`;
const receiverFile = `${projectPath}/.mcp_input_receiver.gd`;
const sha256 = (path) => createHash("sha256").update(readFileSync(path)).digest("hex");
const originalProjectHash = sha256(projectFile);
const child = spawn(process.execPath, [serverPath], {
  env: {
    PATH: process.env.PATH,
    HOME: process.env.HOME,
    GODOT_PATH: godotPath,
    // Preserve the virtual X11 display created by xvfb-run for the Godot child.
    ...(process.env.DISPLAY ? { DISPLAY: process.env.DISPLAY } : {}),
    ...(process.env.XAUTHORITY ? { XAUTHORITY: process.env.XAUTHORITY } : {}),
    ...(process.env.XDG_RUNTIME_DIR ? { XDG_RUNTIME_DIR: process.env.XDG_RUNTIME_DIR } : {}),
    MCP_TOOLSETS: "process,project,interactive,analysis,screenshot",
    MCP_EXCLUDE_TOOLS: "launch_editor,run_project,call_method,evaluate_expression,execute_script,set_property,reset_scene,pause_game,subscribe_signals,get_signal_events,capture_screenshot,run_and_capture",
  },
  stdio: ["pipe", "pipe", "pipe"],
});
let nextId = 1;
let stdoutBuffer = "";
let stderr = "";
const pending = new Map();
const stdout = createInterface({ input: child.stdout });
stdout.on("line", (line) => {
  let message;
  try { message = JSON.parse(line); } catch { return; }
  if (message.id !== undefined && pending.has(message.id)) {
    const { resolve, reject, timer } = pending.get(message.id);
    clearTimeout(timer);
    pending.delete(message.id);
    if (message.error) reject(new Error(JSON.stringify(message.error)));
    else resolve(message.result);
  }
});
child.stderr.on("data", (chunk) => { stderr += chunk.toString(); });
child.on("exit", (code) => {
  for (const { reject, timer } of pending.values()) {
    clearTimeout(timer);
    reject(new Error(`MCP server exited (${code}): ${stderr.slice(-4000)}`));
  }
  pending.clear();
});
function request(method, params = {}, timeoutMs = 15000) {
  const id = nextId++;
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      pending.delete(id);
      reject(new Error(`Timed out waiting for ${method}`));
    }, timeoutMs);
    pending.set(id, { resolve, reject, timer });
    child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
  });
}
function notify(method, params = {}) {
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method, params }) + "\n");
}
async function callTool(name, args = {}, timeoutMs = 20000) {
  const result = await request("tools/call", { name, arguments: args }, timeoutMs);
  if (result?.isError) throw new Error(`Tool ${name} returned error: ${JSON.stringify(result.content)}`);
  return result;
}
let started = false;
let stopped = false;
try {
  const init = await request("initialize", {
    protocolVersion: "2025-03-26",
    capabilities: {},
    clientInfo: { name: "divslayer-bounded-visual-poc", version: "1.0.0" },
  });
  if (!init?.serverInfo?.name) throw new Error("MCP initialize response missing serverInfo");
  notify("notifications/initialized");
  const registry = await request("tools/list");
  const names = new Set((registry.tools ?? []).map((tool) => tool.name));
  for (const required of ["run_interactive", "send_key", "send_mouse_click", "find_nodes", "game_state", "game_screenshot", "get_runtime_errors", "stop_project"]) {
    if (!names.has(required)) throw new Error(`Required tool missing from live registry: ${required}`);
  }
  await callTool("run_interactive", { projectPath }, 30000);
  started = true;
  await delay(1200);
  let initialState;
  let startupDiagnostics = null;
  let lastStateError = null;
  for (let attempt = 0; attempt < 5; attempt += 1) {
    try {
      initialState = await callTool("game_state", {}, 5000);
      break;
    } catch (error) {
      lastStateError = error;
      await delay(1000);
    }
  }
  if (!initialState) {
    try {
      startupDiagnostics = await callTool("get_debug_output", { tail: 120 }, 5000);
    } catch (error) {
      startupDiagnostics = { error: error.message };
    }
    throw new Error(
      `Interactive game did not expose its TCP receiver after 5 attempts. ` +
      `Last state error: ${lastStateError?.message ?? "unknown"}. ` +
      `Godot output: ${JSON.stringify(startupDiagnostics?.content ?? startupDiagnostics)}`
    );
  }
  const titleScreenshotPath = screenshotPath.replace(/\.png$/i, "-title.png");
  const classScreenshotPath = screenshotPath.replace(/\.png$/i, "-classes.png");
  const capturePng = async (outputPath) => {
    let response;
    try {
      response = await callTool("game_screenshot", { outputPath }, 20000);
    } catch (error) {
      let diagnostics = { debug: null, runtimeErrors: null };
      try { diagnostics.debug = (await callTool("get_debug_output", { tail: 100 }, 10000)).content; }
      catch (debugError) { diagnostics.debug = { error: debugError.message }; }
      try { diagnostics.runtimeErrors = (await callTool("get_runtime_errors", { clear: false }, 10000)).content; }
      catch (runtimeError) { diagnostics.runtimeErrors = { error: runtimeError.message }; }
      throw new Error(`Screenshot failed at ${outputPath}: ${error.message}; diagnostics=${JSON.stringify(diagnostics).slice(0, 6000)}`);
    }
    if (!existsSync(outputPath) || statSync(outputPath).size < 1024) {
      throw new Error(`Screenshot output missing or unexpectedly small: ${outputPath}`);
    }
    const bytes = readFileSync(outputPath);
    if (bytes.subarray(0, 8).toString("hex") !== "89504e470d0a1a0a") {
      throw new Error(`Screenshot output is not a valid PNG: ${outputPath}`);
    }
    return { path: outputPath, bytes: statSync(outputPath).size, pngSignatureValid: true, response: response.content };
  };

  const titleScreenshot = await capturePng(titleScreenshotPath);
  // On the 854x400 title layout, the primary "New Game" button is centered at (640, 270).
  await callTool("send_mouse_click", { x: 640, y: 270, button: "left" });
  await delay(700);
  const classScreenshot = await capturePng(classScreenshotPath);
  // The RTL class-selection footer places the "Begin" button to the left of "Back".
  await callTool("send_mouse_click", { x: 350, y: 365, button: "left" });
  await delay(1800);
  const playerDiscovery = await callTool("find_nodes", { pattern: "*Player*" }, 10000);
  const playerDiscoveryText = JSON.stringify(playerDiscovery.content ?? playerDiscovery);
  if (!playerDiscoveryText.toLowerCase().includes("player")) {
    throw new Error(`New Game click did not expose a live Player node: ${playerDiscoveryText.slice(0, 2000)}`);
  }
  await callTool("send_key", { key: "right", pressed: true });
  await delay(250);
  await callTool("send_key", { key: "right", pressed: false });
  await delay(700);
  const gameplayScreenshot = await capturePng(screenshotPath);
  const finalState = await callTool("game_state");
  const runtimeErrors = await callTool("get_runtime_errors", { clear: false });
  const menuStop = await callTool("stop_project", {}, 20000);
  stopped = true;
  await delay(500);
  if (sha256(projectFile) !== originalProjectHash) {
    throw new Error("project.godot was not restored byte-for-byte after menu session");
  }
  if (existsSync(receiverFile)) {
    throw new Error("Temporary .mcp_input_receiver.gd remained after menu session");
  }

  // Start a second disposable session directly in a QA-only scene with the real,
  // unmodified Anvilward. This isolates combat visibility from menu navigation.
  await callTool("run_interactive", {
    projectPath,
    scene: "res://experiments/godot-mcp/mcp_combat_visual_scene.tscn",
  }, 30000);
  started = true;
  stopped = false;

  const responsePayload = (result, label) => {
    const raw = (result.content ?? []).find((part) => part.type === "text")?.text;
    if (!raw) throw new Error(`${label} returned no text payload`);
    try { return JSON.parse(raw); } catch (error) {
      throw new Error(`${label} returned invalid JSON: ${error.message}`);
    }
  };
  let combatBossDiscovery;
  let combatPlayerDiscovery;
  let bossNode = null;
  let playerNode = null;
  for (let attempt = 0; attempt < 8; attempt += 1) {
    await delay(350);
    combatBossDiscovery = await callTool("find_nodes", {
      pattern: "QA_Anvilward",
      typeFilter: "Node2D",
    }, 10000);
    combatPlayerDiscovery = await callTool("find_nodes", {
      pattern: "Player",
      typeFilter: "CharacterBody2D",
    }, 10000);
    const bossPayload = responsePayload(combatBossDiscovery, "Boss discovery");
    const playerPayload = responsePayload(combatPlayerDiscovery, "Player discovery");
    bossNode = (bossPayload.nodes ?? []).find((node) => node.name === "QA_Anvilward");
    playerNode = (playerPayload.nodes ?? []).find((node) =>
      node.name === "Player" && (node.groups ?? []).includes("player"));
    if (bossNode && playerNode) break;
  }
  if (!bossNode || !playerNode) {
    const debug = await callTool("get_debug_output", { tail: 100 }, 10000);
    throw new Error("Combat scene did not expose the expected live Player and Anvilward nodes. " +
      JSON.stringify({
        boss: combatBossDiscovery?.content ?? null,
        player: combatPlayerDiscovery?.content ?? null,
        debug: debug.content ?? debug,
      }).slice(0, 5000));
  }
  const combatInitialState = await callTool("game_state", {}, 10000);
  const combatEntryScreenshot = await capturePng(screenshotPath.replace(/\.png$/i, "-combat-entry.png"));
  // Observe promptly: the QA hero is deliberately left at its normal full-health
  // starting baseline, and the unmodified boss has 190 px of approach space.
  await delay(450);
  const combatTelegraphScreenshot = await capturePng(screenshotPath.replace(/\.png$/i, "-combat-observe.png"));

  // Bounded smoke inputs: approach, one normal attack press, then one dodge press.
  // This is an input-transport check, not an autonomous victory claim.
  await callTool("send_key", { key: "right", pressed: true });
  await delay(250);
  await callTool("send_key", { key: "right", pressed: false });
  await callTool("send_key", { key: "j", pressed: true });
  await delay(140);
  await callTool("send_key", { key: "j", pressed: false });
  await callTool("send_key", { key: "left", pressed: true });
  await delay(100);
  await callTool("send_key", { key: "k", pressed: true });
  await delay(140);
  await callTool("send_key", { key: "k", pressed: false });
  await callTool("send_key", { key: "left", pressed: false });
  await delay(250);
  const combatActionScreenshot = await capturePng(screenshotPath.replace(/\.png$/i, "-combat-inputs.png"));
  const combatFinalState = await callTool("game_state", {}, 10000);
  const combatRuntimeErrors = await callTool("get_runtime_errors", { clear: false });
  const combatDebugOutput = await callTool("get_debug_output", { tail: 100 }, 10000);
  const combatDebugText = JSON.stringify(combatDebugOutput.content ?? combatDebugOutput);
  if (!combatDebugText.includes("MCP_COMBAT_SCENE_READY") ||
      !combatDebugText.includes("MCP_COMBAT_SCENE_ENGAGED")) {
    throw new Error("Combat test bootstrap did not report its ready and engagement markers: " + combatDebugText.slice(-4000));
  }
  const combatStop = await callTool("stop_project", {}, 20000);
  stopped = true;
  await delay(500);
  if (sha256(projectFile) !== originalProjectHash) {
    throw new Error("project.godot was not restored byte-for-byte after combat session");
  }
  if (existsSync(receiverFile)) {
    throw new Error("Temporary .mcp_input_receiver.gd remained after combat session");
  }

  console.log(JSON.stringify({
    server: init.serverInfo,
    toolRegistryCount: names.size,
    project: projectPath,
    input: [
      "left-click New Game on the title screen at (640,270)",
      "left-click Begin on the RTL class-selection screen at (350,365)",
      "right key pressed and released in the live world",
    ],
    initialState: initialState.content,
    startupDiagnostics: startupDiagnostics?.content ?? null,
    playerDiscovery: playerDiscovery.content,
    finalState: finalState.content,
    screenshots: {
      title: titleScreenshot,
      classSelection: classScreenshot,
      gameplay: gameplayScreenshot,
    },
    runtimeErrors: runtimeErrors.content,
    menuStop: menuStop.content,
    combat: {
      bossDiscovery: combatBossDiscovery.content,
      playerDiscovery: combatPlayerDiscovery.content,
      initialState: combatInitialState.content,
      finalState: combatFinalState.content,
      debugOutput: combatDebugOutput.content,
      runtimeErrors: combatRuntimeErrors.content,
      screenshots: {
        entry: combatEntryScreenshot,
        observe: combatTelegraphScreenshot,
        afterInputs: combatActionScreenshot,
      },
      inputs: ["right 250ms", "attack key j 140ms", "dodge key k 140ms"],
      stop: combatStop.content,
    },
    cleanup: { projectGodotRestored: true, temporaryReceiverRemoved: true },
  }, null, 2));
} finally {
  if (started && !stopped && child.exitCode === null) {
    try { await callTool("stop_project", {}, 10000); } catch (error) {
      console.error("Cleanup stop_project failed:", error.message);
    }
  }
  child.stdin.end();
  if (child.exitCode === null) {
    child.kill("SIGTERM");
    await Promise.race([new Promise((resolve) => child.once("exit", resolve)), delay(3000)]);
    if (child.exitCode === null) child.kill("SIGKILL");
  }
}
