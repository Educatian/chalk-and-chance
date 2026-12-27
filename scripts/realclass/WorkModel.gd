extends RefCounted
## The class that never stops: who gets stuck while everyone works, and how long they hold out. Four pupils
## need a hand, sometimes two or three at a time; the talker is ReturnModel's business.
## Nothing here fails you or scores you. Pure rules: no nodes, no saves. Numbers are in
## data/real_class/tuning.json under "work", and they are design guesses.
const KINDS := ["start", "check", "quiet"]

var T: Dictionary = {}
var t := 0.0
var plan: Array = []           # {at, who, kind}, still to come
var desks := {}                # pid -> what is going on at that desk, while something is
var log: Array = []            # {t, what, who, ...} kept on this device only
var _rested := {}              # when each one was last helped to the end
var news: Array = []           # [what, pid] for the room to show, emptied by it

func setup(plan_: Array, tuning: Dictionary) -> RefCounted:
	T = tuning
	plan = plan_.duplicate(true)
	return self

func _note(what: String, who: String, more := {}) -> void:
	var e := {"t": snappedf(t, 0.1), "what": what, "who": who}
	e.merge(more)
	log.append(e)

## "", "quiet" (stuck, no hand yet), "hand", "with" (you are there), "alone" (left halfway), "down" (gave up waiting)
func state(pid: String) -> String:
	return str(desks[pid]["state"]) if desks.has(pid) else ""

func waits(pid: String) -> bool:
	return state(pid) in ["quiet", "hand", "alone", "down"]

func hands() -> Array:
	return desks.keys().filter(func(p): return state(p) == "hand")

## How many desks want you now.
func open() -> int:
	return desks.size()

func tick(dt: float, now: float, noisy: bool) -> void:
	t = now
	while not plan.is_empty() and float(plan[0]["at"]) <= t:
		if t > float(T["length"]) - float(T["last_call"]):
			plan.clear()
			break
		if open() + int(noisy) >= int(T["at_once"]) or desks.has(plan[0]["who"]) or t - float(_rested.get(plan[0]["who"], -99.0)) < float(T["rest"]):
			break                                # never more than this at a time: it comes when there is room
		var d: Dictionary = plan.pop_front()
		desks[d["who"]] = {"kind": d["kind"], "state": "quiet" if d["kind"] == "quiet" else "hand", "wait": 0.0, "clock": 0.0,
			"parts": int(d["parts"]), "cells": {}, "need": 4, "came": 0}
		if d["kind"] == "check":                 # half of it is done already
			desks[d["who"]]["cells"] = {0: true, 1: true}
		_note("stuck" if d["kind"] == "quiet" else "hand", d["who"], {"kind": d["kind"]})
		if d["kind"] != "quiet":
			news.append(["hand", d["who"]])
	for pid in desks.keys():
		var d: Dictionary = desks[pid]
		match str(d["state"]):
			"quiet":
				d["wait"] += dt
				if d["wait"] >= float(T["quiet_for"]):
					_up(pid)
			"hand":
				d["wait"] += dt
				d["clock"] += dt
				if d["clock"] >= float(T["patience"]):
					d["state"] = "down"
					d["clock"] = float(T["down_for"])
					_note("down", pid, {"wait": snappedf(d["wait"], 1.0)})
					news.append(["down", pid])
			"alone", "down":
				d["wait"] += dt
				d["clock"] -= dt
				if d["clock"] <= 0.0:
					if d["state"] == "alone" and d["cells"].size() % 2 == 1 and d["cells"].size() < int(d["need"]) - 1:
						for i in int(d["parts"]):         # it was their turn, and that much they can do
							if not d["cells"].has(i):
								d["cells"][i] = true
								break
					_up(pid)

func _up(pid: String) -> void:
	desks[pid]["state"] = "hand"
	desks[pid]["clock"] = 0.0
	_note("hand", pid, {"kind": desks[pid]["kind"]})
	news.append(["hand", pid])

## You stop beside somebody who needs you. Returns what to show in front of you.
func come(pid: String, talking := "") -> Dictionary:
	var d: Dictionary = desks[pid]
	var others := desks.keys().filter(func(p): return p != pid and state(p) in ["hand", "down"])
	_note("visit", pid, {"from": d["state"], "wait": roundi(d["wait"]), "others": others, "talking": talking, "back": d["came"] > 0})
	d["state"] = "with"
	d["came"] += 1
	return d

## A part is done; `theirs` when the pupil did it. True once that was the last one.
func step(pid: String, cell: int, theirs: bool) -> bool:
	desks[pid]["cells"][cell] = theirs
	return desks[pid]["cells"].size() >= int(desks[pid]["need"])

func finish(pid: String) -> void:
	_note("done", pid)
	_rested[pid] = t
	desks.erase(pid)

## You walk off before the end: the page stays as far as it got.
func leave(pid: String) -> void:
	var d: Dictionary = desks[pid]
	d["state"] = "alone"
	d["wait"] = 0.0
	d["clock"] = float(T["alone_for"])
	_note("left", pid, {"got": d["cells"].size()})
