// "What happened?" and "How did you get that answer?" are answered from the scene and the task in
// front of the child. Local stub; no network. Run: node --test cloudflare/test/scene.test.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { asksAboutLife, asksAboutNow, undecided } from "../scene.js";
import { handleTurn } from "../turn.js";
import { CASTS, WORK } from "../gamedata.js";

const KEY = { OPENROUTER_API_KEY: "t" };
async function run(label, body) {
  let student;
  globalThis.fetch = async (_u, init) => {
    const msgs = JSON.parse(init.body).messages;
    const sys = msgs[0].content;
    if (sys.startsWith("You ARE")) student = msgs.map((m) => m.content).join("\n");
    const content = sys.startsWith("You label") ? JSON.stringify({ tag: label }) : '{"text":"Hm, my soccer game.","emotion_shown":"thinking","coach_tip":"Good ask."}';
    return { ok: true, status: 200, json: async () => ({ choices: [{ finish_reason: "stop", message: { content } }] }) };
  };
  const out = await handleTurn({ json: async () => structuredClone(body), headers: new Headers() }, KEY);
  return { out, student };
}
const say = (text, extra = {}) => ({ scenario_id: "gym_capstone", active_persona_id: "noah_g5_fractions", role_id: "explodes",
  runtime_state: {}, win_moves: ["revoice", "wait", "elicit"], teacher_move: { input_mode: "free_text", text, wait_time_ms: 3500 }, ...extra });

const NOW = ["You look upset. What happened?", "What's wrong?", "What’s going on?", "Are you okay?", "How are you feeling?", "How do you feel right now?",
  "You seem really frustrated.", "What is the matter?", "Hey Noah, what just happened?", "Is something bothering you? What's bothering you?",
  "속상해 보이네. 무슨 일이야?", "무슨일 있어?", "괜찮아?", "지금 기분이 어때?", "왜 그래?", "뭐가 문제야?"];
const NOT_NOW = ["What do you like to do at home?", "What happened this weekend?", "How do you feel about soccer? Is it your favorite?", "What are your hobbies?",
  "How is your little sister? What's going on with your family?", "How did you get that answer?", "Which is bigger, 1/8 or 1/4?", "What if we cut it into eight?",
  "집에서는 뭐 하는 걸 좋아해?", "주말에 무슨 일 있었어?", "취미가 뭐야?", "어떻게 그런 답이 나왔는지 설명해 줄래?", ""];

test("questions about this moment are told apart from questions about their life", () => {
  for (const t of NOW) assert.equal(asksAboutNow(t), true, t);
  for (const t of NOT_NOW) assert.equal(asksAboutNow(t), false, t);
});

test("lesson questions with a life word in them keep the scene", () => {
  for (const t of ["Would you like to explain your answer?", "Which part of the problem is your favorite?", "How did you get that answer?", "You look upset. What happened?", "어떻게 풀었어?", "어제 푼 문제 기억나?"]) assert.equal(asksAboutLife(t), false, t);
  for (const t of ["What do you like to do at home?", "What are your hobbies?", "What happened this weekend?", "집에서는 뭐 하는 걸 좋아해?", "취미가 뭐야?"]) assert.equal(asksAboutLife(t), true, t);
});

test("What happened? never gets the hobbies, whatever the label; the label and the points stay", async () => {
  for (const locale of ["en", "ko"]) for (const label of ["elicit", "connect"]) {
    const { out, student } = await run(label, say(locale === "ko" ? "무슨 일이야?" : "You look upset. What happened?", { locale }));
    assert.doesNotMatch(student, /LIFE OUTSIDE THE LESSON|asked about your life/);
    assert.match(student, /WHAT IS IN FRONT OF YOU[^]*1\/8[^]*(projector|프로젝터)/);
    assert.match(student, /^move = elicit/m);
    assert.equal(out.judge.classified_tag, label);
    assert.deepEqual(out.judge.move_tags, [label]);
  }
});

test("a question about their life still gets their own hobbies", async () => {
  for (const label of ["elicit", "connect"]) {
    for (const t of ["What do you like to do at home?", "What happened this weekend?"]) {
      const { student } = await run(label, say(t));
      assert.match(student, /LIFE OUTSIDE THE LESSON/);
      assert.doesNotMatch(student, /WHAT IS IN FRONT OF YOU/);      // the scene took the answer over in a real call
    }
    assert.match((await run(label, say("집에서는 뭐 하는 걸 좋아해?", { locale: "ko" }))).student, /LIFE OUTSIDE THE LESSON/);
  }
});

test("every child with a paper has the task and their own words in front of them, in both languages", async () => {
  for (const [sid, m] of Object.entries(WORK)) for (const locale of ["en", "ko"]) for (const [pid, paper] of Object.entries(m[locale])) {
    const { student } = await run("elicit", say("How did you get that?", { scenario_id: sid, active_persona_id: pid, role_id: CASTS[sid][pid].role, locale }));
    assert.ok(student.includes(m.task[locale]));
    for (const w of paper.wrote) assert.ok(student.includes(`"${w}"`), `${sid} ${pid} ${w}`);
    assert.equal(student.includes("You have NOT decided"), undecided(sid, paper));
  }
});

test("undecided: only a child with no answer and no try at one", () => {
  assert.equal(undecided("discussion_fractions", WORK.discussion_fractions.ko.sam_withdrawn), true);
  assert.equal(undecided("discussion_fractions", WORK.discussion_fractions.ko.noah_g5_fractions), false);
  assert.equal(undecided("independent_fractions", WORK.independent_fractions.en.noah_g5_fractions), false);   // "1) 1/4"
  assert.equal(undecided("reading_main_idea", WORK.reading_main_idea.en.sam_withdrawn), false);
});

test("an older game without roles gets the task but no paper; an imported lesson gets neither", async () => {
  const old = await run("elicit", say("How did you get that?", { scenario_id: "discussion_fractions", role_id: undefined }));
  assert.match(old.student, /Which is bigger, 1\/8 or 1\/4/);
  assert.doesNotMatch(old.student, /on your paper/);
  assert.doesNotMatch((await run("elicit", say("How did you get that?", { scenario_id: "import_1" }))).student, /WHAT IS IN FRONT OF YOU/);
});

test("a child with a number on the paper keeps it until the lesson turns it", async () => {
  const ask = (pid, role, sid = "discussion_fractions", extra = {}) => run("elicit", say("How did you get that answer?", { scenario_id: sid, active_persona_id: pid, role_id: role, ...extra }));
  const role = (pid, sid = "discussion_fractions") => CASTS[sid][pid].role;
  assert.match((await ask("talia_dominator", role("talia_dominator"))).student, /You say 1\/4 is the bigger one\. Never say 1\/4 is smaller/);
  assert.match((await ask("talia_dominator", "", undefined, { locale: "ko" })).student, /You say 1\/4 is the bigger one/);
  assert.doesNotMatch((await ask("talia_dominator", role("talia_dominator"), undefined, { runtime_state: { misconception_resolved: true } })).student, /You say 1\/4/);
  assert.doesNotMatch((await ask("sam_withdrawn", role("sam_withdrawn"))).student, /You say/);
  assert.doesNotMatch((await run("elicit", say("What happened?"))).student, /You say/);
});
