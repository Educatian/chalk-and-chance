extends RefCounted
## The question nobody answers: who puts a hand up, who freezes, who has something to say, and what
## the class ends up hearing. Nothing here is right or wrong, and nothing is scored. Pure rules, no
## chance in them; the numbers are the "question" part of data/real_class/tuning.json (design guesses).
const ENOUGH := 3                         # different students the lesson hopes to hear from

var first := ""                           # always ready, always first; drawn for each play
var talkers_: Array = []                  # worth listening in on, one from each of three pairs
var slower: Array = []                    # who raises a hand when you wait, in this order
var thinks := {}                          # which idea each pupil has (Casting.question)
var T: Dictionary = {}
var t := 0.0
var phase := "quiet"                      # quiet, waiting, talk (with a partner), done
var hands: Array = []                     # up right now
var cards: Array = []                     # overheard, not yet shared with everyone
var ideas: Array = []                     # {who, how}: said to the whole class
var ready := {}                           # told ahead of time: seconds of thinking left
var talked := false
var settled := false                      # nothing more to ask; the board is left
var show_now := false                     # nobody is touching the board: it gets shown anyway
var waited := 0.0
var talk_left := 0.0
var log: Array = []
var _quick := false                       # the talking piece has been practised
var _next: Array = []
var _idle := 0.0

func setup(tuning: Dictionary, agreed: Array, roles: Dictionary) -> RefCounted:
	T = tuning
	first = roles["first"]
	talkers_ = roles["talkers"]
	slower = roles["slower"]
	thinks = roles["ideas"]
	_quick = "token" in agreed
	return self

func _note(what: String, more: Dictionary = {}) -> Dictionary:
	var e := {"t": snappedf(t, 0.1), "what": what}
	e.merge(more)
	log.append(e)
	return e

func said(pid: String) -> bool:
	return ideas.any(func(i): return i["who"] == pid)

func talkers() -> Array:
	return talkers_.filter(func(p): return not said(p))

func can_act() -> bool:
	return phase in ["quiet", "waiting"] and not settled

## `held`: somebody is speaking, so the silence is not running. Thinking goes on all the same.
func tick(dt: float, held := false) -> void:
	if phase == "done":
		return
	t += dt
	for p in ready:
		ready[p] = maxf(0.0, float(ready[p]) - dt)
	if held:
		return
	if phase == "talk":
		talk_left = maxf(0.0, talk_left - dt)
		return
	if not settled and t >= float(T["length"]):
		_settle()
	_idle += dt
	if settled:
		show_now = _idle >= float(T["show_after"])
	elif phase == "waiting":
		waited += dt
		for i in mini(_next.size(), T["hand_at"].size()):
			var p: String = _next[i]
			if waited >= float(T["hand_at"][i]) and waited - dt < float(T["hand_at"][i]) and not said(p) and not p in hands:
				hands.append(p)
				_waiting_entry()["who"].append(p)
		if waited >= float(T["too_long"]):
			_note("down")
			hands = []
			phase = "quiet"
			_idle = 0.0
	elif hands.is_empty() and _idle >= float(T["idle"]):
		wait()                             # doing nothing is waiting, too

func _waiting_entry() -> Dictionary:
	for i in range(log.size() - 1, -1, -1):
		if log[i]["what"] == "wait":
			return log[i]
	return _note("wait", {"who": []})

func _settle() -> void:
	settled = true
	hands = []
	phase = "quiet"
	_idle = 0.0

func wait() -> void:
	if not can_act() or phase == "waiting":
		return
	phase = "waiting"
	waited = 0.0
	_idle = 0.0
	_next = slower.filter(func(p): return not said(p) and not ready.has(p) and not p in hands)
	_note("wait", {"who": []})

func anyone() -> void:
	if not can_act():
		return
	phase = "quiet"
	_idle = 0.0
	hands = [first]
	_note("anyone")

## A quiet word first: time to think before being asked.
func tell_ahead(pid: String) -> bool:
	if not can_act() or said(pid) or ready.has(pid):
		return false
	_idle = 0.0
	ready[pid] = float(T["ready_token"] if _quick else T["ready"])
	_note("ahead", {"who": pid})
	return true

func talk() -> void:
	if not can_act() or talked:
		return
	phase = "talk"
	talked = true
	hands = []
	talk_left = float(T["talk"])
	_note("talk", {"who": []})

func overhear(pid: String) -> bool:
	if phase != "talk" or pid in cards or not pid in talkers():
		return false
	cards.append(pid)
	for e in log:
		if e["what"] == "talk":
			e["who"].append(pid)
	return true

## Back together. The ones you did not get to have something to say as well.
func end_talk() -> void:
	if phase != "talk":
		return
	phase = "quiet"
	_idle = 0.0
	hands = talkers().filter(func(p): return not p in cards)

## Calls on someone. "idea": they say it to everyone. "frozen": they had no time to think. "" : no.
func call_on(pid: String) -> String:
	if not can_act() or said(pid):
		return ""
	_idle = 0.0
	var how := ""
	if pid == first and not talked and not ready.has(pid):
		how = "fast"
	elif talked:
		how = "pair"
	elif pid in hands:
		how = "hand"
	elif ready.has(pid) and float(ready[pid]) <= 0.0:
		how = "ahead"
	if how == "":
		_note("early" if ready.has(pid) else "cold", {"who": pid})
		if not ready.has(pid):                    # you said you would come back; asking again early costs nothing
			ready[pid] = float(T["come_back"])
		return "frozen"
	ideas.append({"who": pid, "how": how, "idea": thinks[pid]})
	_note("idea", {"who": pid, "how": how})
	hands.erase(pid)
	cards.erase(pid)
	ready.erase(pid)
	if how == "fast" or ideas.size() >= ENOUGH:
		_settle()
	elif phase == "waiting" and hands.is_empty():
		phase = "quiet"
	return "idea"

## The two bars are shaded: the question is over.
func show() -> void:
	if phase == "done":
		return
	_note("show")
	hands = []
	phase = "done"
	settled = true
