extends RefCounted
## New edition, offline only: what each kind of student says before the plain stock lines are used.
## The words are in data/new_edition/role_talk.json ([English, Korean]; Korean lines are drafts).
## They never say whether the move worked: PathJudge and the beat do that.

const PATH := "res://data/new_edition/role_talk.json"

static var _all := {}

static func lines(role: String, tag: String) -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return ((_all.get(role, {}) as Dictionary).get(tag, []) as Array).map(func(l): return str(l[1 if LLMClient.locale() == "ko" else 0]))
