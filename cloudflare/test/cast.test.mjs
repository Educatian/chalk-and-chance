// The child plays the role the game sends; older clients (no role_id) get exactly what they
// got before. Local stub; no network. Run: node --test cloudflare/test/cast.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { castPersona } from "../cast.js";
import { handleTurn } from "../turn.js";
import { PERSONAS, ROLES, CASTS } from "../gamedata.js";
import { personaFor } from "../locale.js";

const KEY = { OPENROUTER_API_KEY: "t" };
const req = (body) => ({ json: async () => body, headers: new Headers() });
const turn = (extra) => ({ session_id: "t", runtime_state: { understanding: 0.15 }, win_moves: ["elicit", "extend"],
  teacher_move: { input_mode: "menu", menu_tag: "extend", wait_time_ms: 3000 }, move_history: [], dialogue_tail: [], ...extra });
function stub(text) {
  const seen = [];
  globalThis.fetch = async (_u, init) => {
    const sys = JSON.parse(init.body).messages[0].content;
    const coach = sys.includes("coach_tip");
    if (!coach) seen.push(sys);
    return { ok: true, status: 200, json: async () => ({ choices: [{ finish_reason: "stop",
      message: { content: coach ? '{"coach_tip":"Good ask."}' : JSON.stringify({ text, emotion_shown: "thinking" }) } }] }) };
  };
  return seen;
}

test("no role_id, an unknown role or Korean: the original persona, unchanged", () => {
  for (const id of Object.keys(PERSONAS)) {
    assert.equal(castPersona({ active_persona_id: id, scenario_id: "gym_capstone" }), PERSONAS[id]);
    assert.equal(castPersona({ active_persona_id: id, role_id: "constructor" }), PERSONAS[id]);
    assert.deepEqual(castPersona({ active_persona_id: id, role_id: "anxious" }, true), personaFor(id, PERSONAS[id], true));
  }
  assert.deepEqual(castPersona({ active_persona_id: "nobody", frozen_persona: { display_name: "X" } }), { display_name: "X" });
});

test("every seat: the child's name with the role's need, and no other child's name", () => {
  let seats = 0;
  for (const [sid, cast] of Object.entries(CASTS)) for (const [id, seat] of Object.entries(cast)) {
    seats += 1;
    const p = castPersona({ active_persona_id: id, role_id: seat.role, scenario_id: sid });
    assert.equal(p.display_name, PERSONAS[id].display_name);
    assert.equal(p.hidden_need, ROLES[seat.role].hidden_need);
    assert.equal(p.answer_flip_policy, ROLES[seat.role].answer_flip_policy);
    if (seat.role === "misconception") assert.equal(p.knowledge_state.frozen_misconception, seat.misconception);
  }
  assert.equal(seats, 60);
});

test("the prompt: Deshawn with a wrong idea is not told he is off task; Diego keeps his Spanish", async () => {
  let seen = stub("The bigger number, I think.");
  await handleTurn(req(turn({ active_persona_id: "deshawn_offtask", role_id: "misconception", scenario_id: "gym_capstone" })), KEY);
  assert.match(seen[0], /Deshawn/);
  assert.match(seen[0], /larger denominator is larger/);
  assert.doesNotMatch(seen[0], /side-talk|redirect/);
  seen = stub("It rolled off again.");
  await handleTurn(req(turn({ active_persona_id: "diego_ell", role_id: "explodes", scenario_id: "science_force_motion" })), KEY);
  assert.match(seen[0], /Spanish/);
  assert.doesNotMatch(seen[0], /can't say it in English/);
});

test("the wrong idea's own answer is still guarded, whoever holds it", async () => {
  stub("Oh wait, one third is bigger, because more pieces means smaller.");
  let out = await handleTurn(req(turn({ active_persona_id: "priya_quiet", role_id: "misconception", scenario_id: "lecture_fractions" })), KEY);
  assert.equal(out.diag.student.source, "fallback");
  out = await handleTurn(req(turn({ active_persona_id: "noah_g5_fractions", role_id: "quiet_knower", scenario_id: "lecture_fractions" })), KEY);
  assert.equal(out.diag.student.source, "model");
});
