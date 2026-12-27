// Provider choice (llm.js): OpenRouter unless LLM_PROVIDER=foundry; no cross-provider fallback.
// Stubbed fetch, no network. Run: node --test cloudflare/test/llm.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { llmTarget } from "../llm.js";
import { handleTurn } from "../turn.js";
import { handleGroupTurn } from "../group.js";
import { handleLectureTurn } from "../lecture.js";

const FOUNDRY = { LLM_PROVIDER: "foundry", FOUNDRY_ENDPOINT: "https://example.openai.azure.com/openai/v1/",
  FOUNDRY_DEPLOYMENT: "gpt-4.1-mini", FOUNDRY_API_KEY: "az-test", OPENROUTER_API_KEY: "or-test" };
const CALLS = [
  [handleTurn, { active_persona_id: "noah_g5_fractions", win_moves: ["elicit"], runtime_state: {}, teacher_move: { input_mode: "free_text", text: "How did you get that?" } }, 3],
  [handleGroupTurn, { members: [{ name: "Ana" }], group_state: {}, teacher_move: { menu_tag: "probe" } }, 1],
  [handleLectureTurn, { class_state: {}, scenario_context: {}, teacher_move: { menu_tag: "present" } }, 1],
];
async function run(env) {
  const sent = [];
  globalThis.fetch = async (url, init) => {
    sent.push({ url, headers: init.headers, body: JSON.parse(init.body) });
    const content = '{"tag":"elicit","text":"Eight is more, so it is bigger.","reaction":{"text":"Hm."},"coach_tip":"Ask how."}';
    return { ok: true, status: 200, json: async () => ({ choices: [{ finish_reason: "stop", message: { content } }] }) };
  };
  const outs = [];
  for (const [fn, body] of CALLS) outs.push(await fn({ json: async () => structuredClone(body), headers: new Headers() }, env));
  return { sent, outs };
}
const total = CALLS.reduce((n, c) => n + c[2], 0);

test("default stays OpenRouter with the same request, even if Foundry values exist", async () => {
  const { sent } = await run({ ...FOUNDRY, LLM_PROVIDER: "" });
  assert.equal(sent.length, total);
  for (const s of sent) {
    assert.equal(s.url, "https://openrouter.ai/api/v1/chat/completions");
    assert.equal(s.headers.Authorization, "Bearer or-test");
    assert.equal(s.body.model, "google/gemini-2.5-flash-lite");
    assert.ok(s.body.max_tokens > 0);
    assert.equal("max_completion_tokens" in s.body || "reasoning_effort" in s.body, false);
  }
});

test("foundry: every route goes to the deployment, and only the Foundry key is sent", async () => {
  const { sent } = await run(FOUNDRY);
  assert.equal(sent.length, total);
  for (const s of sent) {
    assert.equal(s.url, "https://example.openai.azure.com/openai/v1/chat/completions");
    assert.deepEqual(s.headers, { "api-key": "az-test", "Content-Type": "application/json" });
    assert.equal(s.body.model, "gpt-4.1-mini");
    assert.ok(s.body.max_completion_tokens > 0);
    assert.equal("max_tokens" in s.body || "reasoning_effort" in s.body, false);
  }
  const luna = await run({ ...FOUNDRY, FOUNDRY_REASONING_EFFORT: "none" });
  assert.ok(luna.sent.every((s) => s.body.reasoning_effort === "none"));
});

test("scores do not depend on the provider", async () => {
  const a = (await run(FOUNDRY)).outs[0], b = (await run({ OPENROUTER_API_KEY: "k" })).outs[0];
  assert.deepEqual([a.judge, a.meter_deltas], [b.judge, b.meter_deltas]);
});

test("incomplete or unsafe Foundry settings: scripted lines, no request to any provider", async () => {
  for (const patch of [{ FOUNDRY_API_KEY: "" }, { FOUNDRY_DEPLOYMENT: "" }, { FOUNDRY_ENDPOINT: "" },
    { FOUNDRY_ENDPOINT: "http://example.openai.azure.com/openai/v1/" }, { FOUNDRY_ENDPOINT: "https://evil.test/openai.azure.com/" }]) {
    const env = { ...FOUNDRY, ...patch };
    assert.equal(llmTarget(env), null);
    const { sent, outs } = await run(env);
    assert.equal(sent.length, 0);
    assert.equal(outs[0].diag.student.rule, "no_key");
  }
});
