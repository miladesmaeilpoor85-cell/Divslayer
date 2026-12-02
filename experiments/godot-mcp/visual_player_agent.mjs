import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { mkdir, writeFile } from "node:fs/promises";
import { resolve, join } from "node:path";
import { pathToFileURL } from "node:url";
import { setTimeout as delay } from "node:timers/promises";
import process from "node:process";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";
import { PLAYER_TOOL_NAMES, extractScreenshot, normalizeVisionDecision, resolveVisionConfig, createVisionImagePart, repeatedInteractionRecoveryHint, interactionRecoveryMovement, shouldBlockRepeatedInteraction } from "./visual_agent_core.mjs";

const SERVER_DIR = resolve(process.env.GODOT_MCP_SERVER_DIR ?? process.cwd());
const SERVER_ENTRY = join(SERVER_DIR, "dist", "cli.js");
const PROXY_PATH = resolve(process.env.GODOT_MCP_PLAYER_PROXY_PATH ?? "");
const PROJECT_PATH = resolve(process.env.GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH ?? "");
const OUTPUT_DIR = resolve(process.env.DIVSLAYER_VISION_OUTPUT_DIR ?? "visual-agent-artifacts");
const VISION_CONFIG = resolveVisionConfig(process.env);
const API_KEY = VISION_CONFIG.apiKey;
const API_BASE = VISION_CONFIG.apiBase;
const MODEL = VISION_CONFIG.model;
const MAX_TURNS = Number.parseInt(process.env.DIVSLAYER_VISION_MAX_TURNS ?? "60", 10);
const GOAL = process.env.DIVSLAYER_AGENT_GOAL ??
  "Explore the current area as a human player, follow visible quest objectives, talk to NPCs, fight enemies, collect visible loot, and verify progress from the screen.";

const SYSTEM_PROMPT = [
  "You are an autonomous human-style player of Divslayer, a 2D fantasy action RPG inspired by Persian mythology.",
  "You are not a developer, debugger, game tester with hidden telemetry, or game master. You can only see the supplied screenshot.",
  "Choose exactly one cautious, short real keyboard action per turn, then verify its effect in the next screenshot. Never batch repeated interactions or multiple movement steps.",
  "Navigate using W/A/S/D. Interact or talk to nearby people and collect nearby objects with a brief E tap (100–180 ms), not a one-second hold. Try E once; if the next screenshot does not show dialogue or a visible interaction result, move closer to the NPC with WASD instead of repeating E. Attack with J or Space; dodge with K; block with C or N; use a potion with Q; use class skills with Shift, X, R, or the other visible mapped controls.",
  "Read dialogue and visible quest text. Advance dialogue only after reading it. Choose a dialogue option only when its meaning is visible.",
  "Explore visible exits and paths. In combat, approach carefully, attack when in range, evade visible threats, and use skills/potions when the screen suggests they are useful.",
  "Pick up loot only when it is visible and reachable. Do not claim that an item, enemy, NPC interaction, or quest succeeded unless the next screenshot confirms it.",
  "The screen is the only source of game state. Never invent health, inventory, enemy positions, quest flags, map coordinates, or hidden objectives.",
  "Return exactly one JSON object with every field present: goal, rationale, actions, done, completion_evidence. Never omit a field. If uncertain, done must be false and completion_evidence must be an empty string.",
  "Use the plural field actions as an array, not a singular action field. Example shape: {\"goal\":\"Move toward the visible gate\",\"rationale\":\"The path is open\",\"actions\":[{\"keys\":[\"w\"],\"duration_ms\":180}],\"done\":false,\"completion_evidence\":\"\"}.",
  "actions is an array with zero or one item only. Each turn may execute at most ONE action object. Each action object must contain exactly two fields: keys (one or two lowercase allowed key names) and duration_ms (80 to 1000). Never repeat E or any other key as a batch. Do not add explanation, confidence, labels, or other fields inside an action object. Allowed key names are w,a,s,d,space,j,k,c,n,e,q,shift,1,l,x,2,i,r,3,u,t,z,ctrl,b,f,h.",
  "When the screen is ambiguous, use a short observation-oriented movement or no action, then inspect the next screenshot. Never emit scripts, tool names, paths, code, or extra fields.",
  "Set done=true only if the screen explicitly shows the requested goal or a clear quest/game completion state. In that case actions must be empty and completion_evidence must describe visible text or a visible completion panel. When done=false, completion_evidence MUST be the empty string.",
].join(" ");

let playerClient = null;
let harnessClient = null;
let gameStarted = false;
const report = {
  agent: "screenshot-driven-vision-policy",
  observation_channel: "player_screenshot only",
  control_channel: "player_key_step only",
  model_provider: VISION_CONFIG.provider,
  model: MODEL,
  goal: GOAL,
  max_turns: MAX_TURNS,
  started_at: new Date().toISOString(),
  turns: [],
  screenshots: [],
  status: "starting",
  errors: [],
  invalid_model_responses: [],
};

function unwrap(result, label) {
  if (result?.isError) {
    const message = (result.content ?? []).filter((item) => item.type === "text").map((item) => item.text).join("\n");
    throw new Error(label + " failed: " + (message || "MCP tool returned an error"));
  }
  if (result?.structuredContent !== undefined) return result.structuredContent;
  const message = (result?.content ?? []).filter((item) => item.type === "text").map((item) => item.text).join("\n");
  try { return JSON.parse(message); } catch { return message; }
}

function createMcpClient(proxy) {
  const childProcessEnv = { ...process.env };
  // Keep the model API secret inside this agent process; the upstream MCP child
  // receives only the local bridge settings needed to connect to Godot.
  delete childProcessEnv.OPENAI_API_KEY;
  const env = Object.fromEntries(Object.entries({
    ...childProcessEnv,
    GODOT_HOST: "127.0.0.1",
    GODOT_PORT: process.env.GODOT_PORT ?? "6550",
    GODOT_MCP_USAGE_LOG: "0",
    GODOT_MCP_EXPECTED_VERSION: "4.3.0",
    GODOT_MCP_SERVER_DIR: SERVER_DIR,
    GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH: PROJECT_PATH,
  }).filter((entry) => typeof entry[1] === "string"));
  const transport = new StdioClientTransport({
    command: process.execPath,
    args: proxy ? [PROXY_PATH] : [SERVER_ENTRY],
    cwd: SERVER_DIR,
    env,
    stderr: "inherit",
  });
  const client = new Client(
    { name: proxy ? "divslayer-visual-player" : "divslayer-agent-harness", version: "1.0.0" },
    { capabilities: {} },
  );
  return client.connect(transport).then(() => client);
}

async function waitForAddon(client, timeoutMs = 25000) {
  const deadline = Date.now() + timeoutMs;
  let latest = null;
  while (Date.now() < deadline) {
    latest = unwrap(await client.callTool({
      name: "godot_project",
      arguments: { action: "addon_status" },
    }), "Godot MCP addon_status");
    if (latest?.connected === true && latest?.server_version === "4.3.0" &&
        latest?.addon_version === "4.3.0" && latest?.versions_match === true) return latest;
    await delay(250);
  }
  throw new Error("Godot MCP addon handshake timed out: " + JSON.stringify(latest));
}

async function harnessAction(action) {
  harnessClient = await createMcpClient(false);
  await waitForAddon(harnessClient);
  const project = unwrap(await harnessClient.callTool({
    name: "godot_project",
    arguments: { action: "get_info" },
  }), "project info");
  assert.equal(project?.name, "Divslayer", "Harness must connect to Divslayer");
  assert.equal(resolve(project?.path ?? ""), PROJECT_PATH, "Harness project path must be the disposable copy");
  if (action === "run") {
    unwrap(await harnessClient.callTool({
      name: "godot_editor_edit",
      arguments: { action: "run", frozen: false },
    }), "launch copied Divslayer");
    gameStarted = true;
  } else if (action === "stop") {
    unwrap(await harnessClient.callTool({
      name: "godot_editor_edit",
      arguments: { action: "stop" },
    }), "stop copied Divslayer");
    gameStarted = false;
  }
  await harnessClient.close();
  harnessClient = null;
}

async function connectPlayerProxy() {
  playerClient = await createMcpClient(true);
  const listed = await playerClient.listTools();
  const actual = listed.tools.map((item) => item.name).sort();
  const expected = [...PLAYER_TOOL_NAMES].sort();
  assert.deepEqual(actual, expected, "Only the five restricted player tools may be visible to the model");
  const controls = unwrap(await playerClient.callTool({
    name: "player_controls",
    arguments: {},
  }), "player_controls");
  assert.equal(controls?.profile, "player");
  assert.ok(Array.isArray(controls?.allowed_keyboard_keys));
  assert.ok(Array.isArray(controls?.allowed_actions));
}

async function takeScreenshot(turn) {
  const result = await playerClient.callTool({ name: "player_screenshot", arguments: {} });
  const image = extractScreenshot(result);
  const bytes = Buffer.from(image.base64, "base64");
  const filename = String(turn).padStart(3, "0") + "-screen." + (image.mime === "image/jpeg" ? "jpg" : image.mime === "image/webp" ? "webp" : "png");
  await writeFile(join(OUTPUT_DIR, filename), bytes);
  const record = {
    file: filename,
    sha256: createHash("sha256").update(bytes).digest("hex"),
    mime: image.mime,
  };
  report.screenshots.push(record);
  return { ...image, filename, sha256: record.sha256 };
}

async function askVisionModel(screenshot, turn) {
  const history = report.turns.slice(-5).map((item) => ({
    goal: item.decision.goal,
    rationale: item.decision.rationale,
    actions: item.decision.actions,
    done: item.decision.done,
  }));
  const recoveryHint = repeatedInteractionRecoveryHint(history);
  const baseMessages = [
    { role: "system", content: SYSTEM_PROMPT },
    ...(recoveryHint ? [{
      role: "system",
      content: "INTERACTION RECOVERY IS MANDATORY: Do not press E on this turn. You must select one short WASD movement that safely moves toward the visible NPC, or return an empty actions array when no safe direction is clear. Repeating E without a visible dialogue result is forbidden."
    }] : []),
    {
      role: "user",
      content: [
        { type: "text", text: "Player goal: " + GOAL + "\nTurn: " + turn + " of " + MAX_TURNS +
          "\nRecent visual-action history: " + JSON.stringify(history) +
          (recoveryHint ? "\n" + recoveryHint : "") +
          "\nCurrent screenshot SHA-256: " + screenshot.sha256 +
          "\nChoose at most ONE bounded player action from what is visible now. The game will be screenshotted again after that action." },
        createVisionImagePart(screenshot, VISION_CONFIG.provider),
      ],
    },
  ];

  // A malformed model response is never executed. Keep the validator strict,
  // save a short diagnostic excerpt, and allow exactly one schema-only retry.
  for (let attempt = 1; attempt <= 2; attempt += 1) {
    const messages = [...baseMessages];
    if (attempt === 2) {
      messages.push({
        role: "user",
        content: "Your previous JSON did not satisfy the player-action schema. Correct the format only. " +
          "Return every required field: goal, rationale, actions, done, completion_evidence. " +
          "actions must be an array of 0 to 1 object. Do not batch repeated interactions. If no single safe action is clear, return an empty array. Each action object must contain exactly " +
          "keys (an array of one or two lowercase allowed Divslayer key names) and duration_ms " +
          "(an integer from 80 to 1000). Example: " +
          "{\"goal\":\"Move north\",\"rationale\":\"The path is open\",\"actions\":[{\"keys\":[\"w\"],\"duration_ms\":180}],\"done\":false,\"completion_evidence\":\"\"}. " +
          "Do not use a singular action field, key/press/direction aliases, extra action fields, or prose. " +
          "Return at most one action. Never repeat the same key in a batch. If no single safe action is clear, return actions as an empty array. Never claim completion without visible proof."
      });
    }

    const response = await fetch(API_BASE + "/chat/completions", {
      method: "POST",
      headers: {
        "Authorization": "Bearer " + API_KEY,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: MODEL,
        temperature: VISION_CONFIG.provider === "ollama-local" ? 0.1 : 0.15,
        max_tokens: VISION_CONFIG.provider === "ollama-local" ? 256 : 320,
        // Ollama's OpenAI-compatible endpoint can route Qwen vision output into
        // its reasoning field while leaving message.content empty. Request a
        // final answer directly; never promote hidden reasoning into an action.
        ...(VISION_CONFIG.provider === "ollama-local" ? { reasoning_effort: "none" } : {}),
        response_format: { type: "json_object" },
        messages,
      }),
      signal: AbortSignal.timeout(VISION_CONFIG.provider === "ollama-local" ? 600000 : 45000),
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      const detail = typeof data?.error?.message === "string" ? data.error.message : response.statusText;
      throw new Error("Vision API HTTP " + response.status + ": " + detail);
    }
    const choice = data?.choices?.[0];
    const message = choice?.message ?? {};
    const responseContent = message.content;
    const text = Array.isArray(responseContent)
      ? responseContent.map((part) => part.text ?? "").join("\n")
      : responseContent;
    console.log("VISION_RESPONSE_META " + JSON.stringify({
      provider: VISION_CONFIG.provider,
      model: MODEL,
      attempt,
      finish_reason: choice?.finish_reason ?? null,
      usage: data?.usage ?? null,
      message_fields: Object.keys(message).sort(),
      content_characters: typeof text === "string" ? text.length : 0,
      reasoning_characters: typeof message.reasoning === "string" ? message.reasoning.length :
        typeof message.reasoning_content === "string" ? message.reasoning_content.length : 0,
      provider_error: data?.error?.message ?? data?.error ?? null,
    }));

    try {
      // The normalizer may discard only non-operational metadata and known
      // bounded wrappers. The strict validator still owns every player control.
      const normalized = normalizeVisionDecision(text, GOAL);
      if (normalized.defaults_applied.length > 0) {
        console.log("VISION_SAFE_METADATA_DEFAULTS " + JSON.stringify(normalized.defaults_applied));
      }
      return normalized.decision;
    } catch (error) {
      const messageText = error instanceof Error ? error.message : String(error);
      report.invalid_model_responses.push({
        turn,
        attempt,
        error: messageText.slice(0, 500),
        response_excerpt: typeof text === "string" ? text.slice(0, 1800) : "",
      });
      console.warn("VISION_SCHEMA_REJECTED " + JSON.stringify({
        turn, attempt, error: messageText.slice(0, 300),
      }));
      if (attempt === 2) throw error;
    }
  }
  throw new Error("Vision model did not return a valid player action after one schema retry");
}

async function runAgent() {
  if (VISION_CONFIG.provider !== "ollama-local" && !API_KEY) throw new Error("OPENAI_API_KEY is not configured for the selected remote vision provider");
  if (!PROJECT_PATH || PROJECT_PATH === "/") throw new Error("GODOT_MCP_PLAYER_ALLOWED_PROJECT_PATH must name the disposable copy");
  if (!PROXY_PATH) throw new Error("GODOT_MCP_PLAYER_PROXY_PATH is required");
  if (!Number.isInteger(MAX_TURNS) || MAX_TURNS < 1 || MAX_TURNS > 200) throw new Error("DIVSLAYER_VISION_MAX_TURNS must be 1..200");
  if (!MODEL.trim()) throw new Error("DIVSLAYER_VISION_MODEL cannot be empty");
  await mkdir(OUTPUT_DIR, { recursive: true });

  await harnessAction("run");
  await delay(1800);
  await connectPlayerProxy();

  let idleTurns = 0;
  for (let turn = 1; turn <= MAX_TURNS; turn += 1) {
    const screenshot = await takeScreenshot(turn);
    const decision = await askVisionModel(screenshot, turn);
    const recentHistory = report.turns.slice(-5).map((item) => ({
      goal: item.decision.goal,
      rationale: item.decision.rationale,
      actions: item.decision.actions,
      done: item.decision.done,
    }));
    const blockRepeatedE = shouldBlockRepeatedInteraction(recentHistory, decision);
    const turnRecord = {
      turn,
      screenshot: screenshot.filename,
      screenshot_sha256: screenshot.sha256,
      decision,
      executed_actions: [],
      at: new Date().toISOString(),
    };
    if (decision.done) {
      turnRecord.completion_verified_from_visible_screen = true;
      report.turns.push(turnRecord);
      report.status = "completed_by_visible_evidence";
      report.completion_evidence = decision.completion_evidence;
      break;
    }

    if (blockRepeatedE) {
      turnRecord.blocked_actions = decision.actions;
      turnRecord.block_reason = "repeated_interaction_without_visible_dialogue";
      console.warn("VISUAL_AGENT_ACTION_BLOCKED " + JSON.stringify({
        turn, reason: turnRecord.block_reason, keys: decision.actions[0]?.keys ?? [],
      }));
      // A blocked interaction must not turn into a no-op loop. Replace it with
      // one bounded, allowlisted movement probe and verify the next screenshot.
      const recoveryAction = interactionRecoveryMovement(recentHistory);
      if (recoveryAction) {
        const result = await playerClient.callTool({
          name: "player_key_step",
          arguments: recoveryAction,
        });
        unwrap(result, "player_key_step recovery movement");
        turnRecord.executed_actions.push({ ...recoveryAction, recovery_fallback: true });
        turnRecord.recovery_fallback = recoveryAction;
        console.log("VISUAL_AGENT_RECOVERY_MOVE " + JSON.stringify({
          turn, keys: recoveryAction.keys, duration_ms: recoveryAction.duration_ms,
        }));
        await delay(180);
      }
    } else for (const action of decision.actions) {
      // Interaction is an edge-triggered tap, not a held key. Keep it brief;
      // longer holds can retrigger or obscure whether the game received it.
      const duration = action.keys.includes("e") ? Math.min(action.duration_ms, 180) : action.duration_ms;
      const result = await playerClient.callTool({
        name: "player_key_step",
        arguments: { keys: action.keys, duration_ms: duration },
      });
      unwrap(result, "player_key_step");
      turnRecord.executed_actions.push({ ...action, duration_ms: duration, requested_duration_ms: action.duration_ms });
      await delay(180);
    }
    report.turns.push(turnRecord);
    if (turnRecord.executed_actions.length === 0) idleTurns += 1;
    else idleTurns = 0;
    console.log("VISUAL_AGENT_TURN " + JSON.stringify({
      turn,
      goal: decision.goal,
      rationale: decision.rationale,
      action_count: decision.actions.length,
      screenshot: screenshot.filename,
    }));
    if (idleTurns >= 3) {
      report.status = "stalled_after_three_observation_only_turns";
      break;
    }
    if (turn === MAX_TURNS) report.status = "stopped_at_turn_limit";
  }
  if (report.status === "starting") report.status = "stopped_without_completion";
}

async function main() {
  try {
    await runAgent();
  } catch (error) {
    report.status = "failed";
    report.errors.push(error instanceof Error ? error.stack ?? error.message : String(error));
    console.error(report.errors.at(-1));
    process.exitCode = 1;
  } finally {
    if (playerClient) {
      try { await playerClient.close(); } catch {}
      playerClient = null;
    }
    await delay(900);
    if (gameStarted) {
      try {
        await harnessAction("stop");
      } catch (error) {
        report.errors.push("Game cleanup failed: " + String(error));
        process.exitCode = 1;
      }
    }
    if (harnessClient) {
      try { await harnessClient.close(); } catch {}
      harnessClient = null;
    }
    report.finished_at = new Date().toISOString();
    try {
      await mkdir(OUTPUT_DIR, { recursive: true });
      await writeFile(join(OUTPUT_DIR, "visual-agent-report.json"), JSON.stringify(report, null, 2));
    } catch (error) {
      console.error("Could not write visual-agent report: " + String(error));
      process.exitCode = 1;
    }
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  await main();
}
