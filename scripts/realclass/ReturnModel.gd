extends RefCounted
## Why a disruption comes back. One cause a run; stopping it is easy, and how soon and how strongly
## it returns depends on whether what you did touched the cause. It never fails you and never scores you.
## Pure rules: no nodes, no saves, no events of the main game. All numbers are in
## data/real_class/tuning.json, and they are design guesses.
const TUNING := "res://data/real_class/tuning.json"
const CAUSES := ["hard", "friend", "attention"]
const FITS := {"hard": "paper", "friend": "seat", "attention": "job"}

var T: Dictionary = {}
var cause := "hard"
var t := 0.0
var phase := "calm"            # calm, loud, stopping, answer (they talk back), watched (the class stares)
var strength := 1.0
var next_in := 20.0            # until it starts, or starts again
var fit := 0.0                 # 0 cause untouched, 0.5 partly, 1 met
var same := 0                  # the same instruction, this many times in a row
var last := ""                 # the last thing you did about it
var loud_for := 0.0
var returns := 0
var promised := false
var agreed: Array = []         # what the class practised before the bell: door, signal, token
var worn := 0.0                # how much the hand signal has been used lately
var hush: Array = []           # moments it paused because you had turned away
var log: Array = []            # {t, what, ...} kept on this device only
var _rng := RandomNumberGenerator.new()
var _started := false
var _argued := false
var _talked := 0
var _said := 0
var _wait := 0.0
var _after_signal := 0.0
var _far := false
var _near := false
var _facing := true

func setup(why: String, seed_: int, tuning: Dictionary = {}) -> RefCounted:
	T = tuning if not tuning.is_empty() else JSON.parse_string(FileAccess.get_file_as_string(TUNING))
	cause = why
	_rng.seed = seed_
	next_in = float(T["first"]["at"]) + _rng.randf_range(-1.0, 1.0) * float(T["first"]["spread"])
	return self

## The agreements made before the bell. Call once, before the first tick.
func agree(what: Array) -> void:
	agreed = what.duplicate()
	if "door" in agreed:
		next_in += float(T["door"]["later"])

## How well the hand signal pulls right now: 1 when it is fresh, less after each use, back with rest.
func pull() -> float:
	return pow(float(T["signal"]["worn"]), worn)

func _note(what: String, more: Dictionary = {}) -> void:
	var e := {"t": snappedf(t, 0.1), "what": what}
	e.merge(more)
	log.append(e)

func _soon(x: float) -> float:
	return x * _rng.randf_range(1.0 - float(T["jitter"]), 1.0 + float(T["jitter"]))

## `near`: the teacher stands at the desk. `facing`: the teacher faces the class, not the board.
func tick(dt: float, near: bool, facing: bool) -> void:
	_near = near
	_facing = facing
	if phase == "answer":             # the clock waits while you choose your words
		return
	t += dt
	worn = maxf(0.0, worn - dt / float(T["signal"]["rest"]))
	match phase:
		"calm":
			if near:
				if _started:
					next_in = maxf(next_in, float(T["near"]["after"]) * (float(T["fit"]["near_bonus"]) if fit >= 1.0 else 1.0))
				else:
					next_in = maxf(next_in, float(T["cue_lead"]))
				return
			next_in -= dt
			if next_in <= 0.0 and (cause != "attention" or facing):    # no point in it if you are not looking
				_start()
		"loud":
			loud_for += dt
			if not audible():
				hush.append(snappedf(t, 0.1))
			if near:
				_note("near")
				_did("near")
				_stop(float(T["near"]["after"]) * (float(T["fit"]["near_bonus"]) if fit >= 1.0 else 1.0))
			elif strength < float(T["weak"]["below"]) and loud_for >= float(T["weak"]["lasts"]):
				_note("faded")
				_stop(float(T["fit"]["again"]) if fit >= 1.0 else float(T["near"]["after"]))
		"stopping":
			loud_for += dt
			_wait -= dt
			if near or _wait <= 0.0:
				_stop(_say_after() if last != "signal" else _after_signal)
		"watched":
			_wait -= dt
			if _wait <= 0.0:
				phase = "calm"
				next_in = _soon(float(T["talk_back"]["argue_after"]))

## Heard in the room right now. For attention it goes quiet the moment you turn to the board.
func audible() -> bool:
	return phase in ["loud", "stopping"] and (cause != "attention" or _facing)

## The cue comes back a little before the noise does.
func restless() -> bool:
	return phase == "calm" and (not _started or next_in <= float(T["cue_lead"]) or fit < 1.0)

func spreading() -> bool:
	return audible() and loud_for >= float(T["spread_after"]) * (float(T["token"]["spread"]) if "token" in agreed else 1.0) and strength >= float(T["weak"]["below"])

func _start() -> void:
	strength = float(T["strength"]["argued"] if _argued else (T["strength"]["fit"] if fit >= 1.0 else (T["strength"]["half"] if fit > 0.0 else T["strength"]["plain"])))
	phase = "loud"
	loud_for = 0.0
	if _started:
		returns += 1
	_note("back" if _started else "start", {"strength": strength, "after": last, "same": same, "fit": fit, "argued": _argued})
	_started = true
	_argued = false

func _stop(again_in: float) -> void:
	phase = "calm"
	next_in = _soon(again_in)

func _did(what: String) -> void:
	if what != "say":
		same = 0
	last = what

func _say_after() -> float:
	var x := float(T["say"]["after"]) * pow(float(T["say"]["repeat"]), maxf(0.0, same - 1.0))
	return maxf(x, float(T["say"]["least"])) * (float(T["fit"]["near_bonus"]) if fit >= 1.0 else 1.0)

## Something you did for a pupil who was not the one talking. It changes nothing here.
func note_other(what: String, pid: String) -> void:
	_note("other_" + what, {"who": pid})

## What you do about it: "say", "paper", "seat", "job", "name" or "signal". Returns true if he talks back.
func respond(what: String) -> bool:
	if phase in ["answer", "watched"]:
		return false
	if what == "name":
		_name_it()
		return false
	if what == "signal":
		_signal()
		return false
	if what == "say":
		same = same + 1 if last == "say" else 1
		last = "say"
		_said += 1
		_note("say", {"same": same, "near": _near})
		if not phase in ["loud", "stopping"]:
			return false
		var odds := float(T["talk_back"]["near"] if _near else T["talk_back"]["far"]) * (float(T["token"]["talk_back"]) if "token" in agreed else 1.0)
		if _said > 1 and _talked < int(T["talk_back"]["most"]) and _rng.randf() < odds:
			_talked += 1
			phase = "answer"
			_note("talk_back")
			return true
		phase = "stopping"
		_wait = float(T["say"]["stop"]) * same
		return false
	_did(what)
	_note(what)
	if FITS[cause] == what:
		var again := fit >= 1.0
		if what == "job" and not again:
			fit = maxf(fit, 0.5)               # a job helps; hearing that it went well helps more
			_stop(float(T["fit"]["half"]))
		else:
			fit = 1.0
			_stop(float(T["fit"]["again"] if again else T["fit"]["after"]))
	elif fit >= 1.0:
		_stop(maxf(float(T["misfit"]["after"]), minf(next_in, float(T["fit"]["after"])) if phase == "calm" else float(T["near"]["after"])))
	else:
		_stop(float(T["misfit"]["after"]))
	return false

## One hand up for the whole class. It stops the noise and leaves the cause alone.
func _signal() -> void:
	var p := pull()
	_did("signal")
	_note("signal", {"pull": snappedf(p, 0.01)})
	if phase in ["loud", "stopping"]:
		phase = "stopping"
		_wait = float(T["signal"]["stop"]) / p
		_after_signal = maxf(float(T["signal"]["least"]), float(T["signal"]["after"]) * p) * (float(T["fit"]["near_bonus"]) if fit >= 1.0 else 1.0)
	worn += 1.0

func can_name() -> bool:
	return phase == "calm"

func _name_it() -> void:
	if not can_name():
		return
	_note("name")
	same = 0
	last = "name"
	if cause != "attention":
		next_in += float(T["name"]["other"])
	elif fit >= 0.5:
		fit = 1.0
		next_in = maxf(next_in, _soon(float(T["fit"]["after"])))
	else:
		next_in = maxf(next_in, _soon(float(T["name"]["alone"])))

## Your answer to the talk-back: "short", "later" or "argue".
func answer(how: String) -> void:
	if phase != "answer":
		return
	_note(how)
	_did(how)
	match how:
		"short":
			_stop(float(T["talk_back"]["short_after"]))
		"later":
			promised = true
			_stop(float(T["talk_back"]["later_after"]))
		"argue":
			phase = "watched"
			_wait = float(T["talk_back"]["watch"])
			_argued = true
