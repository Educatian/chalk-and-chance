// What is in front of the student right now: the task, the words on their own paper and, in the
// crisis lesson, the state of the room. Without it a question such as "What happened?" or "How did
// you get that answer?" left the model only the child's hobbies or feelings to answer with.
import { WORK, CASTS } from "./gamedata.js";

const own = (o, k) => (o && Object.prototype.hasOwnProperty.call(o, k) ? o[k] : undefined);

// The crisis lesson has no paper of its own in student_work.json.
const CRISIS = {
  en: { task: "Which is bigger, 1/8 or 1/4?", room: "The projector just died in the middle of this problem, a chair fell over, and the room is loud." },
  ko: { task: "1/8과 1/4 중 어느 것이 더 큰가요?", room: "이 문제를 풀던 중에 프로젝터가 꺼졌고, 의자가 하나 넘어졌고, 교실이 시끄러움." },
};

const NOW = /\bwhat(?:'s| is| was| has)? (?:just )?(?:happen\w*|wrong|the matter|going on|bothering)|\bare you (?:ok|okay|all ?right|upset|mad|sad|angry|frustrated|worried|stressed)\b|\byou (?:look|seem|sound) (?:really |so |very |a (?:bit|little) |kind of )?(?:upset|mad|sad|angry|frustrated|worried|stressed|down|tired)\b|\bhow (?:are|do) you (?:feel\w*|doing)\b|\bfeel(?:ing)? right now\b|무슨 ?일|왜 그래|왜 그러|괜찮|기분|속상|화났|화가 |힘들어 ?보|뭐가 문제|뭐가 잘못|마음이 어/i;
const LIFE = /\b(?:home|after school|outside (?:of )?(?:school|class)|weekends?|vacation|holidays?|yesterday|last night|hobb\w+|like to|like doing|favou?rite|for fun|free time|family|sister|brother|grandm\w+|pets?|interests?|good at)\b|집에서|방과|주말|방학|어제|취미|좋아하|가족|동생|할머니|학교 밖|학교 끝|평소|쉬는 날|잘하는 거/i;

// Is the teacher asking about this moment (what happened, what is wrong, how they feel) and not
// about life outside school? "What happened this weekend?" is about their life.
export const asksAboutNow = (text) => {
  const t = String(text || "").replace(/’/g, "'");
  return NOW.test(t) && !LIFE.test(t);
};

// A question about life outside school: the scene is left out, or it takes over the answer. "Would you
// like to explain?" and anything with the lesson in it is no such question.
const LESSON = /\d|\bwould you like|\b(?:fraction|answer|problem|question|explain|paper|piece|bar|solve|think|read|story|force|decimal)|분수|답|문제|설명|종이|조각|막대|풀었|생각/i;
export const asksAboutLife = (text) => {
  const t = String(text || "").replace(/’/g, "'");
  return LIFE.test(t) && !LESSON.test(t);
};

// Neither an answer nor a try at one ("1) 1/4 ?") is on the paper. The reading task has no two sides to pick from.
export const undecided = (sid, paper) => sid !== "reading_main_idea" && !paper.answer && !paper.wrote.some((w) => /1\/[48]|0\.4?5/.test(w));

export function sceneBrief(req, ko = false) {
  const lang = ko ? "ko" : "en";
  const sid = String(req.scenario_id || (req.scenario_context || {}).id || "");
  const pid = String(req.active_persona_id || "");
  const crisis = sid === "gym_capstone" ? CRISIS[lang] : null;
  const work = own(WORK, sid);
  const task = crisis ? crisis.task : work ? work.task[lang] : "";
  if (!task) return "";       // an imported lesson: only its own title and objectives are known
  const out = [`task in front of you: ${task}`];
  // English papers belong to the child in this mission's role; older games send no role.
  const seat = own(own(CASTS, sid), pid) || {};
  const paper = work && (ko || seat.role === req.role_id) ? own(work[lang], pid) : undefined;
  if (paper) {
    out.push(`on your paper: ${paper.wrote.length ? paper.wrote.map((w) => `"${w}"`).join(" / ") : "(no words)"}; ` +
      `your answer so far: ${paper.answer || "none"}`);
    // A child whose paper is right was talked out of it by the rules against giving the reasoning away.
    if (/^[\d./]+$/.test(paper.answer || "") && !(req.runtime_state || {}).misconception_resolved) {
      out.push(`You say ${paper.answer} is the bigger one. Never say ${paper.answer} is smaller or that the other one is bigger; if you cannot explain it well, still keep this answer.`);
    }
    if (undecided(sid, paper) && !(req.runtime_state || {}).misconception_resolved) {
      out.push("You have NOT decided. Never say or hint which one is right, bigger or smaller, and give no reason for either: say what you looked at in the task and that you got stuck there.");
    }
  }
  if (crisis) out.push(`the room right now: ${crisis.room}`);
  return `

# WHAT IS IN FRONT OF YOU
${out.join("\n")}
- If the teacher asks how you got your answer, what you think, or to explain or show your work: say one concrete thing about THIS task, with its own numbers or words (what you compared, wrote or looked at, or the exact place you are stuck). A shy, bored or upset student still says that one thing; a feeling or a habit alone is not an answer.
- If the teacher asks what happened, what is wrong or how you feel: answer from your starting idea and what is going on right now, never with hobbies, family or life at home.
- Do not read this block aloud, and do not give a correct reason that you do not have.`;
}
