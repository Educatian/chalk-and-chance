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

static func who(pid: String) -> String:
	return str(_all()["names"][pid][1 if lang() == "ko" else 0])
