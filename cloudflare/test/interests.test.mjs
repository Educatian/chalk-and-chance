// A child asked about their life outside school answers with the hobby Connect shows.
// Local stub; no network. Run: node --test cloudflare/test/interests.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { interestsOf, unlistedPastime } from "../cast.js";
import { handleTurn } from "../turn.js";
import { handleLectureTurn } from "../lecture.js";
import { PERSONAS, PERSONAS_KO, CASTS } from "../gamedata.js";

const KEY = { OPENROUTER_API_KEY: "t" };
// "beats" alone is also in a decimal idea ("45 beats 5"), so match the music hobby.
const REMOVED = /basketball|(mak\w*|tap\w*) beats|\bbeats on\b|\bmusic\b|\brhythm|농구|비트/i;
async function prompts(fn, body) {
  const seen = [];
  globalThis.fetch = async (_u, init) => {
    seen.push(JSON.parse(init.body).messages[0].content);
    const content = '{"tag":"connect","text":"Um, sure.","reaction":{"text":"Hm."},"coach_tip":"Good ask."}';
    return { ok: true, status: 200, json: async () => ({ choices: [{ finish_reason: "stop", message: { content } }] }) };
  };
  await fn({ json: async () => structuredClone(body), headers: new Headers() }, KEY);
  return seen;
}
const turn = (extra) => ({ runtime_state: {}, win_moves: ["elicit"], dialogue_tail: [],
  teacher_move: { input_mode: "free_text", text: "What do you like to do outside of school?" }, ...extra });
const studentPrompt = async (extra) => (await prompts(handleTurn, turn(extra))).find((s) => s.startsWith("You ARE a real student"));
const en = (id) => `${PERSONAS[id].asset_note} Also: ${PERSONAS[id].assets.join("; ")}`;
const facts = (sys) => (sys.match(/^Set facts: (.*)$/m) || [])[1];

test("English, every seat in every mission: the child's own hobby, none of the removed ones", async () => {
  let seats = 0;
  for (const [sid, cast] of Object.entries(CASTS)) for (const [id, seat] of Object.entries(cast)) {
    const sys = await studentPrompt({ active_persona_id: id, role_id: seat.role, scenario_id: sid });
    assert.ok(PERSONAS[id].asset_note);
    assert.equal(facts(sys), en(id));
    assert.doesNotMatch(sys, REMOVED);
    seats += 1;
  }
  assert.equal(seats, 60);
});

test("English without role_id (older games, imported lessons): the same hobby", async () => {
  for (const id of Object.keys(PERSONAS)) {
    const sys = await studentPrompt({ active_persona_id: id });
    assert.equal(facts(sys), en(id));
    assert.doesNotMatch(sys, REMOVED);
  }
  assert.match(facts(await studentPrompt({ active_persona_id: "deshawn_offtask" })), /maps of cities/);
  assert.match(facts(await studentPrompt({ active_persona_id: "marcus_volatile" })), /bakes with his grandmother/);
});

test("Korean: the Korean overlay's own interests, with or without role_id, no English hobby", async () => {
  for (const id of Object.keys(PERSONAS)) for (const role_id of [undefined, "anxious"]) {
    const sys = await studentPrompt({ active_persona_id: id, role_id, locale: "ko" });
    assert.equal(facts(sys), PERSONAS_KO[id].assets.join("; "));
    assert.ok(!sys.includes(PERSONAS[id].asset_note));
  }
});

test("a custom child without set interests gets no block", async () => {
  const sys = await studentPrompt({ active_persona_id: "nobody", frozen_persona: { display_name: "X" } });
  assert.doesNotMatch(sys, /LIFE OUTSIDE THE LESSON/);
  assert.equal(interestsOf({}), "");
});

test("the hobby reaches only the student's prompt: not the move label, not the coach", async () => {
  const seen = await prompts(handleTurn, turn({ active_persona_id: "marcus_volatile", role_id: "anxious" }));
  assert.equal(seen.length, 3);
  assert.equal(seen.filter((s) => s.includes("LIFE OUTSIDE THE LESSON")).length, 1);
});

test("lecture: the highlighted child's hobby, in the player's language; none when nobody is highlighted", async () => {
  const lecture = async (active_student, locale) => (await prompts(handleLectureTurn,
    { locale, class_state: {}, scenario_context: { active_student }, teacher_move: { menu_tag: "ask", text: "What do you do after school?" } }))[0];
  for (const id of Object.keys(PERSONAS)) {
    assert.equal(facts(await lecture({ persona_id: id })), en(id));
    assert.equal(facts(await lecture({ persona_id: id }, "ko")), PERSONAS_KO[id].assets.join("; "));
  }
  assert.doesNotMatch(await lecture({}), /LIFE OUTSIDE/);
});

test("an invented pastime is retried with the set facts, and never shown", async () => {
  const replies = async (id, texts, extra = {}) => {
    const hints = [];
    let n = 0;
    globalThis.fetch = async (_u, init) => {
      const m = JSON.parse(init.body).messages;
      const student = m[0].content.startsWith("You ARE a real student");
      if (student && m.length > 2) hints.push(m[m.length - 1].content);
      const content = JSON.stringify({ tag: "connect", coach_tip: "Good ask.", text: student ? texts[Math.min(n++, texts.length - 1)] : "" });
      return { ok: true, status: 200, json: async () => ({ choices: [{ finish_reason: "stop", message: { content } }] }) };
    };
    const out = await handleTurn({ json: async () => turn({ active_persona_id: id, ...extra }), headers: new Headers() }, KEY);
    return { text: out.student_utterance.text, source: out.diag.student.source, rule: out.diag.student.rule, hints };
  };
  // Real replies from gpt-4.1-mini in the local trial, 2026-12-27.
  const soccer = "I like playing soccer with my cousins. I also help my grandma by translating for her.";
  const good = "I like to explain things to my cousins in Spanish first. It helps me think better.";
  let r = await replies("diego_ell", [soccer, good]);
  assert.equal(r.text, good);
  assert.equal(r.source, "retry");
  assert.match(r.hints[0], /"soccer" is not true of you.*Spanish/);
  r = await replies("diego_ell", [soccer]);
  assert.equal(r.source, "fallback");
  assert.doesNotMatch(r.text, /soccer/);
  r = await replies("deshawn_offtask", ["I like playing basketball outside.", "I draw maps of cities I make up."]);
  assert.match(r.text, /maps/);
  // Listed, or already said by the teacher: fine.
  assert.equal(unlistedPastime("I keep my times in a racing game.", PERSONAS.jordan_skeptic), "");
  assert.equal((await replies("diego_ell", ["No, I don't play soccer."], { dialogue_tail: [{ speaker: "teacher", text: "Do you like soccer?" }] })).source, "model");
  // An ordinary lesson turn is never checked.
  r = await replies("diego_ell", ["Two soccer balls out of four, so a half?"], { teacher_move: { input_mode: "menu", menu_tag: "elicit" } });
  assert.equal(r.source, "model");
});
