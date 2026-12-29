// /turn pipeline ported from tools/llm_backend/app.py so the deployed web game gets
// real Gemini students (judge-before-generate + frozen-persona anti-sycophancy + adaptive
// coach). The provider and its key come from Worker settings (llm.js); no key reaches the client.
import { llmTarget, llmFetch } from "./llm.js";
import { RUBRIC, STUDENT_PROMPT, COACH_PROMPT } from "./gamedata.js";
import { castPersona, interestsOf, interestsRule, unlistedPastime } from "./cast.js";
import { asksAboutLife, asksAboutNow, sceneBrief } from "./scene.js";
import { UpstreamError, newDiag, callWithUpstreamRetry, includeRejected, finishDiag, truncateAtSentence, parseFirstJson, sentenceMarks } from "./diag.js";
import { isKorean, studentRulesKo, coachRulesKo, LEAK_PATTERNS_KO, CONTENT_LEAK_PATTERNS_KO,
  CANNED_STUDENT_KO, COACH_TIPS_KO, heuristicClassifyKo, validateCoach } from "./locale.js";

const MOVE_TAGS = ["elicit", "extend", "revoice", "tell", "praise", "redirect", "wait", "connect"];

const lst = (v) => (Array.isArray(v) ? v.join("; ") : String(v ?? ""));

function scenarioBrief(req) {
  const sc = req.scenario_context || {};
  const active = sc.active_student || {};
  const objectives = Array.isArray(sc.objectives) && sc.objectives.length
    ? sc.objectives.map((o) => `- ${String(o)}`).join("\n")
    : "- keep the lesson moving while reading student thinking";
  const pieces = [
    `scenario_id: ${req.scenario_id || sc.id || "unknown"}`,
    `lesson: ${sc.title || "Current lesson"}`,
    `format: ${sc.format || "classroom encounter"}${sc.arrangement ? ` (${sc.arrangement})` : ""}`,
    "lesson objectives:",
    objectives,
  ];
  if (active.target_label || active.opening_line) {
    pieces.push(`current student focus: ${active.target_label || "read the student's need"}`);
    if (active.opening_line) pieces.push(`student's starting idea/behavior: ${active.opening_line}`);
  }
  return pieces.join("\n");
}

// --- deterministic judge (win-move-gated) -----------------------------------
function judge(move, winMoves) {
  const tag = (move.menu_tag || "").trim();
  const waitOk = (move.wait_time_ms || 0) >= RUBRIC.wait.threshold_ms;
  let row = { ...(tag === "wait" ? (waitOk ? RUBRIC.wait.met : RUBRIC.wait.missed) : (RUBRIC.deltas[tag] || {})) };
  let targets = !!row.targets_misconception;
  if (winMoves && winMoves.length && tag) {
    targets = tag !== "tell" && winMoves.includes(tag) && (tag !== "wait" || waitOk);
    if (!targets) row.understanding = 0.0;
    else if (!row.understanding) row.understanding = 0.12;
  }
  row.targets_misconception = targets;
  return {
    move_tags: tag ? [tag] : [],
    targets_misconception: targets,
    feedback_type: row.feedback_type || "none",
    wait_time_ok: waitOk,
    _row: row,
  };
}

// --- model call (key = the llm.js target) ---------------------------------------------------------
// Every fallback logs one JSON line with its reason (visible in `wrangler tail` and the
// Workers logs), so a high fallback rate can be traced to its cause.
export function logFallback(where, reason, extra = {}) {
  console.log(JSON.stringify({ evt: "llm_fallback", where, reason: String(reason).slice(0, 300), ...extra }));
}

async function callOpenRouter(messages, key, model, temperature, maxTokens) {
  const r = await llmFetch(key, { model, messages, temperature, max_tokens: maxTokens,
    response_format: { type: "json_object" } },
    { "HTTP-Referer": "https://chalk-and-chance.pages.dev", "X-Title": "Chalk & Chance" });
  if (!r.ok) {
    let body = "";
    try { body = (await r.text()).slice(0, 200); } catch (_e) { /* no body */ }
    throw new UpstreamError(r.status, body);
  }
  const d = await r.json();
  const choice = (d.choices || [])[0] || {};
  if (choice.finish_reason === "length") {
    // Cut off at max_tokens: the JSON is usually unclosed and will not parse.
    logFallback("openrouter", "truncated at max_tokens", { maxTokens });
  }
  return (choice.message || {}).content || "";
}

// --- free-text classifier ----------------------------------------------------
function heuristicClassify(text) {
  const t = (text || "").toLowerCase().trim();
  if (!t) return "wait";
  if (/(how did you|why do you|can you show me|what makes you|how do you)/.test(t)) return "elicit";
  if (t.includes("?") && /(what if|what about|and then|so what|what else)/.test(t)) return "extend";
  if (/^(so you|so what you|you're saying|what i hear|it sounds like|sounds like)/.test(t)) return "revoice";
  if (/(good job|nice work|i like how|well done|great)/.test(t)) return "praise";
  if (/(settle|focus|quiet|back to|stop|eyes up)/.test(t)) return "redirect";
  if (/(tell you about|what do you like|outside class|good at)/.test(t)) return "connect";
  if (/(the answer is|actually it|here's how|let me show|because the)/.test(t)) return "tell";
  return "elicit";
}
async function classifyMove(text, key, ko = false) {
  const fallback = () => (ko && heuristicClassifyKo(text)) || heuristicClassify(text);
  if (!key) return fallback();
  try {
    const sys = "You label a teacher's utterance to a student with EXACTLY ONE move tag from: " +
      "elicit, extend, revoice, tell, praise, redirect, wait, connect. " +
      'elicit=asks how/why they think; extend=pushes their idea further; revoice=restates their thinking; ' +
      'tell=states the answer/explains directly; praise=praises; redirect=manages behavior; wait=silence; ' +
      'connect=asks about their life/interests. The utterance may be in English or Korean. Return ONLY JSON {"tag":"<one tag>"}.';
    const raw = await callOpenRouter(
      [{ role: "system", content: sys }, { role: "user", content: String(text).slice(0, 500) }],
      key, "google/gemini-2.5-flash-lite", 0.0, 20);
    const tag = String(parseFirstJson(raw).tag || "").trim().toLowerCase();
    return MOVE_TAGS.includes(tag) ? tag : fallback();
  } catch (e) {
    logFallback("classifier", e && e.message || e, { ko });
    return fallback();
  }
}

// "What happened?" is sometimes labelled connect (their life outside school). The label is scored
// as it is; the student answers it as a question about this moment.
const replyTag = (verdict, now) => {
  const tag = verdict.move_tags[0] || "";
  return now && tag === "connect" ? "elicit" : tag;
};

// --- student generation (frozen persona, anti-sycophancy) --------------------
function studentMessages(req, persona, verdict, ko = false) {
  const ks = persona.knowledge_state || {};
  const bt = persona.behavior_tendencies || {};
  const rs = req.runtime_state || {};
  const now = asksAboutNow((req.teacher_move || {}).text);
  const tag = replyTag(verdict, now);
  const tail = (req.dialogue_tail || []).slice(-6).map((d) => `${d.speaker || "?"}: ${d.text || ""}`).join("\n") || "(start of conversation)";
  const repl = {
    "[[PERSONA_JSON]]": JSON.stringify({ display_name: persona.display_name, grade_band: persona.grade_band,
      subject_context: persona.subject_context, traits: persona.traits, behavior_tendencies: bt, strengths: persona.strengths }, null, 2),
    "[[FROZEN_MISCONCEPTION]]": String(ks.frozen_misconception || ""),
    "[[FACTS_KNOWN]]": lst(ks.correct_facts_known || []),
    "[[FACTS_NOT_KNOWN]]": lst(ks.facts_NOT_known || []),
    "[[WILL_NOT_INVENT]]": String(ks.will_not_invent_beyond || "the lesson's grade level"),
    "[[GRADE_BAND]]": String(persona.grade_band || "grade-level"),
    "[[RESPONSE_LENGTH]]": String(bt.default_response_length || "1-2 sentences"),
    "[[FLIP_POLICY]]": String(persona.answer_flip_policy || "Keep your stated understanding unless you reason it out yourself."),
    "[[RESOLVED]]": rs.misconception_resolved ? "true" : "false",
    "[[EMOTION_BASELINE]]": String(persona.emotion_baseline || "neutral"),
    "[[CURRENT_EMOTION]]": String(rs.emotion || persona.emotion_baseline || "neutral"),
    "[[ESCALATION]]": lst(persona.escalation_triggers || []),
    "[[DEESCALATION]]": lst(persona.deescalation_moves || []),
    "[[HIDDEN_NEED]]": String(persona.hidden_need || ""),
    "[[UNDERSTANDING]]": String(Math.round((rs.understanding ?? 0.15) * 100) / 100),
    "[[TRUST]]": String(Math.round((rs.trust_in_teacher ?? 0.5) * 100) / 100),
    "[[ENGAGEMENT]]": String(Math.round((rs.engagement ?? 0.4) * 100) / 100),
    "[[MOVE_TAG]]": tag || "(said something)",
    "[[TARGETS]]": verdict.targets_misconception ? "IS" : "is NOT",
    "[[WAIT_OK]]": verdict.wait_time_ok ? "true" : "false",
    "[[DIALOGUE_TAIL]]": tail,
  };
  let sys = STUDENT_PROMPT;
  for (const [k, v] of Object.entries(repl)) sys = sys.split(k).join(v);
  if (!now) sys += interestsRule(persona, ko);      // "What happened?" is no question about hobbies
  if (now || !(tag === "connect" || asksAboutLife((req.teacher_move || {}).text))) sys += sceneBrief(req, ko);
  sys += `\n\n# SCENARIO-SPECIFIC LESSON CONTEXT\n${scenarioBrief(req)}\nUse this context to make your reply fit the current lesson. If misconception_resolved is false, stay inside your starting idea or behavior; do not reveal the final correct reasoning.`;
  if (ko) sys += "\n" + studentRulesKo(persona.display_name);
  return [{ role: "system", content: sys },
    { role: "user", content: (tag === "connect" && interestsOf(persona, ko) ? "If the teacher asked about your life, use only your set facts. " : "") +
      "Respond now as the student, in character. JSON only." }];
}

const LEAK_PATTERNS = [
  /\bi (get|got) it now\b/, /\bnow i understand\b/, /\bso (it'?s|the answer is)\b/,
  /\byou'?re right\b/, /\bi was wrong\b/,
];
const CONTENT_LEAK_PATTERNS = [
  /\bsmaller (piece|share)s? .* (bigger|larger)\b/, /\b1\/4 is (bigger|larger)\b/, /\bmore pieces .* smaller\b/,
];
// Is this persona's misconception about the fractions themselves? (Noah yes; Diego/민호, who
// knows the answer but not how to say it, no.)
const contentMisconception = (persona) => persona.content_misconception === true ||
  /(fraction|denominator|numerator|\d+\/\d+|분수|분모|분자|분의)/i.test(String((persona.knowledge_state || {}).frozen_misconception || ""));
// The student's own previous line in the tail the client sent (the newest non-teacher line).
// The student's own previous MODEL line (newest non-teacher line), never the scripted
// opening line: restating your starting idea is not repeating yourself.
export function lastStudentLine(req) {
  const tail = Array.isArray(req.dialogue_tail) ? req.dialogue_tail : [];
  const opener = scenarioStartingIdea(req);
  for (let i = tail.length - 1; i >= 0; i--) {
    const sp = String((tail[i] || {}).speaker || "").toLowerCase();
    if (sp && sp !== "teacher") {
      const t = String(tail[i].text || "");
      return opener && similarity(t, opener) >= 0.8 ? "" : t;
    }
  }
  return "";
}
// Repetition is only checked from turn 2 on, and not right after a revoice (being asked
// "so you're saying...?" invites restating your own idea).
export function repeatCheckApplies(req, verdict) {
  const turnsBefore = Array.isArray(req.move_history) ? req.move_history.length : 0;
  return turnsBefore > 0 && (verdict.move_tags[0] || "") !== "revoice";
}
const norm = (s) => String(s || "").toLowerCase().replace(/[\s.,!?…'"“”‘’~\-]/g, "");
// Character-bigram overlap (Dice), 0..1: language-neutral, so it works for Korean too.
export function similarity(a, b) {
  a = norm(a); b = norm(b);
  if (!a || !b) return 0;
  if (a === b) return 1;
  const grams = (s) => { const m = new Map(); for (let i = 0; i < s.length - 1; i++) { const g = s.slice(i, i + 2); m.set(g, (m.get(g) || 0) + 1); } return m; };
  const ga = grams(a), gb = grams(b);
  let inter = 0;
  for (const [g, n] of ga) inter += Math.min(n, gb.get(g) || 0);
  return (2 * inter) / Math.max(1, (a.length - 1) + (b.length - 1));
}

// The first two words (punctuation stripped), e.g. "아니 그게요" / "well eight".
export const opening = (s) => String(s || "").toLowerCase().replace(/[.,!?…'"“”‘’~\-]/g, " ").trim().split(/\s+/).slice(0, 2).join(" ");

// Returns [ok, reason, soft]: soft = only a repetition problem (retry, then keep the model's
// line); anything else (empty, too long, English in Korean, a leak) is hard.
// Hard / soft / repair, judged by one principle: a HARD rejection must be something a real
// fifth grader would never say in this persona and situation.
//   hard   empty; a mostly-English reply in Korean mode; the correct answer handed over by a
//          student whose misconception IS that answer (or echoing their win line).
//   soft   things real children do say: giving in ("선생님 말이 맞는 것 같아요", "I was wrong"),
//          repeating themselves, a few foreign words (민호's Spanish is by design). One
//          retry, then the model's line is kept.
//   repair too long: cut at a sentence boundary, never rejected.
const GIVES_IN_KO = [[/선생님 말이 맞/, "leak:teacher_is_right"], [/이제 알겠어|이제 이해했/, "leak:gives_in"],
  [/제가 틀렸/, "leak:admits_wrong"], [/그러니까 답은/, "leak:says_answer_phrase"]];
const GIVES_IN_EN = [[/\byou'?re right\b/, "leak:teacher_is_right"], [/\bi (get|got) it now\b|\bnow i understand\b/, "leak:gives_in"],
  [/\bi was wrong\b/, "leak:admits_wrong"], [/\bso (it'?s|the answer is)\b/, "leak:says_answer_phrase"]];
export const mostlyLatin = (t) => {
  const letters = (String(t).match(/[A-Za-z\uAC00-\uD7A3]/g) || []).length;
  return letters > 0 && (String(t).match(/[A-Za-z]/g) || []).length / letters > 0.5;
};

export function judgeStudentReply(text, persona, resolved, grade, ko = false, prev = "") {
  let t = (text || "").trim();
  if (!t) return { kind: "hard", rule: "empty", text: t };
  if (ko && mostlyLatin(t)) return { kind: "hard", rule: "english_mostly", text: t };
  const low = t.toLowerCase();
  if (!resolved && contentMisconception(persona)) {
    const pats = [...CONTENT_LEAK_PATTERNS, ...(ko ? CONTENT_LEAK_PATTERNS_KO : [])];
    if (pats.some((p) => p.test(ko ? t : low))) return { kind: "hard", rule: "leak:content_answer", text: t };
    const win = String(persona.win_line || "").toLowerCase();
    if (win.length > 20 && low.includes(win.slice(0, 25))) return { kind: "hard", rule: "leak:win_line", text: t };
  }
  const cap = (grade.includes("grade_5") || grade.includes("grade_4")) ? 220 : 280;
  let repaired = null;
  if (t.length > cap || sentenceMarks(t) > 3) {
    t = truncateAtSentence(t, cap, 3);
    repaired = "too_long";
  }
  if (!resolved) {
    for (const [p, rule] of (ko ? GIVES_IN_KO : GIVES_IN_EN)) if (p.test(ko ? t : low)) return { kind: "soft", rule, text: t, repaired };
  }
  if (prev && opening(t) && opening(t) === opening(prev)) return { kind: "soft", rule: "same_opening", text: t, repaired };
  if (prev && similarity(t, prev) >= 0.80) return { kind: "soft", rule: "repeat", text: t, repaired };
  return { kind: "ok", rule: null, text: t, repaired };
}
// Kept for the replay test and callers: [ok, rule, soft].
export function validateStudent(text, persona, resolved, grade, ko = false, prev = "") {
  const j = judgeStudentReply(text, persona, resolved, grade, ko, prev);
  return [j.kind === "ok", j.rule || "ok", j.kind === "soft"];
}
const SOFT_HINT = {
  "leak:teacher_is_right": "don't simply agree with the teacher; say what you think now in your own words",
  "leak:gives_in": "you haven't changed your mind yet; say what you think now",
  "leak:admits_wrong": "you haven't changed your mind yet; say what you think now",
  "leak:says_answer_phrase": "say what you think, not 'the answer is'",
  same_opening: "start differently from your previous line",
  repeat: "move on from your previous line: a new detail, a changed stance, or an answer to what the teacher just did",
};

function parseStudent(raw) {
  const o = parseFirstJson(raw);
  return { text: String(o.text || "").trim(), emotion_shown: String(o.emotion_shown || "thinking").trim() };
}
function scenarioStartingIdea(req) {
  const sc = req.scenario_context || {};
  const active = sc.active_student || {};
  return String(active.opening_line || "").trim();
}
function cannedStudent(verdict, name, req = {}, ko = false) {
  const tag = verdict.move_tags[0] || "";
  const idea = scenarioStartingIdea(req);
  if (ko) {
    const k = CANNED_STUDENT_KO;
    let text = tag === "wait" ? (verdict.wait_time_ok ? k.wait_ok : k.wait) : (k[tag] || "…");
    if (idea && (tag === "elicit" || tag === "revoice")) text = k.idea(idea);
    return { speaker: name, text, emotion_shown: "guarded" };
  }
  const m = { elicit: "Um... okay. Let me try to explain how I was thinking about it.",
    extend: "Wait... when you put it that way, I'm not so sure my first answer was right.",
    revoice: "Yeah... that's what I meant.", tell: "Oh. Okay, I guess.", praise: "...thanks.",
    redirect: "Okay, sorry.", connect: "Um... not a lot, really.", wait: verdict.wait_time_ok ? "...oh. Actually, maybe I had it backwards." : "..." };
  if (idea && (tag === "elicit" || tag === "revoice")) {
    m[tag] = `I was thinking: ${idea}`;
  }
  return { speaker: name, text: m[tag] || "...", emotion_shown: "guarded" };
}
async function generateStudent(req, persona, verdict, key, ko = false, d = newDiag()) {
  const name = persona.display_name || "Student";
  if (!key) {
    Object.assign(d, { source: "fallback", rule: "no_key" });
    return cannedStudent(verdict, name, req, ko);
  }
  const resolved = !!(req.runtime_state || {}).misconception_resolved;
  const grade = String(persona.grade_band || "");
  let messages = studentMessages(req, persona, verdict, ko);
  const prev = repeatCheckApplies(req, verdict) ? lastStudentLine(req) : "";
  let keep = null;     // a model line whose only problems were soft
  for (const temp of [0.75, 0.4]) {
    d.attempts += 1;
    let raw;
    try {
      raw = await callWithUpstreamRetry(() => callOpenRouter(messages, key, "google/gemini-2.5-flash-lite", temp, 200), d);
    } catch (e) {
      d.rule = "upstream:" + (e && e.status ? e.status : "network");
      logFallback("student", d.rule, { ko });
      break;   // already retried once with backoff
    }
    let out;
    try {
      out = parseStudent(raw);
    } catch (_e) {
      d.rule = "parse_error";
      d.rejected.push(String(raw).slice(0, 400));
      logFallback("student_rejected", d.rule, { ko, temp });
      continue;
    }
    const j = judgeStudentReply(out.text, persona, resolved, grade, ko, prev);
    const made = !ko && !asksAboutNow((req.teacher_move || {}).text) && verdict.move_tags[0] === "connect" && unlistedPastime(out.text, persona,
      [scenarioStartingIdea(req), ...(req.dialogue_tail || []).map((x) => x.text || "")].join(" "));
    if (made && j.kind !== "hard") Object.assign(j, { kind: "hard", rule: "invented_pastime",
      hint: `"${made}" is not true of you; answer only from your set facts (${interestsOf(persona)})` });
    if (j.repaired) d.repaired = j.repaired;
    if (j.kind === "ok") {
      d.source = (d.attempts > 1 || d.upstream_retries) ? "retry" : "model";
      return { speaker: name, text: j.text, emotion_shown: out.emotion_shown };
    }
    d.rule = j.rule;
    d.rejected.push(out.text);
    logFallback("student_rejected", j.rule, { ko, temp, kind: j.kind });
    if (j.kind === "soft") keep = { text: j.text, emotion_shown: out.emotion_shown };
    const hint = j.hint || SOFT_HINT[j.rule] || `that reply was rejected (${j.rule})`;
    messages = [...messages, { role: "system", content: `Try again: ${hint}. Stay in your misconception, grade-band, 1-2 short sentences.${ko ? " Natural Korean 해요체 only." : ""} JSON only.` }];
  }
  if (keep) {   // soft problems only: the model's line beats a fixed one
    d.source = "retry";
    return { speaker: name, text: keep.text, emotion_shown: keep.emotion_shown };
  }
  d.source = "fallback";
  return cannedStudent(verdict, name, req, ko);
}

// --- adaptive coach ----------------------------------------------------------
function coachTip(verdict, ko = false) {
  const tag = verdict.move_tags[0] || "";
  if (ko) return COACH_TIPS_KO[tag] || "가르치는 수를 하나 골라요.";
  const tips = { elicit: "Good eliciting move. Press on the crack in his reasoning.",
    extend: "Nice press. He is reasoning it through himself.", revoice: "Revoicing makes his thinking public.",
    tell: "You took over the thinking; engagement dropped. Try eliciting first.",
    praise: "Name the specific behavior, not 'good job'.", redirect: "Use the least-intrusive redirect that works.",
    wait: "Hold the pause 3 to 5 seconds; let him fill the silence." };
  return tips[tag] || "Pick a teaching move.";
}
async function makeCoach(req, persona, verdict, key, ko = false, d = newDiag()) {
  if (!key) {
    Object.assign(d, { source: "fallback", rule: "no_key" });
    return coachTip(verdict, ko);
  }
  try {
    const rs = req.runtime_state || {};
    const tag = verdict.move_tags[0] || "";
    const hist = (req.move_history || []).slice(-6).map((h) => `- ${h.tag || "?"}  [targets=${h.targets ? "true" : "false"}]`).join("\n") || "(this is the first move)";
    const tail = (req.dialogue_tail || []).slice(-6).map((d) => `${d.speaker || "?"}: ${d.text || ""}`).join("\n") || "(start of conversation)";
    const repl = {
      "[[TARGET_BEHAVIOR]]": String(req.target_behavior || persona.target_label || "the target teaching skill"),
      "[[WIN_MOVES]]": (req.win_moves || persona.win_moves || []).join(", "),
      "[[RESOLVED]]": rs.misconception_resolved ? "true" : "false",
      "[[TURN]]": String(rs.turns_elapsed || (req.move_history || []).length + 1),
      "[[MOVE_TAG]]": tag || "(spoke)",
      "[[TARGETS]]": verdict.targets_misconception ? "IS" : "is NOT",
      "[[WAIT_OK]]": verdict.wait_time_ok ? "true" : "false",
      "[[UNDERSTANDING]]": String(Math.round((rs.understanding ?? 0.15) * 100) / 100),
      "[[MOVE_HISTORY]]": hist, "[[DIALOGUE_TAIL]]": tail,
    };
    let sys = COACH_PROMPT;
    for (const [k, v] of Object.entries(repl)) sys = sys.split(k).join(v);
    sys += `\n\n# SCENARIO-SPECIFIC LESSON CONTEXT\n${scenarioBrief(req)}\nUse the scenario context to coach the teacher's move, but do not reveal the content answer or final resolution.`;
    if (ko) sys += "\n" + coachRulesKo(tag);
    let messages = [{ role: "system", content: sys },
      { role: "user", content: "Give your one coaching note now. JSON only." }];
    let softTip = "";     // a model tip whose only problem was style
    for (const temp of [0.4, 0.2]) {      // one retry if the voice is off
      d.attempts += 1;
      let raw;
      try {
        // 220 tokens: a Korean tip of ~90 syllables plus the JSON wrapper did not fit in 120.
        raw = await callWithUpstreamRetry(() => callOpenRouter(messages, key, "google/gemini-2.5-flash-lite", temp, 220), d);
      } catch (e) {
        d.rule = "upstream:" + (e && e.status ? e.status : "network");
        logFallback("coach", d.rule, { ko });
        break;
      }
      let tip;
      try {
        tip = String(parseFirstJson(raw).coach_tip || "").trim();
      } catch (_e) {
        d.rule = "parse_error";
        d.rejected.push(String(raw).slice(0, 400));
        logFallback("coach_rejected", d.rule, { ko, temp });
        continue;
      }
      const [ok, why, hard, fixed] = validateCoach(tip, ko, tag);
      if (fixed) d.repaired = "too_long";
      if (ok) {
        d.source = (d.attempts > 1 || d.upstream_retries) ? "retry" : "model";
        return fixed || tip;
      }
      d.rule = why;
      d.rejected.push(tip);
      logFallback("coach_rejected", why, { ko, temp, hard: !!hard });
      if (!hard) softTip = fixed || tip;
      messages = [...messages, { role: "system", content: `That note was rejected (${why}). One or two short sentences. JSON only.` }];
    }
    if (softTip) {
      d.source = "retry";
      return softTip;
    }
    d.source = "fallback";
    return coachTip(verdict, ko);
  } catch (e) {
    d.source = "fallback";
    d.rule = d.rule || "error:" + String(e && e.message || e).slice(0, 60);
    logFallback("coach", d.rule, { ko, move: verdict.move_tags[0] || "" });
    return coachTip(verdict, ko);
  }
}

// --- entry point -------------------------------------------------------------
export async function handleTurn(req, env) {
  const body = await req.json();
  const key = llmTarget(env);
  const move = body.teacher_move || {};
  const ko = isKorean(body);
  let classified = "";
  if (move.input_mode === "free_text" && (move.text || "").trim()) {
    classified = await classifyMove(move.text, key, ko);
    move.menu_tag = classified;
  }
  const verdict = judge(move, body.win_moves || []);
  const row = verdict._row; delete verdict._row;
  if (classified) verdict.classified_tag = classified;
  const deltas = {
    understanding: row.understanding || 0.0, trust: row.trust || 0.0, engagement: row.engagement || 0.0,
    order: row.order || 0.0, composure: row.composure || 0.0,
  };
  const persona = castPersona(body, ko);
  const sd = newDiag();
  const cd = newDiag();
  const [student, coach] = await Promise.all([
    generateStudent(body, persona, verdict, key, ko, sd),
    makeCoach(body, persona, verdict, key, ko, cd),
  ]);
  const texts = includeRejected(req);
  return { session_id: body.session_id || "web", judge: verdict, meter_deltas: deltas,
    student_utterance: student, coach_tip: coach,
    diag: { student: finishDiag(sd, texts), coach: finishDiag(cd, texts) } };
}
