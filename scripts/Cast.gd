extends RefCounted
## Who plays which classroom role in a mission.
##
## A child (data/persona_library/<persona_id>.json: name, art, voice, interests, saved bond)
## is separate from a role (data/roles.json: what they need, the paths that reach them, the
## badge). A scenario's "cast" block joins the two and carries this mission's own lines:
##   "cast": {"sam_withdrawn": {"role": "explodes", "opening_line": "...", "win_line": "..."}}
## Without a cast (older imported lessons, or a language whose role lines are not written
## yet) every child keeps the role in their own file, exactly as before.

const Content = preload("res://scripts/Content.gd")
const ROLES := "res://data/roles.json"
const PERSONA := "res://data/persona_library/%s.json"
## Logged as cast_version: 1 = the original casting (one fixed role per child).
const ORIGINAL := 1
## What belongs to the role. Everything else in the merged record stays the child's.
const ROLE_FIELDS := ["role_id", "target_label", "badge", "win_moves", "connect_resolves", "opening_line",
	"win_line", "subject_context", "hidden_need", "knowledge_state", "answer_flip_policy", "traits",
	"emotion_baseline", "behavior_tendencies", "escalation_triggers", "deescalation_moves", "paths",
	"content_misconception"]
const LINES := ["target_label", "opening_line", "win_line", "connect_line"]

static func scenario(id: String) -> Dictionary:
	var d = Content.json(Game.scenario_path(id))
	return d if typeof(d) == TYPE_DICTIONARY else {}

## True when this scenario is recast AND this language has the role texts. Korean gets
## data/i18n/ko/roles.json last, after its cast lines; until then it plays the original
## casting as a whole, so a Korean line never contradicts the role behind it.
static func active(cfg: Dictionary) -> bool:
	if typeof(cfg.get("cast", null)) != TYPE_DICTIONARY or (cfg["cast"] as Dictionary).is_empty():
		return false
	return Content.lang() == "en" or FileAccess.file_exists("res://data/i18n/%s/roles.json" % Content.lang())

static func version(cfg: Dictionary) -> int:
	return int(cfg.get("cast_version", ORIGINAL + 1)) if active(cfg) else ORIGINAL

static func child(pid: String) -> Dictionary:
	var d = Content.json(PERSONA % pid)
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func role(role_id: String) -> Dictionary:
	var d = Content.json(ROLES)
	var r = d.get(role_id, {}) if typeof(d) == TYPE_DICTIONARY else {}
	return r if typeof(r) == TYPE_DICTIONARY else {}

static func _entry(cfg: Dictionary, pid: String) -> Dictionary:
	var e = cfg["cast"].get(pid, {}) if active(cfg) else {}
	return e if typeof(e) == TYPE_DICTIONARY else {}

static func role_id(cfg: Dictionary, pid: String) -> String:
	var r := str(_entry(cfg, pid).get("role", ""))
	return r if r != "" else str(child(pid).get("role", ""))

## The lines this scenario writes for this child ({} when it writes none).
static func lines(cfg: Dictionary, pid: String) -> Dictionary:
	var ov = cfg.get("persona_overrides", {})
	var po = ov.get(pid, {}) if typeof(ov) == TYPE_DICTIONARY else {}
	if typeof(po) != TYPE_DICTIONARY:
		po = {}
	var e := _entry(cfg, pid)
	return e if e.has("opening_line") else po

## The child in this mission: identity from the child, need and scoring from the role,
## words from the mission. {} for an unknown id.
static func persona(cfg: Dictionary, pid: String) -> Dictionary:
	var out := child(pid)
	if out.is_empty():
		return out
	var own_role := str(out.get("role", ""))
	var said := lines(cfg, pid)
	var r := role(str(_entry(cfg, pid).get("role", "")))
	if r.is_empty():
		out["role_id"] = own_role
		if said.has("win_moves") and not out.has("paths"):
			out["win_moves"] = said["win_moves"]
	else:
		for f in ROLE_FIELDS:
			out.erase(f)
			if r.has(f):
				out[f] = r[f]
		out["connect_line"] = "%s %s" % [str(out.get("connect_share", "")), str(r.get("connect_tail", ""))]
		out["asset_hint"] = "%s %s" % [str(out.get("asset_note", "")), str(r.get("asset_use", ""))]
		out["asset_use"] = str(r.get("asset_use", ""))
	for f in LINES:
		if str(said.get(f, "")) != "":
			out[f] = str(said[f])
	return out

## {persona_id: {"role": ...}} of a built-in mission, roles only: imported lessons use the
## table of the mission with the same format, so they never fall back to one role per child.
static func roles_only(scenario_id: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios/%s.json" % scenario_id))
	var out := {}
	if typeof(d) == TYPE_DICTIONARY:
		for pid in d.get("cast", {}):
			out[pid] = {"role": str(d["cast"][pid]["role"])}
	return out

## Log fields for one event: which casting was on, and the role behind persona_id.
static func stamp(e: Dictionary) -> void:
	if not (e.has("scenario_id") or e.has("persona_id")):
		return
	var cfg := scenario(str(e.get("scenario_id", Game.current_scenario_id)))
	if not e.has("cast_version"):
		e["cast_version"] = version(cfg)
	if str(e.get("persona_id", "")) != "" and not e.has("role_id"):
		e["role_id"] = role_id(cfg, str(e["persona_id"]))
