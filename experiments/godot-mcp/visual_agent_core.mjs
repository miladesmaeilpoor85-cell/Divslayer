export const PLAYER_TOOL_NAMES = Object.freeze([
  "player_controls",
  "player_game_control",
  "player_key_step",
  "player_screenshot",
  "player_step",
]);

export const ALLOWED_PLAYER_KEYS = new Set([
  "a", "d", "w", "s", "space", "j", "k", "c", "n", "e", "q",
  "shift", "1", "l", "x", "2", "i", "r", "3", "u", "t", "z",
  "ctrl", "b", "f", "h",
]);

const DECISION_KEYS = new Set(["goal", "rationale", "actions", "done", "completion_evidence"]);

function fail(message) {
  throw new Error("Invalid visual-agent decision: " + message);
}

export function parseVisionDecision(content) {
  if (typeof content !== "string" || content.trim().length === 0) {
    fail("model response must be non-empty JSON text");
  }
  let parsed;
  try {
    parsed = JSON.parse(content);
  } catch {
    fail("model response is not valid JSON");
  }
  return validateVisionDecision(parsed);
}

/**
 * Normalize omitted explanatory metadata and exact, bounded action wrappers from a local vision model.
 * Never invents player controls, never infers task completion, and leaves unknown or malformed fields
 * for the strict validator to reject.
 */
export function normalizeVisionDecision(content, defaultGoal = "Observe the current game screen") {
  if (typeof content !== "string" || content.trim().length === 0) {
    fail("model response must be non-empty JSON text");
  }
  let parsed;
  try {
    parsed = JSON.parse(content);
  } catch {
    fail("model response is not valid JSON");
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    fail("response must be an object");
  }
  const value = { ...parsed };
  const defaultsApplied = [];
  if (!Object.prototype.hasOwnProperty.call(value, "goal")) {
    // The prompt may contain extra run metadata; the public schema caps goal at 240 characters.
    value.goal = String(defaultGoal ?? "Observe the current game screen").slice(0, 240);
    defaultsApplied.push("goal");
  }
  if (!Object.prototype.hasOwnProperty.call(value, "rationale")) {
    value.rationale = "Choose a short, cautious action based only on the visible screenshot.";
    defaultsApplied.push("rationale");
  }
  if (!Object.prototype.hasOwnProperty.call(value, "done")) {
    value.done = false;
    defaultsApplied.push("done=false");
  }
  if (!Object.prototype.hasOwnProperty.call(value, "completion_evidence")) {
    value.completion_evidence = "";
    defaultsApplied.push("completion_evidence");
  }
  // Some vision models emit one bounded control as top-level keys/duration_ms
  // rather than wrapping it in actions[]. Normalize only this exact shape;
  // validateVisionDecision still enforces the same key allowlist and duration
  // bounds, and no control is fabricated by the harness.
  if (!Object.prototype.hasOwnProperty.call(value, "actions") &&
      Object.prototype.hasOwnProperty.call(value, "keys") &&
      Object.prototype.hasOwnProperty.call(value, "duration_ms")) {
    value.actions = [{ keys: value.keys, duration_ms: value.duration_ms }];
    delete value.keys;
    delete value.duration_ms;
    defaultsApplied.push("top_level_action_wrapped");
  }
  // Local vision models may wrap one otherwise-valid control in a singular action object.
  // Accept only the exact {keys,duration_ms} shape; extra nested fields, unsafe keys,
  // and invalid durations remain rejected by the strict validator.
  const singularAction = value.action;
  const singularActionKeys = singularAction && typeof singularAction === "object" && !Array.isArray(singularAction)
    ? Object.keys(singularAction).sort()
    : [];
  if (!Object.prototype.hasOwnProperty.call(value, "actions") &&
      singularActionKeys.length === 2 &&
      singularActionKeys[0] === "duration_ms" &&
      singularActionKeys[1] === "keys") {
    value.actions = [{ keys: singularAction.keys, duration_ms: singularAction.duration_ms }];
    delete value.action;
    defaultsApplied.push("singular_action_wrapped");
  }
  // Some local vision models split one intended action across multiple array entries,
  // e.g. [{keys:["e"]},{duration_ms:1000}] or repeat identical one-key
  // fragments. Reassemble only an unambiguous single action: every fragment
  // must contain only keys/duration_ms, all keys fragments must be identical,
  // and duration must be present and unambiguous. Distinct key sequences are
  // never merged or executed as a batch.
  if (Array.isArray(value.actions) && value.actions.length > 1) {
    const fragments = value.actions;
    const onlyControlFields = fragments.every((action) =>
      action && typeof action === "object" && !Array.isArray(action) &&
      Object.keys(action).every((key) => key === "keys" || key === "duration_ms")
    );
    const keyed = fragments.filter((action) => Object.prototype.hasOwnProperty.call(action, "keys"));
    const timed = fragments.filter((action) => Object.prototype.hasOwnProperty.call(action, "duration_ms"));
    const sameKeys = keyed.length > 0 && keyed.every((action) =>
      JSON.stringify(action.keys) === JSON.stringify(keyed[0].keys)
    );
    const sameDuration = timed.length > 0 && timed.every((action) =>
      JSON.stringify(action.duration_ms) === JSON.stringify(timed[0].duration_ms)
    );
    if (onlyControlFields && sameKeys && sameDuration && timed.length === 1) {
      value.actions = [{ keys: keyed[0].keys, duration_ms: timed[0].duration_ms }];
      defaultsApplied.push("fragmented_single_action_reassembled");
    } else if (onlyControlFields && sameKeys && sameDuration &&
               keyed.length === fragments.length && timed.length === fragments.length) {
      value.actions = [{ keys: keyed[0].keys, duration_ms: timed[0].duration_ms }];
      defaultsApplied.push("duplicate_identical_single_actions_collapsed");
    }
  }
  // Vision models sometimes serialize a numeric duration as a JSON string.
  // Accept only a plain decimal numeric string, convert it to a number, and keep
  // the same strict 80-1000 ms proxy bound. Missing and malformed values still fail.
  if (Array.isArray(value.actions)) {
    value.actions = value.actions.map((action, index) => {
      if (!action || typeof action !== "object" || Array.isArray(action)) return action;
      let duration = action.duration_ms;
      if (typeof duration === "string" && /^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$/.test(duration.trim())) {
        duration = Number(duration.trim());
        defaultsApplied.push("action_" + index + "_duration_ms_numeric_string_coerced");
      }
      if (typeof duration !== "number" || !Number.isFinite(duration)) return action;
      const boundedDuration = Math.max(80, Math.min(1000, Math.trunc(duration)));
      if (boundedDuration !== duration || action.duration_ms !== boundedDuration) {
        if (boundedDuration !== duration) defaultsApplied.push("action_" + index + "_duration_ms_bounded");
        return { ...action, duration_ms: boundedDuration };
      }
      return action;
    });
  }
  if (value.done === false && typeof value.completion_evidence === "string" &&
      value.completion_evidence.trim().length > 0) {
    value.completion_evidence = "";
    defaultsApplied.push("noncompletion_evidence_cleared");
  }
  return {
    decision: validateVisionDecision(value),
    defaults_applied: defaultsApplied,
  };
}

/**
 * Detect an NPC interaction loop from the last two visible-action decisions.
 * This does not inspect game state; it only prevents blindly repeating E after
 * two identical talk/interact attempts without a new visible dialogue state.
 */
export function repeatedInteractionRecoveryHint(history) {
  if (!Array.isArray(history) || history.length < 1) return "";
  const latest = history[history.length - 1];
  const isTalkGoal = typeof latest?.goal === "string" && /talk|interact|npc|speak/i.test(latest.goal);
  const isSingleInteract = Array.isArray(latest?.actions) && latest.actions.length === 1 &&
    Array.isArray(latest.actions[0]?.keys) && latest.actions[0].keys.length === 1 && latest.actions[0].keys[0] === "e";
  if (!isTalkGoal || !isSingleInteract) return "";
  return "NO-PROGRESS RECOVERY: You already pressed E once in the previous turn, but the latest visible screenshot still does not show readable dialogue or an interaction result. Do NOT press E again. Select one short WASD movement (about 160–220 ms) that brings the hero closer to the nearest clearly visible NPC, based only on this screenshot. Only try E again after a later screenshot visibly confirms the hero is within interaction range or a dialogue prompt appears. If no safe direction is clear, return an empty actions array.";
}

/**
 * Select a bounded recovery step after a failed NPC interaction.
 * Prefer an explicit relative direction described by the vision model; when
 * it cannot identify one, probe east briefly rather than idling forever.
 * The direction is still a normal allowlisted player keyboard input.
 */
export function interactionRecoveryMovement(history) {
  if (!repeatedInteractionRecoveryHint(history)) return null;
  const latest = history[history.length - 1];
  const description = String(latest?.goal ?? "") + " " + String(latest?.rationale ?? "");
  let key = "d";
  if (/\\b(left|west|to the left|on the left)\\b/i.test(description)) key = "a";
  else if (/\\b(up|above|north|ahead)\\b/i.test(description)) key = "w";
  else if (/\\b(down|below|south|beneath)\\b/i.test(description)) key = "s";
  else if (/\\b(right|east|to the right|on the right)\\b/i.test(description)) key = "d";
  return { keys: [key], duration_ms: 700 };
}

/** Hard guard against repeating E when the previous visible result showed no dialogue. */
export function shouldBlockRepeatedInteraction(history, nextDecision) {
  if (!repeatedInteractionRecoveryHint(history)) return false;
  const action = nextDecision?.actions?.[0];
  const isInteract = Array.isArray(nextDecision?.actions) && nextDecision.actions.length === 1 &&
    Array.isArray(action?.keys) && action.keys.length === 1 && action.keys[0] === "e";
  if (!isInteract) return false;
  const description = String(nextDecision?.goal ?? "") + " " + String(nextDecision?.rationale ?? "");
  // Repeated E is allowed only when the latest screenshot has clearly moved the
  // task into reading/advancing an already-open dialogue or choosing an option.
  const dialogueProgress = /dialog(?:ue)?|conversation|choice|continue|advance|read (?:the )?(?:line|text|dialog)/i.test(description);
  return !dialogueProgress;
}

export function validateVisionDecision(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    fail("response must be an object");
  }
  const extra = Object.keys(value).filter((key) => !DECISION_KEYS.has(key));
  const missing = [...DECISION_KEYS].filter((key) => !(key in value));
  if (extra.length) fail("unsupported fields: " + extra.join(", "));
  if (missing.length) fail("missing fields: " + missing.join(", "));
  if (typeof value.goal !== "string" || value.goal.length > 240) fail("goal must be a string up to 240 characters");
  if (typeof value.rationale !== "string" || value.rationale.length > 600) fail("rationale must be a string up to 600 characters");
  if (typeof value.done !== "boolean") fail("done must be boolean");
  if (typeof value.completion_evidence !== "string" || value.completion_evidence.length > 500) {
    fail("completion_evidence must be a string up to 500 characters");
  }
  if (!Array.isArray(value.actions) || value.actions.length > 1) fail("actions must contain at most one entry per screenshot");

  const discardedActionFields = [];
  const actions = value.actions.map((action, index) => {
    if (!action || typeof action !== "object" || Array.isArray(action)) fail("action " + index + " must be an object");
    const keys = Object.keys(action);
    const ignored = keys.filter((key) => key !== "keys" && key !== "duration_ms").sort();
    if (ignored.length) discardedActionFields.push({ index, fields: ignored });
    // Vision models sometimes attach explanatory metadata to an action. Drop
    // those fields rather than passing them anywhere; only the two explicitly
    // validated control fields survive normalization.
    if (!Array.isArray(action.keys) || action.keys.length < 1 || action.keys.length > 2) {
      fail("action " + index + " must press one or two keys");
    }
    const unique = new Set(action.keys);
    if (unique.size !== action.keys.length) fail("action " + index + " contains duplicate keys");
    for (const key of action.keys) {
      if (typeof key !== "string" || !ALLOWED_PLAYER_KEYS.has(key)) {
        fail("action " + index + " contains a key outside the Divslayer InputMap allowlist");
      }
    }
    if (!Number.isInteger(action.duration_ms) || action.duration_ms < 80 || action.duration_ms > 1000) {
      fail("action " + index + " duration_ms must be an integer between 80 and 1000");
    }
    return { keys: [...action.keys], duration_ms: action.duration_ms };
  });

  if (value.done && (actions.length !== 0 || value.completion_evidence.trim().length < 12)) {
    fail("done requires zero actions and explicit visible completion evidence");
  }
  if (!value.done && value.completion_evidence.trim().length > 0) {
    fail("completion_evidence must be empty unless done is true");
  }
  return {
    goal: value.goal,
    rationale: value.rationale,
    actions,
    done: value.done,
    completion_evidence: value.completion_evidence,
    ...(discardedActionFields.length ? { discarded_action_fields: discardedActionFields } : {}),
  };
}

export function extractScreenshot(result) {
  if (result?.isError) throw new Error("player_screenshot returned an MCP error");
  const part = (result?.content ?? []).find((item) =>
    item?.type === "image" && typeof item.data === "string" && item.data.length > 0
  );
  if (!part) throw new Error("player_screenshot did not return image bytes");
  const mime = typeof part.mimeType === "string" ? part.mimeType : "image/png";
  if (!["image/png", "image/jpeg", "image/webp"].includes(mime)) {
    throw new Error("Unsupported screenshot MIME type: " + mime);
  }
  return { base64: part.data, mime };
}

/** Resolve a vision provider. Local Ollama is restricted to loopback. */
export function resolveVisionConfig(environment = {}) {
  const provider = String(environment.DIVSLAYER_VISION_PROVIDER ?? "openai-compatible").trim();
  if (!["openai-compatible", "ollama-local"].includes(provider)) {
    throw new Error("DIVSLAYER_VISION_PROVIDER must be openai-compatible or ollama-local");
  }
  const isLocal = provider === "ollama-local";
  const defaultBase = isLocal ? "http://127.0.0.1:11434/v1" : "https://api.openai.com/v1";
  const apiBase = String(environment.DIVSLAYER_VISION_API_BASE_URL || defaultBase).trim().replace(/\/+$/, "");
  let parsedBase;
  try { parsedBase = new URL(apiBase); } catch {
    throw new Error("DIVSLAYER_VISION_API_BASE_URL must be a valid absolute URL");
  }
  if (!["http:", "https:"].includes(parsedBase.protocol) || parsedBase.username || parsedBase.password || parsedBase.search || parsedBase.hash) {
    throw new Error("Vision API base URL must use HTTP(S) without embedded credentials, query, or fragment");
  }
  if (isLocal) {
    const loopbackHosts = new Set(["127.0.0.1", "localhost", "::1", "[::1]"]);
    if (parsedBase.protocol !== "http:" || !loopbackHosts.has(parsedBase.hostname)) {
      throw new Error("ollama-local is restricted to http://127.0.0.1, localhost, or ::1");
    }
  }
  const requestedModel = String(environment.DIVSLAYER_VISION_MODEL ?? "auto").trim();
  const model = !requestedModel || requestedModel === "auto" ? (isLocal ? "qwen3-vl:2b" : "gpt-4o-mini") : requestedModel;
  const apiKey = isLocal ? "ollama" : String(environment.OPENAI_API_KEY ?? "");
  return { provider, apiBase, apiKey, model };
}
/** Format an image part for the selected provider's documented chat-completions shape. */
export function createVisionImagePart(image, provider) {
  if (!image || typeof image.base64 !== "string" || image.base64.length === 0 ||
      !["image/png", "image/jpeg", "image/webp"].includes(image.mime)) {
    throw new Error("Vision image must contain supported MIME type and non-empty base64 data");
  }
  const dataUrl = "data:" + image.mime + ";base64," + image.base64;
  if (provider === "ollama-local") {
    return { type: "image_url", image_url: dataUrl };
  }
  if (provider === "openai-compatible") {
    return { type: "image_url", image_url: { url: dataUrl } };
  }
  throw new Error("Unsupported vision provider for image encoding");
}