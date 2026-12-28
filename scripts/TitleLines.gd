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
## `save`: another save to read instead of the one in play.
static func left_off(save := {}, fits := Callable()) -> String:
	var records = save.get("leaderboard_records", []) if not save.is_empty() else GameState.leaderboard_records
	var attempts = save.get("attempts", {}) if not save.is_empty() else GameState.attempts
	var badges = save.get("badges", []) if not save.is_empty() else GameState.badges
	var bits: Array = []
	var last := {}
	for r in records if records is Array else []:
		if r is Dictionary and float(r.get("unix", 0.0)) > float(last.get("unix", 0.0)):
			last = r
	var title := _title(str(last.get("scenario_id", "")), str(last.get("title", "")))
	var played := (GameState.last_lesson if save.is_empty() else str(save.get("last_lesson", ""))).trim_prefix("lecture:").trim_prefix("gym:")
	if played != "" and _title(played) != "":       # the Board lists cleared lessons only
		title = _title(played)
	if title != "":
		bits.append(_say("last").format({"title": title}))
	elif attempts is Dictionary and attempts.size() == 1:
		title = _title(str(attempts.keys()[0]).trim_prefix("lecture:"))
		if title != "":
			bits.append(_say("started").format({"title": title}))
	var n: int = badges.size() if badges is Array else 0
	if n > 0:
		bits.append(_say("badge" if n == 1 else "badges").format({"n": n}))
		if bits.size() == 2 and fits.is_valid() and not fits.call("  ·  ".join(bits)):
			bits.pop_back()            # the lesson's whole name before a count cut in half
	return "  ·  ".join(bits)

static func menu(key: String) -> String:
	return _in_language(all()["menu"][key])

static func which(key: String) -> String:
	return _in_language(all()["which"][key])
