extends RefCounted
## New edition: what a table says when no AI answers, so a group never just "keeps working".
## The words are in data/new_edition/table_talk.json (Korean lines are drafts). Nothing here judges a move.

const PATH := "res://data/new_edition/table_talk.json"
const LOUD := ["misconception", "dominator", "off_task", "explodes"]
const QUIET := ["withdrawn", "quiet_knower", "needs_time", "anxious"]
const LATE := 0.45          # from here on a push shows them the way out of the mistake

static var _all := {}
static var _said := {}

## {speaker, text} for a move. `out`: their thinking was already on the table before this move.
static func reply(scenario_id: String, members: Array, tag: String, out: bool, understanding: float, passed_to := -1) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var key := tag
	if tag == "press":
		key = "press_early" if not out else "press_late" if understanding >= LATE else "press"
	var lines: Array = (_all.get(scenario_id, _all["any"]) as Dictionary).get(key, [])
	if lines.is_empty() or members.is_empty():
		return {}
	var n := int(_said.get(scenario_id + key, 0))
	_said[scenario_id + key] = n + 1
	var line: Array = lines[n % lines.size()]
	return {"speaker": str(members[passed_to].get("name", "Group")) if passed_to >= 0 and passed_to < members.size() else _speaker(members, QUIET if key == "redistribute" else LOUD, n), "text": str(line[1 if LLMClient.locale() == "ko" else 0])}

## A quiet one speaks when the turn is passed on, otherwise the ones who usually do.
static func _speaker(members: Array, roles: Array, n: int) -> String:
	var fit := members.filter(func(m): return str(m.get("role_id", "")) in roles)
	var from: Array = members if fit.is_empty() else fit
	return str((from[n % from.size()] as Dictionary).get("name", "Group"))
