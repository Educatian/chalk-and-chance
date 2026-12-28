extends RefCounted
## Every word in the real-classroom mode, in one file the owner can read as a table:
## data/real_class/lines.json. Kept apart from the game's own translations.
const PATH := "res://data/real_class/lines.json"
static var _d: Dictionary = {}

static func _all() -> Dictionary:
	if _d.is_empty():
		_d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _d

static func lang() -> String:
	return "ko" if str(GameState.get_setting("language", "en")) == "ko" else "en"

static func say(key: String) -> String:
	return str(_all()["lines"].get(key, {}).get(lang(), key))

## The same line with a pupil in it: {name}, and {friend} for the one at the next desk.
static func about(key: String, pid: String, friend := "") -> String:
	return say(key).format({"name": names([pid]), "friend": names([friend]) if friend != "" else ""})

## Spoken to a pupil.
static func to(key: String, pid: String) -> String:
	return say(key).format({"name": calling(pid)})

static func who(pid: String) -> String:
	return str(_all()["names"][pid][1 if lang() == "ko" else 0])

## A Korean name takes a different ending when it closes on a consonant: 하은아, 준서야; 하은이가, 준서가.
static func _closed(n: String) -> bool:
	var c := n.unicode_at(n.length() - 1) - 0xAC00
	return c >= 0 and c < 11172 and c % 28 != 0

static func calling(pid: String) -> String:
	var n := who(pid)
	return n if lang() != "ko" else n + ("아" if _closed(n) else "야")

## Names inside a sentence, one or several.
static func names(pids: Array) -> String:
	if lang() != "ko":
		return " and ".join(pids.map(who)) if pids.size() < 3 else ", ".join(pids.slice(0, -1).map(who)) + ", and " + who(pids[-1])
	return ", ".join(pids.map(func(p): return who(p) + ("이" if _closed(who(p)) else "")))
