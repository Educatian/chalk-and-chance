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
    strengths: child.strengths, knowledge_state: ks,
    target_label: here.target_label || role.target_label, win_line: here.win_line || role.win_line };
}
