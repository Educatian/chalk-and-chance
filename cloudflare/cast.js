// Who the student is this turn: the child (PERSONAS) in the role the game sent (role_id).
// Older clients send no role_id and get the child's own original role, exactly as before.
// Same rule as scripts/Cast.gd. Korean has no role texts yet, so it stays original too.
import { PERSONAS, ROLES, CASTS } from "./gamedata.js";
import { personaFor } from "./locale.js";

const own = (o, k) => (Object.prototype.hasOwnProperty.call(o, k) ? o[k] : undefined);

export function castPersona(body, ko = false) {
  const id = String(body.active_persona_id || "");
  const child = own(PERSONAS, id);
  const role = own(ROLES, String(body.role_id || ""));
  if (ko || !child || !role) return personaFor(id, child || body.frozen_persona || {}, ko);
  const seat = own(own(CASTS, String(body.scenario_id || "")) || {}, id) || {};
  const here = seat.role === role.role_id ? seat : {};   // this mission's own lines for the seat
  const ks = { ...(role.knowledge_state || {}) };
  if (here.misconception) ks.frozen_misconception = here.misconception;
  return { ...role, persona_id: id, display_name: child.display_name, grade_band: child.grade_band,
    strengths: child.strengths, asset_note: child.asset_note, assets: child.assets, knowledge_state: ks,
    target_label: here.target_label || role.target_label, win_line: here.win_line || role.win_line };
}

// What the child does and loves, from the child's own record that the Connect button reads:
// asset_note (the line Connect shows in English) and the `assets` list beside it. asset_note
// has no Korean yet, so Korean uses the overlay's `assets` (merged by locale.js).
export function interestsOf(persona, ko = false) {
  const list = Array.isArray(persona.assets) ? persona.assets.join("; ") : "";
  return [ko ? "" : persona.asset_note, list].filter(Boolean).join(" Also: ");
}

// Prompt block for a child whose interests are set; "" for one without (custom personas).
export function interestsRule(persona, ko = false) {
  const facts = interestsOf(persona, ko);
  if (!facts) return "";
  return `

# LIFE OUTSIDE THE LESSON (${persona.display_name || "this student"})
Set facts: ${facts}
- ONLY when the teacher's newest words ask about interests, hobbies, family, weekends or life outside school: answer that question first, whatever your mood, with these set facts and nothing else, in the child's own words${ko ? "" : " and in English"}.
- Those facts are the whole record. Never make up another hobby, sport, club, game, movie, trip, pet, relative or family detail; a typical guess is wrong for this child unless it is listed. A weekend was spent on the set facts. If asked for more, say there isn't much else.
- In every other turn, including all ordinary lesson talk, do not bring these facts up (unless the starting idea below is already about them).
- Talking about this changes nothing about what the child understands.`;
}

// A pastime the reply names that is neither in the child's set facts nor in what was already
// said (`context`), or "". English only; used on turns where the teacher asks about their life.
const PASTIMES = /\b(soccer|football|basketball|baseball|softball|hockey|tennis|volleyball|swimming|skateboard\w*|karate|gymnastics|danc(?:e|ing)|guitar|piano|drums|beats|music|movies?|games?)\b/gi;
export function unlistedPastime(text, persona, context = "") {
  const facts = interestsOf(persona);
  if (!facts) return "";
  const known = `${facts} ${context}`.toLowerCase();
  return (String(text || "").toLowerCase().match(PASTIMES) || []).find((w) => !known.includes(w.replace(/s$/, ""))) || "";
}

// The same block for a route that only sends the child's id (/lecture_turn).
export function interestsRuleById(id, ko = false) {
  const child = own(PERSONAS, String(id || ""));
  return child ? interestsRule(personaFor(id, child, ko), ko) : "";
}
