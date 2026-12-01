import test from "node:test";
import assert from "node:assert/strict";
import { parseVisionDecision, validateVisionDecision, extractScreenshot } from "./visual_agent_core.mjs";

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
