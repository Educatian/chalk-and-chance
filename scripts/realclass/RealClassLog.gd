extends RefCounted
## The mode's own diary on this device, apart from the game save: user://real_class.json, and a second
## one for the new edition, so neither moves the other's turn order. Nothing in
## it is sent anywhere, and no part of the main game reads it. No text the player typed. It also keeps
## this device's seed and how many lessons have begun, so the pupils take turns across plays.
const PATH := "user://real_class.json"
const NEW_PATH := "user://real_class_new_edition.json"
const KEEP := 40

static func here() -> String:
	return NEW_PATH if load("res://scripts/Edition.gd").on() else PATH

static func _all(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

static func _put(d: Dictionary, path: String) -> void:
	d["version"] = 2
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()

static func read(path := PATH) -> Array:
	var d := _all(path)
	return d["runs"] if d.get("runs") is Array else []

static func add(run: Dictionary, path := PATH) -> void:
	var d := _all(path)
	var runs := read(path)
	runs.append(run)
	d["runs"] = runs.slice(maxi(0, runs.size() - KEEP))
	_put(d, path)

## Which play this is: {seed, play}. A given seed (0 or more) starts its own count from the first play.
static func place(given := -1, path := PATH) -> Dictionary:
	var d := _all(path)
	if given >= 0 and int(d.get("seed", -1)) != given:
		return {"seed": given, "play": 0}
	return {"seed": int(d.get("seed", randi() % 1000000)), "play": int(d.get("plays", 0))}

## Class has started, so this pupil's turn is used up, whether or not the lesson is finished.
static func begun(at: Dictionary, path := PATH) -> void:
	var d := _all(path)
	d["seed"] = int(at["seed"])
	d["plays"] = int(at["play"]) + 1
	_put(d, path)
