import test from "node:test";
import assert from "node:assert/strict";
import { parseVisionDecision, validateVisionDecision, normalizeVisionDecision, extractScreenshot, resolveVisionConfig, createVisionImagePart, repeatedInteractionRecoveryHint, interactionRecoveryMovement, shouldBlockRepeatedInteraction } from "./visual_agent_core.mjs";

const valid = {
  goal: "Move toward the visible gate",
  rationale: "The path is open and the gate is visible ahead",
  actions: [{ keys: ["w", "d"], duration_ms: 320 }],
  done: false,
  completion_evidence: "",
};

test("accepts a bounded human-style key action", () => {
  assert.deepEqual(validateVisionDecision(valid), valid);
});

test("parses a strict JSON decision", () => {
  assert.deepEqual(parseVisionDecision(JSON.stringify(valid)), valid);
});

test("rejects keys that are not mapped in Divslayer", () => {
  assert.throws(() => validateVisionDecision({
    ...valid,
    actions: [{ keys: ["F12"], duration_ms: 200 }],
  }), /allowlist/);
});

test("rejects long or unbounded actions", () => {
  assert.throws(() => validateVisionDecision({
    ...valid,
    actions: [{ keys: ["w"], duration_ms: 1001 }],
  }), /between 80 and 1000/);
});

test("rejects extra fields that could smuggle editor operations", () => {
  assert.throws(() => validateVisionDecision({ ...valid, godot_exec: "print(1)" }), /unsupported fields/);
});

test("requires visible evidence before the agent can declare completion", () => {
  assert.throws(() => validateVisionDecision({
    goal: "complete",
    rationale: "maybe done",
    actions: [],
    done: true,
    completion_evidence: "",
  }), /visible completion evidence/);
});

test("does not accept actions in the same decision that claims completion", () => {
  assert.throws(() => validateVisionDecision({
    goal: "complete",
    rationale: "The completion panel is visible",
    actions: [{ keys: ["e"], duration_ms: 100 }],
    done: true,
    completion_evidence: "The quest complete banner is visible",
  }), /zero actions/);
});

test("extracts only an image from the screenshot response", () => {
  assert.deepEqual(extractScreenshot({
    content: [
      { type: "text", text: "ignored" },
      { type: "image", mimeType: "image/png", data: "YWJj" },
    ],
  }), { base64: "YWJj", mime: "image/png" });
});

test("rejects missing screenshot data", () => {
  assert.throws(() => extractScreenshot({ content: [{ type: "text", text: "no image" }] }), /image bytes/);
});

test("defaults to OpenAI-compatible mode", () => {
  const config = resolveVisionConfig({});
  assert.equal(config.provider, "openai-compatible");
  assert.equal(config.apiBase, "https://api.openai.com/v1");
  assert.equal(config.model, "gpt-4o-mini");
  assert.equal(config.apiKey, "");
});

test("resolves local Ollama without a paid API key", () => {
  const config = resolveVisionConfig({ DIVSLAYER_VISION_PROVIDER: "ollama-local" });
  assert.equal(config.provider, "ollama-local");
  assert.equal(config.apiBase, "http://127.0.0.1:11434/v1");
  assert.equal(config.model, "qwen3-vl:2b");
  assert.equal(config.apiKey, "ollama");
});

test("local Ollama ignores remote API secrets", () => {
  const config = resolveVisionConfig({ DIVSLAYER_VISION_PROVIDER: "ollama-local", OPENAI_API_KEY: "not-used" });
  assert.equal(config.apiKey, "ollama");
});

test("local Ollama refuses non-loopback hosts", () => {
  assert.throws(() => resolveVisionConfig({ DIVSLAYER_VISION_PROVIDER: "ollama-local", DIVSLAYER_VISION_API_BASE_URL: "http://192.168.1.20:11434/v1" }), /restricted to http/);
});

test("local Ollama refuses HTTPS and embedded credentials", () => {
  assert.throws(() => resolveVisionConfig({ DIVSLAYER_VISION_PROVIDER: "ollama-local", DIVSLAYER_VISION_API_BASE_URL: "https://localhost:11434/v1" }), /restricted to http/);
  assert.throws(() => resolveVisionConfig({ DIVSLAYER_VISION_PROVIDER: "ollama-local", DIVSLAYER_VISION_API_BASE_URL: "http://user:pass@127.0.0.1:11434/v1" }), /without embedded credentials/);
});

test("rejects unknown vision providers", () => {
  assert.throws(() => resolveVisionConfig({ DIVSLAYER_VISION_PROVIDER: "unknown" }), /must be openai-compatible or ollama-local/);
});
test("formats image input as a data URL string for Ollama local vision", () => {
  assert.deepEqual(createVisionImagePart({ mime: "image/png", base64: "YWJj" }, "ollama-local"), {
    type: "image_url",
    image_url: "data:image/png;base64,YWJj",
  });
});

test("formats image input as the standard URL object for OpenAI-compatible providers", () => {
  assert.deepEqual(createVisionImagePart({ mime: "image/jpeg", base64: "YWJj" }, "openai-compatible"), {
    type: "image_url",
    image_url: { url: "data:image/jpeg;base64,YWJj" },
  });
});

test("rejects malformed or unsupported image payloads", () => {
  assert.throws(() => createVisionImagePart({ mime: "image/svg+xml", base64: "YWJj" }, "ollama-local"), /supported MIME/);
  assert.throws(() => createVisionImagePart({ mime: "image/png", base64: "" }, "ollama-local"), /supported MIME/);
  assert.throws(() => createVisionImagePart({ mime: "image/png", base64: "YWJj" }, "unknown"), /Unsupported vision provider/);
});
test("drops non-operational action metadata while preserving bounded controls", () => {
  const decision = validateVisionDecision({
    ...valid,
    actions: [{ keys: ["w"], duration_ms: 240, explanation: "move toward the tree", confidence: 0.91 }],
  });
  assert.deepEqual(decision.actions, [{ keys: ["w"], duration_ms: 240 }]);
  assert.deepEqual(decision.discarded_action_fields, [{ index: 0, fields: ["confidence", "explanation"] }]);
});

test("still rejects unsafe keys and invalid durations after dropping action metadata", () => {
  assert.throws(() => validateVisionDecision({
    ...valid, actions: [{ keys: ["F12"], duration_ms: 240, explanation: "ignored" }],
  }), /allowlist/);
  assert.throws(() => validateVisionDecision({
    ...valid, actions: [{ keys: ["w"], duration_ms: 5000, explanation: "ignored" }],
  }), /between 80 and 1000/);
});

test("bounds finite numeric vision durations to safe integer milliseconds", () => {
  const high = normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["w"], duration_ms: 5000 }],
  }));
  assert.deepEqual(high.decision.actions, [{ keys: ["w"], duration_ms: 1000 }]);
  assert.ok(high.defaults_applied.includes("action_0_duration_ms_bounded"));

  const low = normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["s"], duration_ms: 12 }],
  }));
  assert.deepEqual(low.decision.actions, [{ keys: ["s"], duration_ms: 80 }]);

  const fractional = normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["d"], duration_ms: 240.9 }],
  }));
  assert.deepEqual(fractional.decision.actions, [{ keys: ["d"], duration_ms: 240 }]);
});

test("coerces plain numeric-string vision durations and keeps them within safe bounds", () => {
  const ordinary = normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["w"], duration_ms: "900" }],
  }));
  assert.deepEqual(ordinary.decision.actions, [{ keys: ["w"], duration_ms: 900 }]);
  assert.ok(ordinary.defaults_applied.includes("action_0_duration_ms_numeric_string_coerced"));

  const high = normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["d"], duration_ms: "5000" }],
  }));
  assert.deepEqual(high.decision.actions, [{ keys: ["d"], duration_ms: 1000 }]);
  assert.ok(high.defaults_applied.includes("action_0_duration_ms_bounded"));

  const fractional = normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["s"], duration_ms: "240.9" }],
  }));
  assert.deepEqual(fractional.decision.actions, [{ keys: ["s"], duration_ms: 240 }]);
});

test("still rejects missing and malformed vision durations", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["w"], duration_ms: "900ms" }],
  })), /duration_ms must be an integer/);
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    ...valid, actions: [{ keys: ["w"] }],
  })), /duration_ms must be an integer/);
});

test("strict validator continues rejecting out-of-range durations", () => {
  assert.throws(() => validateVisionDecision({
    ...valid, actions: [{ keys: ["w"], duration_ms: 1001 }],
  }), /between 80 and 1000/);
});

test("continues rejecting unknown top-level fields", () => {
  assert.throws(() => validateVisionDecision({ ...valid, shell: "not allowed" }), /unsupported fields/);
});

test("fills only omitted explanatory metadata without inventing player actions", () => {
  const normalized = normalizeVisionDecision(JSON.stringify({
    actions: [{ keys: ["w"], duration_ms: 180 }],
  }), "Explore the visible village");
  assert.equal(normalized.decision.goal, "Explore the visible village");
  assert.equal(normalized.decision.rationale, "Choose a short, cautious action based only on the visible screenshot.");
  assert.equal(normalized.decision.done, false);
  assert.equal(normalized.decision.completion_evidence, "");
  assert.deepEqual(normalized.decision.actions, [{ keys: ["w"], duration_ms: 180 }]);
  assert.deepEqual(normalized.defaults_applied, ["goal", "rationale", "done=false", "completion_evidence"]);
});

test("never treats non-empty completion text as proof when done is omitted", () => {
  const normalized = normalizeVisionDecision(JSON.stringify({
    actions: [],
    completion_evidence: "looks like a victory",
  }));
  assert.equal(normalized.decision.done, false);
  assert.equal(normalized.decision.completion_evidence, "");
  assert.ok(normalized.defaults_applied.includes("noncompletion_evidence_cleared"));
});

test("rejects missing actions instead of synthesizing controls", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({ goal: "Explore" })), /missing fields: actions/);
});

test("rejects completion without explicit visible evidence", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({ actions: [], done: true })), /visible completion evidence/);
});

test("still rejects unknown top-level fields after safe metadata normalization", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({ actions: [], shell: "no" })), /unsupported fields/);
});

test("caps the default goal to the strict schema limit", () => {
  const longGoal = "x".repeat(300);
  const normalized = normalizeVisionDecision(JSON.stringify({ actions: [] }), longGoal);
  assert.equal(normalized.decision.goal.length, 240);
});

test("wraps a single bounded top-level keys/duration action without changing its values", () => {
  const normalized = normalizeVisionDecision(JSON.stringify({
    keys: ["w", "d"],
    duration_ms: 280,
  }), "Explore the village");
  assert.deepEqual(normalized.decision.actions, [{ keys: ["w", "d"], duration_ms: 280 }]);
  assert.equal(normalized.decision.done, false);
  assert.ok(normalized.defaults_applied.includes("top_level_action_wrapped"));
});

test("bounds numeric top-level action durations but still rejects unsafe keys", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    keys: ["F12"], duration_ms: 280,
  })), /allowlist/);
  const normalized = normalizeVisionDecision(JSON.stringify({
    keys: ["w"], duration_ms: 5000,
  }));
  assert.deepEqual(normalized.decision.actions, [{ keys: ["w"], duration_ms: 1000 }]);
  assert.ok(normalized.defaults_applied.includes("action_0_duration_ms_bounded"));
});

test("wraps a singular bounded action object from a local vision model", () => {
  const normalized = normalizeVisionDecision(JSON.stringify({
    action: { keys: ["w", "d"], duration_ms: 260 },
  }), "Explore the village");
  assert.deepEqual(normalized.decision.actions, [{ keys: ["w", "d"], duration_ms: 260 }]);
  assert.ok(normalized.defaults_applied.includes("singular_action_wrapped"));
});

test("singular action wrapper still enforces the key allowlist and bounds numeric duration", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    action: { keys: ["F12"], duration_ms: 260 },
  })), /allowlist/);
  const normalized = normalizeVisionDecision(JSON.stringify({
    action: { keys: ["w"], duration_ms: 5000 },
  }));
  assert.deepEqual(normalized.decision.actions, [{ keys: ["w"], duration_ms: 1000 }]);
  assert.ok(normalized.defaults_applied.includes("action_0_duration_ms_bounded"));
});

test("rejects singular action wrappers with extra nested fields", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    action: { keys: ["w"], duration_ms: 260, command: "not allowed" },
  })), /unsupported fields: action/);
});

test("does not combine singular and plural action forms", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    actions: [], action: { keys: ["w"], duration_ms: 180 },
  })), /unsupported fields: action/);
});

test("does not silently combine top-level and array action formats", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    actions: [], keys: ["w"], duration_ms: 180,
  })), /unsupported fields/);
});

test("rejects batched controls so each screenshot can authorize only one action", () => {
  assert.throws(() => validateVisionDecision({
    ...valid,
    actions: [
      { keys: ["e"], duration_ms: 180 },
      { keys: ["e"], duration_ms: 180 },
    ],
  }), /at most one entry per screenshot/);
});

test("reassembles one action split across keys and duration fragments", () => {
  const normalized = normalizeVisionDecision(JSON.stringify({
    goal: "Talk to the nearby villager",
    rationale: "One interaction is appropriate",
    actions: [{ keys: ["e"] }, { duration_ms: 1000 }],
    done: false,
    completion_evidence: "",
  }));
  assert.deepEqual(normalized.decision.actions, [{ keys: ["e"], duration_ms: 1000 }]);
  assert.ok(normalized.defaults_applied.includes("fragmented_single_action_reassembled"));
});

test("collapses repeated identical one-key action fragments to one bounded action", () => {
  const normalized = normalizeVisionDecision(JSON.stringify({
    goal: "Interact once",
    rationale: "The model repeated the same key",
    actions: [
      { keys: ["e"], duration_ms: 800 },
      { keys: ["e"], duration_ms: 800 },
      { keys: ["e"], duration_ms: 800 },
    ],
    done: false,
    completion_evidence: "",
  }));
  assert.deepEqual(normalized.decision.actions, [{ keys: ["e"], duration_ms: 800 }]);
  assert.ok(normalized.defaults_applied.includes("duplicate_identical_single_actions_collapsed"));
});

test("does not merge conflicting key sequences or ambiguous durations", () => {
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    ...valid,
    actions: [{ keys: ["w"] }, { keys: ["e"] }, { duration_ms: 180 }],
  })), /at most one entry per screenshot/);
  assert.throws(() => normalizeVisionDecision(JSON.stringify({
    ...valid,
    actions: [{ keys: ["e"] }, { duration_ms: 180 }, { duration_ms: 300 }],
  })), /at most one entry per screenshot/);
});

test("detects repeated NPC interaction attempts and asks the player to approach instead", () => {
  const hint = repeatedInteractionRecoveryHint([
    { goal: "Talk to the NPC", actions: [{ keys: ["e"], duration_ms: 1000 }], done: false },
  ]);
  assert.match(hint, /Do NOT press E again/);
  assert.match(hint, /WASD movement/);
});

test("selects a bounded directional recovery movement after a blocked NPC interaction", () => {
  const history = [
    { goal: "Talk to the NPC", rationale: "The NPC is still standing near the path", actions: [{ keys: ["e"], duration_ms: 1000 }], done: false },
  ];
  assert.deepEqual(interactionRecoveryMovement(history), { keys: ["d"], duration_ms: 700 });
  assert.deepEqual(interactionRecoveryMovement([
    { goal: "Talk to the NPC on the left", rationale: "The NPC is visible west of the player", actions: [{ keys: ["e"], duration_ms: 160 }], done: false },
  ]), { keys: ["a"], duration_ms: 700 });
  assert.deepEqual(interactionRecoveryMovement([
    { goal: "Talk to the NPC above", rationale: "The target is north of the player", actions: [{ keys: ["e"], duration_ms: 160 }], done: false },
  ]), { keys: ["w"], duration_ms: 700 });
  assert.deepEqual(interactionRecoveryMovement([
    { goal: "Talk to the NPC below", rationale: "The target is south of the player", actions: [{ keys: ["e"], duration_ms: 160 }], done: false },
  ]), { keys: ["s"], duration_ms: 700 });
  assert.equal(interactionRecoveryMovement([
    { goal: "Fight the enemy", actions: [{ keys: ["j"], duration_ms: 160 }], done: false },
  ]), null);
});

test("hard-blocks repeated E when the previous interaction did not show dialogue", () => {
  const history = [
    { goal: "Talk to the NPC", actions: [{ keys: ["e"], duration_ms: 1000 }], done: false },
  ];
  assert.equal(shouldBlockRepeatedInteraction(history, {
    goal: "Talk to the NPC",
    rationale: "The NPC is still standing near the path",
    actions: [{ keys: ["e"], duration_ms: 1000 }],
  }), true);
  assert.equal(shouldBlockRepeatedInteraction(history, {
    goal: "Move closer to the NPC",
    rationale: "The NPC is beyond interaction distance",
    actions: [{ keys: ["d"], duration_ms: 180 }],
  }), false);
  assert.equal(shouldBlockRepeatedInteraction(history, {
    goal: "Advance dialogue",
    rationale: "The dialogue box is now visible and contains the next line",
    actions: [{ keys: ["e"], duration_ms: 160 }],
  }), false);
});

test("does not apply NPC recovery when a dialogue goal or repeated E action is absent", () => {
  assert.equal(repeatedInteractionRecoveryHint([
    { goal: "Fight the enemy", actions: [{ keys: ["j"], duration_ms: 160 }], done: false },
    { goal: "Fight the enemy", actions: [{ keys: ["j"], duration_ms: 160 }], done: false },
  ]), "");
  assert.equal(repeatedInteractionRecoveryHint([
    { goal: "Talk to the NPC", actions: [{ keys: ["e"], duration_ms: 160 }], done: false },
    { goal: "Talk to the NPC", actions: [{ keys: ["w"], duration_ms: 160 }], done: false },
  ]), "");
});
