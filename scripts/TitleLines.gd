extends RefCounted
## The words on the first page: what pupils say at the windows, and where a returning player left
## off. Read from data/title/lines.json. Reads the save, never writes it.
const Content = preload("res://scripts/Content.gd")
const PATH := "res://data/title/lines.json"
static var _d: Dictionary = {}

static func all() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _d

static func _in_language(line: Dictionary) -> String:
	return str(line["ko" if str(GameState.get_setting("language", "en")) == "ko" else "en"])

static func spoken(scene: String, part: String, n: int) -> String:
	var pool: Array = all()["windows"][scene][part]
	return _in_language(pool[n % pool.size()])

static func _say(key: String) -> String:
	return _in_language(all()["left_off"][key])

static func _title(id: String, fallback := "") -> String:
	var path := "res://data/scenarios/%s.json" % id
	var cfg = Content.json(path) if id != "" and FileAccess.file_exists(path) else null
	return (str(cfg.get("title", fallback)) if cfg is Dictionary else fallback).split("  -  ")[0]

## Only what this device already saved: the lesson finished last, or the one lesson that was
## started, and the badges. Empty for someone new, and when the save cannot say which was last.
static func left_off() -> String:
	var bits: Array = []
	var last := {}
	for r in GameState.leaderboard_records:
		if r is Dictionary and float(r.get("unix", 0.0)) > float(last.get("unix", 0.0)):
			last = r
	var title := _title(str(last.get("scenario_id", "")), str(last.get("title", "")))
	if title != "":
		bits.append(_say("last").format({"title": title}))
	elif GameState.attempts.size() == 1:
		title = _title(str(GameState.attempts.keys()[0]).trim_prefix("lecture:"))
		if title != "":
			bits.append(_say("started").format({"title": title}))
	var n := GameState.badges.size()
	if n > 0:
		bits.append(_say("badge" if n == 1 else "badges").format({"n": n}))
	return "  ·  ".join(bits)

static func menu(key: String) -> String:
	return _in_language(all()["menu"][key])
