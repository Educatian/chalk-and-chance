extends RefCounted
## The class that never stops: who gets stuck while everyone works, and how long they hold out. Everyone but the
## talker gets stuck now and then, sometimes two or three at a time; the talker is ReturnModel's business.
## Nothing here fails you or scores you. Pure rules: no nodes, no saves. Numbers are in
## data/real_class/tuning.json under "work", and they are design guesses.
const PageModel = preload("res://scripts/realclass/PageModel.gd")
const Casting = preload("res://scripts/realclass/Casting.gd")

var T: Dictionary = {}
var t := 0.0
var plan: Array = []           # {at, who, kind, parts, look, quiet}, still to come
var desks := {}                # pid -> what is going on at that desk, while something is
var log: Array = []            # {t, what, who, ...} kept on this device only
var stood: Array = []          # {who, t, to}: where you stood, for the picture in the review
var _rested := {}              # when each one was last helped to the end
var able := {}                 # who finished a page with their own hand and has not passed it on yet
var news: Array = []           # [what, pid] for the room to show, emptied by it

func setup(plan_: Array, tuning: Dictionary) -> RefCounted:
	T = tuning
	plan = plan_.duplicate(true)
	return self

func _note(what: String, who: String, more := {}) -> void:
	var e := {"t": snappedf(t, 0.1), "what": what, "who": who}
	e.merge(more)
	log.append(e)

## "", "quiet" (stuck, no hand yet), "hand", "with" (you are there), "alone" (you have moved on),
## "down" (gave up waiting), "peer" (the one at the next desk is showing them), "idle" (done, and looking at you for what comes next)
func state(pid: String) -> String:
	return str(desks[pid]["state"]) if desks.has(pid) else ""

func waits(pid: String) -> bool:
	return state(pid) in ["quiet", "hand", "alone", "down"]

func hands() -> Array:
	return desks.keys().filter(func(p): return state(p) == "hand")

## Who is showing somebody else how it goes: helper -> the one they help.
func helpers() -> Dictionary:
	var out := {}
	for p in desks:
		if state(p) == "peer":
			out[desks[p]["by"]] = p
	return out

## How many desks want you now.
func open() -> int:
	return desks.size()

func tick(dt: float, now: float, noisy: bool) -> void:
	t = now
	while not plan.is_empty() and float(plan[0]["at"]) <= t:
		if t > float(T["length"]) - float(T["last_call"]):
			plan.clear()
			break
		if open() + int(noisy) >= int(T["at_once"]) or desks.has(plan[0]["who"]) or helpers().has(plan[0]["who"]) or t - float(_rested.get(plan[0]["who"], -99.0)) < float(T["rest"]):
			break                                # never more than this at a time: it comes when there is room
		var d: Dictionary = plan.pop_front()
		var quiet: bool = d.get("quiet", false)
		desks[d["who"]] = {"kind": d["kind"], "state": "quiet" if quiet else "hand", "wait": 0.0, "clock": 0.0,
			"page": PageModel.new().setup(d["kind"], int(d["parts"]), int(d.get("look", 0))), "came": 0}
		_note("stuck" if quiet else "hand", d["who"], {"kind": d["kind"]})
		if not quiet:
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
				var by: String = Casting.friend_of(pid)
				if d["clock"] >= float(T["peer_after"]) and able.has(by) and state(by) == "" and not helpers().has(by):
					able.erase(by)
					d["state"] = "peer"
					d["by"] = by
					d["clock"] = float(T["peer_for"])
					_note("peer", pid, {"by": by, "wait": snappedf(d["wait"], 1.0)})
					news.append(["peer", pid])
				elif d["clock"] >= float(T["patience"]):
					d["state"] = "down"
					d["clock"] = float(T["down_for"])
					_note("down", pid, {"wait": snappedf(d["wait"], 1.0)})
					news.append(["down", pid])
			"alone", "down":
				d["wait"] += dt
				d["clock"] -= dt
				if d["state"] == "alone" and d["page"].ready() and d["clock"] < float(T["alone_for"]) * 0.75:
					d["beat"] = float(d.get("beat", 0.0)) + dt
					if d["beat"] > 1.0:                    # you can see it get done
						d["beat"] = 0.0
						d["page"].they_do(d["page"].theirs())
				if d["clock"] <= 0.0:
					if d["state"] == "alone" and d["page"].alone():       # you had got them going
						_close(pid, {"alone": true})
					else:
						_up(pid)
			"peer":
				d["clock"] -= dt
				if d["clock"] <= 0.0:
					d["page"].with_friend()
					news.append(["peer_done", pid])
					_close(pid, {"by": d["by"]})
			"idle":
				d["clock"] -= dt
				if d["clock"] <= 0.0:
					_rested[pid] = t
					desks.erase(pid)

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

## Nothing is left to do on it. Whoever had their own part done for them sits and waits to be told what is next.
func finish(pid: String) -> void:
	var p: RefCounted = desks[pid]["page"]
	if p.ticked and p.kind == "fine":
		_note("tick", pid, {"right": true, "over": p.over})
	_close(pid, {"over": p.over if p.all_yours() else 0})

func _close(pid: String, more: Dictionary) -> void:
	_note("done", pid, more)
	if int(more.get("over", 0)) == 0 and not more.has("by"):
		able[pid] = true                         # their own work: next time they can show the one beside them
	_rested[pid] = t
	if int(more.get("over", 0)) > 0:
		desks[pid]["state"] = "idle"
		desks[pid]["clock"] = float(T["idle_for"])
	else:
		desks.erase(pid)

## You walk off, or tick the page and move on: it stays as it is, and what they can do alone they do.
func leave(pid: String, bell := false) -> void:
	var d: Dictionary = desks[pid]
	d["state"] = "alone"
	d["wait"] = 0.0
	d["clock"] = float(T["alone_for"])
	if d["page"].ticked:
		_note("tick", pid, {"right": d["kind"] == "fine" or d["page"].ready(), "over": d["page"].over})
	elif not bell:                               # the bell took you away, you did not walk off
		_note("left", pid, {"going": d["page"].ready()})
