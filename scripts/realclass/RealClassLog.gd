extends RefCounted
## The mode's own diary: user://real_class.json on this device, apart from the game save. Nothing in
## it is sent anywhere, and no part of the main game reads it. No names, no text the player typed.
const PATH := "user://real_class.json"
const KEEP := 40

static func read(path := PATH) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d.get("runs", []) if d is Dictionary and d.get("runs") is Array else []

static func add(run: Dictionary, path := PATH) -> void:
	var runs := read(path)
	runs.append(run)
	if runs.size() > KEEP:
		runs = runs.slice(runs.size() - KEEP)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": 1, "runs": runs}))
		f.close()

## A cause for the next run, never the one you just had.
static func next_cause(causes: Array, path := PATH) -> String:
	var runs := read(path)
	var pool := causes.duplicate()
	if not runs.is_empty():
		pool.erase(str(runs.back().get("cause", "")))
	return str(pool[randi() % pool.size()])
