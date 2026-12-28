extends Node
## Dev: headless checks for the real-classroom mode (three causes, return timing, repeats, own diary).
## Prints REAL PASS/FAIL.
## Run: godot --headless --path . res://scenes/dev/RealClassTest.tscn
const ReturnModel = preload("res://scripts/realclass/ReturnModel.gd")
const WorkModel = preload("res://scripts/realclass/WorkModel.gd")
const PageModel = preload("res://scripts/realclass/PageModel.gd")
const RealClassLog = preload("res://scripts/realclass/RealClassLog.gd")
const Casting = preload("res://scripts/realclass/Casting.gd")
const SilentModel = preload("res://scripts/realclass/SilentModel.gd")
const Lines = preload("res://scripts/realclass/Lines.gd")
const Review = preload("res://scenes/realclass/RealClassReview.gd")
const DIARY := "user://real_class_test.json"
const DT := 0.05
var fails := 0
var _played := false
var _ran := 0

func _ok(label: String, cond: bool) -> void:
	_ran += 1
	print("REAL | [%s] %s" % ["OK " if cond else "XX", label])
	if not cond:
		fails += 1

func _new(cause: String, seed_ := 7) -> RefCounted:
	return ReturnModel.new().setup(cause, seed_)

## Runs until the phase is `want`; seconds it took, or -1.
func _until(m: RefCounted, want: String, near := false, facing := true, most := 90.0) -> float:
	var s := 0.0
	while m.phase != want and s < most:
		m.tick(DT, near, facing)
		s += DT
	return s if m.phase == want else -1.0

func _mean(f: Callable) -> float:
	var sum := 0.0
	for s in range(1, 41):
		sum += f.call(s)
	return sum / 40.0

## From the first noise: do `what`, then how long until the next.
func _return_after(cause: String, what: String, seed_: int) -> float:
	var m := _new(cause, seed_)
	_until(m, "loud")
	if what == "near":
		m.tick(DT, true, true)
	else:
		m.respond(what)
	if what == "job_named":
		m.respond("job")
		m.respond("name")
	return _until(m, "loud")

## REAL_PART=rules, door+signal (any pair), wait (any way), notice, workrules, walk, work_hard (or friend, attention), pupils or lesson runs that part alone, so the
## parts can run side by side, each with its own APPDATA. Without it, everything runs.
## It starts itself again with every frame counted as 1/60 s, so a busy computer makes it slower and nothing else.
func _ready() -> void:
	if OS.get_environment("REAL_FIXED") == "":
		OS.set_environment("REAL_FIXED", "1")
		var said := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "res://scenes/dev/RealClassTest.tscn"], said, true)
		print("".join(said))
		get_tree().quit(code)
		return
	var part := OS.get_environment("REAL_PART")
	if part in ["", "rules"]:
		_check_rules()
	for pair in [["door", "signal"], ["signal", "token"], ["door", "token"]]:
		if part in ["", "+".join(pair)]:
			await _check_opening(pair)
	if part in ["", "leave"]:
		await _check_leave()
	for way in ["wait", "talk", "ahead", "anyone", "nothing"]:
		if part in ["", way]:
			await _check_question(way)
	if part in ["", "notice"]:
		await _check_notice_me()
	if part in ["", "workrules"]:
		_check_work_rules()
	if part in ["", "walk"]:
		await _check_walk()
		await _check_walk_off()
		await _check_friends()
	for cause in ReturnModel.CAUSES:
		if part in ["", "work_" + cause]:
			await _check_work(cause)
	if part in ["", "pupils"]:
		await _check_pupils()
	if part in ["", "lesson"]:
		await _check_scene()
		_ok("the scene check ran to its end", _played)       # an error in the scene must not look like a pass
	if _ran == 0:
		_ok("there is a part called %s" % part, false)
	print("REAL %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)

func _check_rules() -> void:
	_check_casting()
	_check_causes()
	_check_repeat()
	_check_near()
	_check_talk_back()
	_check_attention()
	_check_agreements()
	_check_silence()
	_check_wording()
	_check_diary()
	_check_board()

func _pairs() -> Dictionary:
	var d := {}
	for p in Casting.pupils():
		d[p] = Casting.friend_of(p)
	return d

func _spread(n: Dictionary) -> Array:
	var v := n.values()
	v.sort()
	return [v[0], v[-1]]

## Who does what: turns, and no part that goes with a pupil.
func _check_casting() -> void:
	var all := Casting.pupils()
	var bad := 0
	var twice := 0
	for s in 200:
		var last := ""
		var why := ""
		for b in 4:
			var seen := {}
			for i in 8:
				var d := Casting.draw(s, b * 8 + i)
				seen[d["who"]] = true
				twice += int(d["who"] == last) + int(d["reason"] == why)
				last = d["who"]
				why = d["reason"]
			bad += int(seen.size() != 8)
	_ok("all eight pupils come up before anyone repeats (800 rounds of 8, %d broken)" % bad, bad == 0)
	_ok("never the same pupil or the same reason twice running (%d)" % twice, twice == 0)
	_ok("the same seed gives the same plays", range(20).all(func(n): return Casting.draw(12, n) == Casting.draw(12, n)) and range(8).map(func(n): return Casting.draw(12, n)["who"]) != range(8).map(func(n): return Casting.draw(13, n)["who"]))
	var combo := {}
	var first := {}
	var wrong := {}
	var hand := {}
	var heard := {}
	var both := 0
	for p in all:
		for c in ReturnModel.CAUSES:
			combo[p + "/" + c] = 0
		for d in [first, wrong, hand, heard]:
			d[p] = 0
	var draws := 24000
	for i in draws:
		var d := Casting.draw(i / 24, i % 24)
		combo[d["who"] + "/" + d["reason"]] += 1
		first[d["first"]] += 1
		both += int(d["first"] == d["who"])
		var q := Casting.question(i / 24, i % 24, d["first"], _pairs())
		hand[q["slower"][0]] += 1
		for p in q["talkers"]:
			heard[p] += 1
		for p in all:
			wrong[p] += int(q["ideas"][p] in Casting.WRONG)
	var chi := 0.0
	for k in combo:
		chi += pow(combo[k] - 1000.0, 2) / 1000.0
	print("REAL | 24000 draws, pupil / reason: ", combo)
	_ok("24000 draws: every pupil with every reason about 1000 times %s, chi-square %.1f (49.7 would be 1 in 1000)" % [_spread(combo), chi], combo.size() == 24 and chi < 49.7)
	print("REAL | always first ", first, " wrong idea ", wrong, " first hand ", hand, " overheard ", heard)
	_ok("always ready first: about 3000 each %s" % [_spread(first)], _spread(first)[0] > 2800 and _spread(first)[1] < 3200)
	_ok("a wrong idea: about 9000 each %s" % [_spread(wrong)], _spread(wrong)[0] > 8700 and _spread(wrong)[1] < 9300)
	_ok("first hand after a wait: about 3000 each %s" % [_spread(hand)], _spread(hand)[0] > 2800 and _spread(hand)[1] < 3200)
	_ok("overheard: about 9000 each %s" % [_spread(heard)], _spread(heard)[0] > 8700 and _spread(heard)[1] < 9300)
	_ok("who is first has nothing to do with who talks (%d, by chance 3000)" % both, both > 2800 and both < 3200)
	var each := {}
	for p in all:
		each[Casting.friend_of(p)] = true
	_ok("everyone is somebody's friend exactly once", each.size() == 8 and all.all(func(p): return Casting.friend_of(Casting.friend_of(p)) == p))
	var q := Casting.question(3, 0, PRIYA, _pairs())
	_ok("the overheard sit in three different pairs, and think three different things", q["talkers"].size() == 3 and not PRIYA in q["talkers"] and q["talkers"].all(func(p): return not Casting.friend_of(p) in q["talkers"]) and q["ideas"].values().filter(func(i): return i in Casting.PAIR_IDEAS).size() == 3)
	var rules := FileAccess.get_file_as_string("res://scripts/realclass/ReturnModel.gd")
	_ok("the rules for strength, timing and talking back never see who it is", not all.any(func(p): return rules.contains(p) or rules.contains(p.get_slice("_", 0).capitalize())))
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/real_class/lines.json"))
	var named := []
	for k in lines["lines"]:
		for n in lines["names"].values():
			if str(lines["lines"][k]["en"]).contains(n[0]) or str(lines["lines"][k]["ko"]).contains(n[1]) or str(lines["lines"][k]["where"]).contains(n[0]):
				named.append(k)
	_ok("no line belongs to one pupil %s" % [named], named.is_empty())
	var he := RegEx.create_from_string("(?i)\\b(he|she|him|her|his|hers|boy|girl)\\b")
	_ok("no line says he or she", not lines["lines"].values().any(func(l): return he.search(l["en"]) != null))

func _check_causes() -> void:
	for cause in ReturnModel.CAUSES:
		var fit: String = ReturnModel.FITS[cause]
		var good := _mean(func(s): return _return_after(cause, fit, s))
		for other in ["paper", "seat", "job"]:
			if other != fit:
				var bad := _mean(func(s): return _return_after(cause, other, s))
				_ok("%s: %s returns sooner than %s (%.1f < %.1f s)" % [cause, other, fit, bad, good], bad > 0.0 and bad < good * 0.6)
		var m := _new(cause)
		var first := _until(m, "loud")
		_ok("%s: starts between 17 and 23 s (%.1f)" % [cause, first], first >= 16.9 and first <= 23.1)
		_ok("%s: the first time is at full strength" % cause, is_equal_approx(m.strength, 1.0))
		m.respond(fit)
		if fit == "job":
			m.respond("name")
		_ok("%s: it still comes back after a fitting response" % cause, _until(m, "loud") > 0.0)
		_ok("%s: and weaker" % cause, m.strength < 0.5)
		_ok("%s: weak talk fades by itself" % cause, _until(m, "calm") > 0.0 and m.log.back()["what"] == "faded")
	var half := _mean(func(s): return _return_after("attention", "job", s))
	var full := _mean(func(s): return _return_after("attention", "job_named", s))
	_ok("a job alone helps less than a job and a word about it (%.1f < %.1f s)" % [half, full], half < full)
	var a := _new("hard", 3)
	var b := _new("hard", 3)
	_ok("same seed, same timing", _until(a, "loud") == _until(b, "loud"))

func _check_repeat() -> void:
	var gaps := []
	var stops := []
	for n in 3:
		gaps.append(0.0)
		stops.append(0.0)
	for s in range(1, 41):
		var m := _new("hard", s)
		m.T = m.T.duplicate(true)
		m.T["talk_back"]["most"] = 0
		_until(m, "loud")
		for n in 3:
			m.respond("say")
			stops[n] += _until(m, "calm") / 40.0
			gaps[n] += _until(m, "loud") / 40.0
	_ok("each repeat buys less quiet (%.1f > %.1f > %.1f s)" % gaps, gaps[0] > gaps[1] and gaps[1] > gaps[2])
	_ok("each repeat takes longer to work (%.1f < %.1f < %.1f s)" % stops, stops[0] < stops[1] and stops[1] < stops[2])
	var k := _new("hard")
	_until(k, "loud")
	k.respond("say")
	k.respond("seat")
	_until(k, "loud")
	k.respond("say")
	_ok("doing something else in between starts the count again", k.same == 1)

func _check_near() -> void:
	for cause in ReturnModel.CAUSES:
		var m := _new(cause)
		_until(m, "loud")
		m.tick(DT, true, true)
		_ok("%s: standing near stops it at once" % cause, m.phase == "calm")
		_ok("%s: and it stays quiet while you stand there" % cause, _until(m, "loud", true, true, 40.0) < 0.0)
		var back := _until(m, "loud")
		_ok("%s: and comes back once you leave (%.1f s)" % [cause, back], back > 8.0 and back < 14.0)
		_ok("%s: as strong as before" % cause, is_equal_approx(m.strength, 1.0))

func _to_talk_back(cause: String) -> RefCounted:
	for s in range(1, 60):
		var m := _new(cause, s)
		_until(m, "loud")
		for n in 3:
			if m.respond("say"):
				return m
			_until(m, "loud")
	return null

func _check_talk_back() -> void:
	var first := 0
	for s in range(1, 41):
		var m := _new("friend", s)
		_until(m, "loud")
		first += int(m.respond("say"))
	_ok("the first instruction is never answered back", first == 0)
	var got := {}
	for how in ["short", "later", "argue"]:
		var m := _to_talk_back("friend")
		_ok("talk-back happens (%s)" % how, m != null)
		var before: float = m.t
		for i in 40:
			m.tick(DT, false, true)
		_ok("the clock waits for your answer (%s)" % how, m.t == before)
		m.answer(how)
		if how == "argue":
			_ok("arguing: the class watches", m.phase == "watched")
		got[how] = _until(m, "loud")
		if how == "argue":
			_ok("arguing: louder afterwards", m.strength > 1.0)
		if how == "later":
			_ok("the promise is remembered", m.promised)
	_ok("a promise lasts longest, then a short line", got["later"] > got["short"])

func _check_attention() -> void:
	var early := _new("attention")
	early.tick(DT, true, true)
	_ok("something good can be named before anything has gone wrong", early.can_name())
	var m := _new("attention")
	_ok("attention: nothing starts while you face the board", _until(m, "loud", false, false, 60.0) < 0.0)
	_until(m, "loud")
	_ok("attention: heard while you look", m.audible())
	m.tick(DT, false, false)
	_ok("attention: quiet when you turn away", not m.audible())
	var h := _new("hard")
	_until(h, "loud")
	h.tick(DT, false, false)
	_ok("the others do not depend on you looking", h.audible())

func _check_agreements() -> void:
	var plain := _mean(func(s): return _until(_new("hard", s), "loud"))
	var door := _mean(func(s):
		var m := _new("hard", s)
		m.agree(["door"])
		return _until(m, "loud"))
	_ok("a card at the door: the first disruption comes later (%.1f > %.1f s)" % [door, plain], door > plain + 10.0)
	var back := {}
	for with in [false, true]:
		back[with] = 0
		for s in range(1, 201):
			var m := _new("friend", s)
			m.agree(["token"] if with else [])
			_until(m, "loud")
			m.respond("say")
			_until(m, "loud")
			back[with] += int(m.respond("say"))
	_ok("the talking piece: less talking back (%d < %d of 200)" % [back[true], back[false]], back[true] > 0 and back[true] < back[false] * 0.7)
	var late := {}
	for with in [false, true]:
		var m := _new("friend")
		m.agree(["token"] if with else [])
		_until(m, "loud")
		late[with] = 0.0
		while not m.spreading():
			m.tick(DT, false, true)
			late[with] += DT
	_ok("the talking piece: others join in later (%.1f > %.1f s)" % [late[true], late[false]], late[true] > late[false] * 1.5)
	var quick := _new("friend")
	var gaps := []
	for n in 3:
		_until(quick, "loud")
		quick.respond("signal")
		_until(quick, "calm")
		gaps.append(_until(quick, "loud"))
	_ok("the hand signal stops it, for less time with each quick use (%.1f > %.1f > %.1f s)" % gaps, gaps[0] > gaps[1] and gaps[1] > gaps[2] and gaps[2] > 0.0)
	var tired: float = quick.pull()
	_until(quick, "calm", true)
	for i in 2500:                                       # three uses, 40 s of rest for each
		quick.tick(DT, true, true)
	_ok("and it recovers when it is left alone (%.2f > %.2f)" % [quick.pull(), tired], quick.pull() > tired and is_equal_approx(quick.pull(), 1.0))
	_ok("the signal does not touch the cause", quick.fit == 0.0)

const PRIYA := "priya_quiet"
const TALIA := "talia_dominator"
## Fixed roles for the rules' own checks: the drawing of roles is checked in _check_casting.
const ROLES := {"first": "talia_dominator", "talkers": ["priya_quiet", "noah_g5_fractions", "meilin_anxious"],
	"slower": ["noah_g5_fractions", "diego_ell", "marcus_volatile", "deshawn_offtask", "jordan_skeptic", "meilin_anxious", "priya_quiet"],
	"ideas": {"talia_dominator": "first", "priya_quiet": "share", "noah_g5_fractions": "big", "meilin_anxious": "same", "diego_ell": "drew", "marcus_volatile": "pizza", "jordan_skeptic": "number", "deshawn_offtask": "wider"}}

func _quiz(agreed := []) -> RefCounted:
	return SilentModel.new().setup(ReturnModel.new().setup("hard", 1).T["question"], agreed, ROLES)

func _run(q: RefCounted, secs: float) -> RefCounted:
	for i in int(round(secs / DT)):
		q.tick(DT)
	return q

func _check_silence() -> void:
	var q := _quiz()
	_run(q, 10.0)
	_ok("question: at first nobody raises a hand", q.hands.is_empty())
	q.wait()
	_run(q, 3.0)
	_ok("waiting: not at once", q.hands.is_empty())
	_run(q, 7.0)
	_ok("waiting: then one or two hands, and not Talia's %s" % [q.hands], q.hands.size() == 2 and not TALIA in q.hands)
	var early: String = q.hands[0]
	_run(q, 8.0)
	_ok("waiting too long: the hands come down", q.hands.is_empty() and q.phase == "quiet" and q.log.back()["what"] == "down")
	q.wait()
	_run(q, 6.0)
	_ok("a raised hand has something to say", early in q.hands and q.call_on(early) == "idea" and q.ideas[0]["how"] == "hand")
	var cold := _quiz()
	_ok("called with no warning: freezes, and no idea is lost", cold.call_on(PRIYA) == "frozen" and cold.ideas.is_empty() and cold.can_act())
	_run(cold, 7.0)
	cold.call_on(PRIYA)
	_run(cold, 6.0)                              # asking again too soon must not start the wait over
	_ok("come back later, as promised: answers", cold.call_on(PRIYA) == "idea")
	var times := {}
	for with in [[], ["token"]]:
		var a := _quiz(with)
		a.tell_ahead(PRIYA)
		_run(a, 1.0)
		_ok("told ahead, but asked too soon: still thinking", a.call_on(PRIYA) == "frozen" and a.log.back()["what"] == "early")
		a = _quiz(with)
		a.tell_ahead(PRIYA)
		times[with.size()] = 0.0
		while a.ready[PRIYA] > 0.0:
			a.tick(DT)
			times[with.size()] += DT
		_ok("told ahead: answers", a.call_on(PRIYA) == "idea" and a.ideas[0]["how"] == "ahead" and not a.settled)
	_ok("the talking piece makes telling ahead quicker (%.1f < %.1f s)" % [times[1], times[0]], times[1] < times[0])
	var f := _quiz()
	f.wait()
	_run(f, 9.0)
	f.anyone()
	_ok("who knows?: only Talia", f.hands == [TALIA])
	_ok("and once she has answered, no other idea is heard", f.call_on(TALIA) == "idea" and f.settled and f.call_on(PRIYA) == "" and f.ideas.size() == 1)
	var p := _quiz()
	p.talk()
	_ok("partners: nobody is called on meanwhile", p.call_on(PRIYA) == "")
	_ok("partners: three can be overheard, once each", p.overhear(PRIYA) and p.overhear("noah_g5_fractions") and not p.overhear(PRIYA) and not p.overhear("diego_ell"))
	_run(p, 40.0)
	_ok("partners: the time runs out", p.talk_left == 0.0)
	p.end_talk()
	_ok("the one you missed raises a hand", p.hands == ["meilin_anxious"])
	p.call_on("noah_g5_fractions")
	_ok("you choose who goes first", p.ideas[0]["who"] == "noah_g5_fractions" and p.cards == [PRIYA] and not p.settled)
	p.call_on(PRIYA)
	p.call_on("diego_ell")
	_ok("three students heard: on to the board", p.settled and p.ideas.size() == 3)
	var idle := _run(_quiz(), 25.0)
	_ok("doing nothing is waiting, too", idle.hands.size() > 0)
	_run(idle, 200.0)
	_ok("and the lesson never gets stuck", idle.settled and idle.show_now and idle.t > 100.0)
	for lang in ["en", "ko"]:
		GameState.settings["language"] = lang
		for z in [q, cold, f, p, idle]:
			for line in Review.asked(z):
				_ok("summary line is whole: %s" % line, not "{" in line and not line.begins_with("k_"))
	_ok("Korean name endings: %s %s" % [Lines.calling(PRIYA), Lines.calling("deshawn_offtask")], Lines.calling(PRIYA) == "하은아" and Lines.calling("deshawn_offtask") == "준서야" and Lines.names([PRIYA]) == "하은이" and Lines.names(["meilin_anxious"]) == "수아")
	GameState.settings["language"] = "en"

## The pupil who wants to be noticed: eyes on you, a drawing held up for you, and nothing while your back is turned.
## The same for all eight, stepped by hand so that it cannot depend on the speed of the computer.
func _check_notice_me() -> void:
	var seen := {}
	for pid in Casting.pupils():
		var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
		add_child(s)
		s.setup({"cause": "attention", "who": pid, "seed": 9, "play": 0, "log_path": DIARY})
		var r = s._room
		s._begin()
		s.set_process(false)
		r.set_process(false)
		s.model.t = 10.0
		r.lines_done = 3
		r.copying = 60.0
		var row := []
		var step := func(turned: bool):
			r.writing = turned
			s.model._facing = not turned
			r._process(0.1)
			var f: int = r.seats[pid]["frame"]
			row.append(("you" if f == r.to_you() else str(f)) + ("+" if r._show > 0.5 else "") + ("*" if r.drumming() else ""))
		for i in 50:
			step.call(false)
		var calm := row.duplicate()
		for i in 60:
			step.call(true)
		var turned := row.slice(-45)
		s.model.phase = "loud"
		for i in 20:
			step.call(false)
		var loud := row.slice(-15)
		var most := 0.0
		for p in r.seats:
			if p != pid:
				most = maxf(most, float(r.seats[p]["paper"]))
		var page: float = r.seats[pid]["paper"]
		_ok("%s wants to be noticed: looks at you %d/50, holds it up %d/50; back turned: works, %d held up; loud: up %d/15; page %.1f of %.1f" % [Lines.who(pid),
			calm.filter(func(x): return x.begins_with("you")).size(), calm.filter(func(x): return "+" in x).size(), turned.filter(func(x): return "+" in x or "*" in x).size(), loud.filter(func(x): return "+" in x).size(), page, most],
			calm.filter(func(x): return x.begins_with("you")).size() > 20 and calm.any(func(x): return "+" in x) and calm.any(func(x): return "*" in x)
			and turned.all(func(x): return x in ["5", "7"]) and loud.all(func(x): return "+" in x) and page > 0.0 and page < most - 0.5)
		seen[str(row)] = true
		s.queue_free()
		await get_tree().process_frame
	_ok("and that is the same for all eight (%d way)" % seen.size(), seen.size() == 1)

## The class that never stops: who gets stuck is as even as who talks, and it never piles up.
func _check_work_rules() -> void:
	var T: Dictionary = _new("hard").T["work"]
	var n := {}
	var kinds := {}
	for p in Casting.pupils():
		n[p] = 0
		for k in PageModel.KINDS:
			kinds[p + k] = 0
	var all := {}
	var late := 0
	var wrong := 0
	var twice := 0
	var firsts := {}
	for s in 3000:
		for play in 8:
			var talker: String = Casting.draw(s, play)["who"]
			var plan := Casting.work(s, play, talker, T["slots"])
			for i in range(1, plan.size()):
				twice += int(plan[i]["kind"] == plan[i - 1]["kind"])
			for i in plan.size():
				all[plan[i]["kind"]] = all.get(plan[i]["kind"], 0) + 1
				late += int(i < 6 and plan[i]["kind"] in ["blank", "extra"])
			firsts[str(plan.slice(0, 3).map(func(d): return d["kind"]))] = true
			var who := {}
			for d in plan:
				who[d["who"]] = true
				kinds[d["who"] + d["kind"]] += 1
				wrong += int(d["who"] == talker)
			wrong += int(who.size() != 7)
			for p in who:
				n[p] += 1
	var v := _spread(n)
	_ok("everyone but the talker needs a hand, all eight about equally often (%d to %d of 24000)" % v, wrong == 0 and v[0] > 20700 and v[1] < 21300)
	var off := 0.0
	for k in PageModel.KINDS:
		for p in Casting.pupils():
			off = maxf(off, absf(kinds[p + k] / (all[k] / 8.0) - 1.0))
	_ok("and no kind of trouble goes with a pupil (at most %.1f%% off)" % (off * 100.0), off < 0.06)
	_ok("new kinds of trouble from the seventh page on, both in every lesson's share (%s, %d too early)" % [all, late], late == 0 and all["blank"] > 24000 and all["extra"] > 24000)
	_ok("never the same kind twice running, and all six orders to begin with (%d, %d)" % [twice, firsts.size()], twice == 0 and firsts.size() == 6)
	_ok("the same seed gives the same plan", Casting.work(12, 3, PRIYA, T["slots"]) == Casting.work(12, 3, PRIYA, T["slots"]))
	var most := 0
	var pairs := 0
	var ups := []
	for s in 60:
		var m = WorkModel.new().setup(Casting.work(s, 0, PRIYA, T["slots"]), T)
		var t := 0.0
		var both := false
		while t < 240.0:                               # nobody ever comes
			t += DT
			m.tick(DT, t, false)
			most = maxi(most, m.open())
			both = both or m.hands().size() == 2
		pairs += int(both)
		ups.append(m.log.filter(func(e): return e["what"] == "down").size())
	_ok("never more than three desks at once, and two hands up at some point in every lesson (%d, %d of 60)" % [most, pairs], most == 3 and pairs == 60)
	_ok("nobody waits for ever: hands go down and come back (%s)" % [_spread({0: ups.min(), 1: ups.max()})], ups.min() > 1)
	var m = WorkModel.new().setup([{"at": 1.0, "who": PRIYA, "kind": "lines", "parts": 6, "look": 5}], T)
	for i in 300:
		m.tick(DT, i * DT, false)
	m.come(PRIYA)
	var pg: RefCounted = m.desks[PRIYA]["page"]
	var was := [pg.lines.duplicate(), pg.off.duplicate()]
	m.leave(PRIYA)
	var wait := func(m) -> void:
		for i in int(float(T["alone_for"]) / DT) + 2:
			m.tick(DT, m.t + DT, false)
	wait.call(m)
	_ok("leave before you have helped: the page stays as it was, and the hand comes up again", m.state(PRIYA) == "hand" and [pg.lines, pg.off] == was)
	m.come(PRIYA)
	pg.hold(pg.off[0], pg.off[0] + 1.1)
	pg.drop(pg.off[0])
	var kept: Array = pg.lines.duplicate()
	m.leave(PRIYA)
	_ok("leave halfway: the page keeps what you did", m.state(PRIYA) == "alone" and pg.lines == kept and pg.off.size() == 1)
	wait.call(m)
	_ok("and they finish the rest alone", m.open() == 0 and pg.is_done() and m.log.map(func(e): return e["what"]) == ["hand", "visit", "left", "hand", "visit", "left", "done"])
	_check_neighbours(T)
	_check_pages()
	for kind in ["lines", "count"]:                    # a tick on a page that is not right
		m = WorkModel.new().setup([{"at": 0.0, "who": PRIYA, "kind": kind, "parts": 8, "look": 1}], T)
		m.tick(DT, DT, false)
		m.come(PRIYA)["page"].tick()
		m.leave(PRIYA)
		wait.call(m)
		_ok("%s: a tick too soon, and the hand comes back up over the same mistake" % kind, m.state(PRIYA) == "hand" and not m.desks[PRIYA]["page"].is_done() and m.desks[PRIYA]["page"].tick_before)

## Whoever finished a page with their own hand shows the one beside them, once; whoever had it done for them does not.
func _check_neighbours(T: Dictionary) -> void:
	var pal: String = Casting.friend_of(PRIYA)
	for kind in PageModel.KINDS:
		for over in [false, true]:
			var m = WorkModel.new().setup([{"at": 0.0, "who": pal, "kind": "lines", "parts": 6, "look": 5}, {"at": 40.0, "who": PRIYA, "kind": kind, "parts": 6, "look": 5}], T)
			m.tick(DT, DT, false)
			var pg: RefCounted = m.come(pal)["page"]
			for i in (2 if over else 1):
				pg.hold(pg.off[0], pg.off[0] + 1.0)
				pg.drop(pg.off[0])
			if over:
				m.finish(pal)
			else:
				m.leave(pal)
			var met := false
			while m.t < 65.0:
				m.tick(DT, m.t + DT, false)
				met = met or m.helpers().get(pal, "") == PRIYA and not m.waits(PRIYA)
			var log: Array = m.log.filter(func(e): return e["who"] == PRIYA).map(func(e): return e["what"])
			if over:
				_ok("%s: had it done for them, so nobody shows the neighbour" % kind, not met and m.state(PRIYA) == "hand")
			else:
				_ok("%s: finished alone, so they show the neighbour, who is done %s" % [kind, log], met and log == ["hand", "peer", "done"] and m.open() == 0)

## The things that can be wrong with a page, for every size and look of it.
func _check_pages() -> void:
	var bad := 0
	var seen := {}
	var looks := {}
	var full := 0
	var hand := 0
	for parts in [5, 6, 8]:
		for look in 400:
			var p: RefCounted = PageModel.new().setup("lines", parts, look * 37)
			var wide: Array = range(parts).map(func(i): return (p.lines[i] if i < parts - 1 else float(parts)) - (p.lines[i - 1] if i > 0 else 0.0))
			bad += int(p.is_done() or p.off.size() != 2 or wide.max() < 1.4 or wide.min() > 0.6 or wide.min() < 0.1 or p.top >= parts)      # plain to see
			seen["%d%s" % [parts, p.off]] = true
			p.tick()
			bad += int(p.ready())
			p.ticked = false
			var one: int = p.off[0]
			p.hold(one, one + 0.7)
			bad += int(p.drop(one) or p.ready())                      # not there yet: stays where you let go
			p.hold(one, one + 1.15)
			bad += int(not p.drop(one) or not p.ready() or p.over > 0)
			p.they_do(p.theirs())
			bad += int(not p.is_done())
			p = PageModel.new().setup("count", parts, look)
			bad += int(p.is_done() or p.wrote == parts or p.wrote <= p.top or p.cells.size() != p.top)
			p.touch(0)
			bad += int(p.ready())
			p.touch(1)
			looks["%s%s%d" % [p.by_hand, p.want, p.wrote]] = true
			bad += int(not p.alone() or p.wrote != parts or p.over > 0)
			p = PageModel.new().setup("blank", parts, look)
			bad += int(p.is_done() or p.ready() or not p.drawn.is_empty() or p.place(0.5) or p.place(parts - 0.1) or p.place(1.5))
			var half: int = 1 + look % (parts - 1)                         # anywhere a line belongs, the middle too
			bad += int(not p.place(half + 0.15) or p.place(half) or not p.shown(half - 1) or p.over > 0 or not p.ready())
			bad += int(not p.alone() or p.drawn.size() != parts - 1 or p.all_yours())
			p = PageModel.new().setup("extra", parts, look)
			bad += int(p.is_done() or p.ready() or p.cells.size() != p.top + 2 or p.wrote != parts or p.rub(-1))
			bad += int(not p.rub(p.cells.keys()[look % p.cells.size()]) or not p.ready() or p.over > 0 or not p.alone() or p.cells.size() != p.top)
			p = PageModel.new().setup("fine", parts, look)
			bad += int(p.is_done() or p.cells.is_empty() or p.top >= parts or p.wrote != parts or p.ready())
			full += int(p.cells.size() == p.top)
			hand += int(p.by_hand)
			p.hold(1, 2.3)
			p.drop(1)
			bad += int(p.lines[1] != 2.0)                            # a right line goes back
			p.tick()
			bad += int(not p.alone() or p.over > 0)
	_ok("uneven lines, a wrong count, or nothing at all: each plain on the page, each put right by a bit from you and the rest from them (%d, %d places)" % [bad, seen.size()], bad == 0 and seen.size() > 12)
	_ok("how it is drawn gives nothing away: a page that is fine can be finished or not, by hand or in print (%d, %d of 1200; %d looks of a wrong count)" % [full, hand, looks.size()], full > 200 and full < 600 and hand > 400 and hand < 800 and looks.size() > 40)
	var T: Dictionary = _new("hard").T["work"]
	var ends := []
	for kind in PageModel.KINDS:
		var m = WorkModel.new().setup([{"at": 0.0, "who": PRIYA, "kind": kind, "parts": 6, "look": 14}], T)
		m.tick(DT, DT, false)
		var p: RefCounted = m.come(PRIYA)["page"]
		match kind:
			"lines":
				for i in p.off.duplicate():
					p.hold(i, i + 1.0)
					p.drop(i)
			"count":
				p.write()
			"blank":
				for i in 5:
					p.place(i + 1.0)
			"extra":
				for i in 2:
					p.rub(p.cells.keys()[0])
			"fine":
				for i in 6:
					p.shade(i)
		m.finish(PRIYA)
		ends.append(p.is_done() and p.over > 0 and m.state(PRIYA) == "idle" and not m.waits(PRIYA))
		for i in int(float(T["idle_for"]) / DT) + 2:
			m.tick(DT, m.t + DT, false)
		ends.append(m.open() == 0)
	_ok("do their part as well and they sit waiting for the next step, then carry on", not false in ends)

func _work_scene(data: Dictionary) -> Control:
	var s = load("res://scenes/realclass/WorkTime.tscn").instantiate()
	add_child(s)
	s.setup({"seed": 9, "play": 0, "log_path": DIARY, "agreed": ["signal", "token"]}.merged(data, true))
	return s

## From one lesson of the mode to the next, the way the router does it: the new one is in before the old one is out.
func _check_recorder() -> void:
	var raw: bool = Telemetry.capture_raw_input
	Telemetry.capture_raw_input = true
	var one: Control = load("res://scenes/realclass/RealClass.tscn").instantiate()
	add_child(one)
	one.queue_free()
	var two := _work_scene({})
	for i in 3:
		await get_tree().process_frame
	_ok("the main game's recorder stays paused from one lesson to the next", not Telemetry.capture_raw_input and not Telemetry.is_processing())
	two.queue_free()
	for i in 3:
		await get_tree().process_frame
	_ok("and it is back as it was after the last one", Telemetry.capture_raw_input and Telemetry.is_processing())
	Telemetry.capture_raw_input = raw

## Walking: from every desk to every other, without going through one.
func _check_walk() -> void:
	await _check_recorder()
	var s := _work_scene({})
	s.set_process(false)
	var r = s._room
	r.set_process(false)
	var bad := 0
	var slow := 0.0
	for a in r.seats:
		for b in r.seats:
			if a == b:
				continue
			r.teacher.position = r.beside(a)
			r.walk_to(r.beside(b))
			var steps := 0
			while r.walking() and steps < 400:
				r._walk(0.033)
				steps += 1
				bad += int(r._blocked(r.teacher.position))
			bad += int(r.teacher.position.distance_to(r.beside(b)) > 2.0)
			slow = maxf(slow, steps * 0.033)
	_ok("every desk can be reached from every other, round the desks (%d bad, longest %.1f s)" % [bad, slow], bad == 0 and slow < 6.0)
	r.teacher.position = r.beside(PRIYA)
	var hit := 0
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 3
	for i in 3000:                                   # leaning on the keys
		if i % 40 == 0:
			rnd.randi()
		r.steer(Vector2.from_angle(float(int(i / 40.0) * 7919 % 8) * PI / 4.0), 0.033)
		hit += int(r._blocked(r.teacher.position))
	_ok("held keys never push you into a desk (%d)" % hit, hit == 0)
	s.queue_free()
	await get_tree().process_frame

## You walk off at the very moment the pupil puts the last line right: it is finished, once, and nothing speaks after.
func _check_walk_off() -> void:
	var s := _work_scene({})
	s.playing = true
	var pg = load("res://scripts/realclass/PageModel.gd").new().setup("lines", 6, 0)
	s.work.desks[PRIYA] = {"kind": "lines", "state": "hand", "wait": 0.0, "clock": 0.0, "page": pg, "came": 0}
	s._room.teacher.position = s._room.beside(PRIYA)
	s._help(PRIYA)
	var late := [0]
	s._sheet.finished.connect(func(): late[0] += 1)
	pg.hold(pg.off[0], pg.off[0] + 1.0)
	s._sheet._drop_at(pg.off[0])
	s._sheet._begin(pg.theirs())
	await get_tree().process_frame
	s._leave_page()
	for i in 3:
		await get_tree().process_frame
	var ends: int = s.work.log.filter(func(e): return e["what"] == "done").size()
	_ok("walking off as the last line lands: finished %d time, %d words from a page that is gone" % [ends, late[0]], ends == 1 and late[0] == 0 and s.helping == "")
	s.queue_free()
	await get_tree().process_frame

## Everything about the friend goes to one classmate, for all eight, side by side and across the room.
func _check_friends() -> void:
	var wrong := []
	for pid in Casting.pupils():
		for far in [false, true]:
			var s := _work_scene({"cause": "friend", "who": pid})
			var r = s._room
			s.work.plan.clear()
			r.teacher.position = Vector2(480, 408)
			if far:
				r.chosen = pid
				r._home[pid] = r.free_spots()[0]
				(r.seats[pid]["h"] as Node2D).position = r._home[pid]
			for loud in [false, true]:
				s.model.t = 20.0
				s.model.phase = "loud" if loud else "calm"
				s.model.strength = 1.0
				s.model.next_in = 1.0
				s.model.loud_for = 0.0
				var other: String = r.friend
				var to := 0
				var back := 0
				var front := 0
				var sent := 0
				for i in 430:
					s.model.next_in = 1.0
					r._process(1.0 / 60.0)
					to += int(r.seats[pid]["frame"] == r._side(pid, r.seat_pos(other)))
					back += int(r.seats[other]["frame"] == r._side(other, r.seat_pos(pid)))
					front += int(r.seats[pid]["frame"] == 8 or r.seats[other]["frame"] == 8)
					sent += int(r._slip.visible)
				if to < 250 or back < 100 or front > 0 or (sent == 0) != (loud and not far):
					wrong.append([pid, far, loud, to, back, front, sent])
			s.queue_free()
			await get_tree().process_frame
	_ok("two friends: turned to each other, a note between them, never a face for the teacher; the same for all eight, near and far (%s)" % [wrong], wrong.is_empty())

## Whole lessons, played by a simple rule: go to whoever has a hand up, see to the noise, leave one page halfway.
func _check_work(cause: String) -> void:
	Engine.time_scale = 8.0
	var before := _hash("user://savegame.json")
	var s := _work_scene({"cause": cause, "play": ReturnModel.CAUSES.find(cause)})
	var r = s._room
	var left := ""
	var kept := false
	var most := 0
	var meanwhile := false
	var unseen := 0
	var marked := 0
	var fixed := false
	var kinds := {}
	var fit: String = ReturnModel.FITS[cause]
	while not s.over:
		await get_tree().process_frame
		most = maxi(most, s.work.open() + int(s.model.audible()))
		meanwhile = meanwhile or s.helping != "" and (s.model.audible() or s.work.hands().size() > 0)
		if s.model.t > 1.0 and not s.over:
			var want: Array = s.work.hands() + ([r.talker] if s.model.audible() else [])
			for p in want.filter(func(q): return not r.on_page(q)):
				unseen += 1
				marked += int(s.marks.any(func(m): return m["pid"] == p))
		if s.helping != "":
			if s._sheet != null and s._sheet.open:
				if not s._lent.is_empty():
					s._sheet.shade(s._sheet.next_part())
				else:
					var pg: RefCounted = s._sheet.page
					kinds[pg.kind] = true
					if left == "" and pg.kind != "fine":         # away before anything is done
						left = s.helping
						var was: Array = [pg.lines.duplicate(), pg.wrote]
						s._leave_page()
						r.walk_to(Vector2(1000, 420) if r.teacher.position.x < 500 else Vector2(0, 420))
						kept = [s.work.desks[left]["page"].lines, s.work.desks[left]["page"].wrote] == was
						await get_tree().create_timer(1.0).timeout
					elif not pg.ready() and not pg.is_done():
						if pg.kind == "lines":
							pg.hold(pg.off[0], pg.off[0] + 1.0)
							s._sheet._drop_at(pg.off[0])
						elif pg.kind == "count":
							s._sheet._tap_part(pg.touched.size())
						elif pg.kind == "blank":
							s._sheet._place(1.0)
						elif pg.kind == "extra":
							s._sheet._tap_part(pg.cells.keys()[0])
						else:
							s._sheet._tap_box()
			continue
		if s.busy != "" or r.walking() or r.out != "":
			continue
		if s.model.audible():
			if s.target == r.talker and not fixed:
				fixed = true
			r.walk_to(r.beside(r.talker))
		elif s.target == r.talker and s.model.fit < 1.0 and s.model.returns >= 0 and not s.model.log.is_empty():
			if fit == "seat":
				s._use("seat")
				await get_tree().create_timer(0.4).timeout
				s._move_to(r.spots.find(r.free_spots()[0]))
			elif fit == "job" and s._job_done == r.talker:
				s._use("name")
			else:
				s._use(fit)
			await get_tree().create_timer(0.3).timeout
		elif not s.work.hands().is_empty():
			r.walk_to(r.beside(s.work.hands()[0]))
	var done: int = s.work.log.filter(func(e): return e["what"] == "done").size()
	await get_tree().create_timer(1.4).timeout
	var rev = s.get_child(s.get_child_count() - 1)
	var text := ""
	for d in rev.rows() + rev.visits():
		text += d["text"] + "\n"
	_ok("%s: a whole lesson in %.0f s: %d pages finished, one left halfway and kept %s, at most %d things at once, something else going on while helping %s, talker met (%.1f)" % [cause, s.model.t, done, kept, most, meanwhile, s.model.fit],
		s.model.t < 256.0 and done >= 8 and kept and kinds.size() >= 4 and most <= 3 and meanwhile and s.model.fit >= 1.0)
	_ok("%s: out of sight is always marked at the edge (%d of %d)" % [cause, marked, unseen], unseen > 20 and marked >= unseen * 0.97)
	_ok("%s: the last pages are whole sentences" % cause, rev.lanes().size() == 8 and text != "" and not "{" in text and not "v_" in text and not "_work" in text)
	s.queue_free()
	await get_tree().process_frame
	var last: Dictionary = RealClassLog.read(DIARY).back()
	_ok("the diary has it, the game's save does not", last["lesson"] == "work" and last["work"].size() > 5 and _hash("user://savegame.json") == before)
	Engine.time_scale = 1.0

## Every pupil as the talker in the real scene, with the same seed and the same moves.
func _check_pupils() -> void:
	var said := {}
	Engine.time_scale = 10.0
	for pid in Casting.pupils():
		for cause in ReturnModel.CAUSES:
			var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
			add_child(s)
			s.setup({"cause": cause, "who": pid, "seed": 9, "play": 0, "log_path": DIARY})
			var r = s._room
			var name_ := Lines.who(pid)
			s._begin()
			await get_tree().process_frame
			var same := true                            # nothing sets the talker apart at first
			for i in 25:
				same = same and not r.clued() and not r.drumming()
				await get_tree().process_frame
			var other: String = Casting.pupils().filter(func(p): return p != pid and p != Casting.friend_of(pid))[0]
			s._set_target(other)
			s._tell()
			await get_tree().create_timer(3.0).timeout
			var untouched: bool = s.model.log.size() == 1 and s.model.log[0] == {"t": s.model.log[0]["t"], "what": "other_say", "who": other}
			s.model.next_in = 0.01
			while s.model.phase != "loud":
				await get_tree().process_frame
			var start: Dictionary = s.model.log.back()
			r.walk_to(r.beside(pid))
			await r.arrived
			await get_tree().create_timer(0.4).timeout
			var faces: bool = r.standing_by() == pid and r._row == 2 and s.target == pid
			s._job_done = ""
			var spots: Array = r.free_spots()
			s._use("seat")
			await get_tree().create_timer(0.5).timeout
			s._move_to(r.SPOTS.find(spots[0]))
			while s.busy != "":
				await get_tree().process_frame
			var moved: bool = r.apart() and r.seat_pos(pid) == spots[0]
			for i in 2:
				await get_tree().process_frame            # the tray wakes up again
			var t0: float = s.model.t
			s._use("job")
			await get_tree().create_timer(1.4).timeout
			while r.out != "":
				await get_tree().process_frame
			var took: float = s.model.t - t0
			var rev = load("res://scenes/realclass/RealClassReview.gd").new()
			add_child(rev)
			s.model.promised = true
			rev.build(s.model, pid)
			var text := ""
			for l in rev.find_children("*", "Label", true, false):
				text += l.text + "\n"
			for d in rev.rows():
				text += d["text"] + "\n"
			said[pid + cause] = [snappedf(start["strength"], 0.01), start["what"]]
			_ok("%s, %s: alike at first, others left alone, faced, moved %d spots, job %.1f s, own words" % [name_, cause, spots.size(), took],
				same and untouched and faces and moved and took > 5.0 and took < 8.0 and text.contains(name_) and not "{" in text and not "r_" in text)
			rev.queue_free()
			s.queue_free()
			await get_tree().process_frame
	var f = load("res://scenes/realclass/RealClass.tscn").instantiate()      # moving the friend instead
	add_child(f)
	f.setup({"cause": "friend", "who": PRIYA, "seed": 9, "play": 0, "log_path": DIARY})
	f._begin()
	f._set_target(Casting.friend_of(PRIYA))
	f._move_to(0)
	_ok("moving the friend away works as well as moving the talker", f.model.fit == 1.0 and f._room.apart())
	while f.busy != "":
		await get_tree().process_frame
	f._end()                                    # Leave is in reach on the last pages too
	var lv: Button = null
	var until := Time.get_ticks_msec() + 8000
	while (lv == null or lv.disabled) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		for n in f.find_children("Leave", "Button", true, false):
			if n.is_visible_in_tree() and n.get_parent() != f._page:
				lv = n
	var mv := InputEventMouseMotion.new()
	mv.position = (lv if lv != null else f).get_global_rect().get_center()
	mv.global_position = mv.position
	get_viewport().push_input(mv, true)
	await get_tree().process_frame
	_ok("Leave can be pressed on the last pages", lv != null and not lv.disabled and get_viewport().gui_get_hovered_control() == lv)
	f.queue_free()
	Engine.time_scale = 1.0
	_ok("the first noise is as strong for everyone", said.values().all(func(v): return v == [1.0, "start"]) and said.size() == 24)

func _press(key: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame

func _tap_student(s: Control, pid: String) -> void:
	s._question._gui_input(_click(s._room.to_page(s._room.seat_pos(pid) + Vector2(0, -100))))

func _free(s: Control, secs := 20) -> void:
	var limit := Time.get_ticks_msec() + secs * 1000
	while is_instance_valid(s._question) and s._question.busy and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	for i in 2:
		await get_tree().process_frame                # the ledge catches up

## Each of the four ways through the question in the real scene, with taps, drags and keys.
func _check_question(way: String) -> void:
	var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
	add_child(s)
	s.setup({"cause": "friend", "seed": 5, "play": 0, "log_path": DIARY})
	s._begin()
	s.model.phase = "loud"                     # mid-sentence when the lesson is over
	s.model.t = 119.9
	Engine.time_scale = 10.0
	var limit := Time.get_ticks_msec() + 5000
	while s._question == null and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_ok("%s: the question comes after the lesson, and it is quiet" % way, s._question != null and not s.model.audible())
	var q: Control = s._question
	var first: String = q.quiz.first
	var one: String = q.quiz.talkers_[0]
	await _free(s)
	_ok("%s: the lesson's tray is put away" % way, not s._tray["say"].visible and not s._board.visible and q._tray["wait"].visible)
	_ok("%s: the bars cannot be shaded before anyone has spoken" % way, not q._board.open)
	match way:
		"wait":
			await _press(KEY_1)
			_ok("wait: key 1 turns the glass", q.quiz.phase == "waiting")
			while q.quiz.hands.is_empty() and Time.get_ticks_msec() < limit + 5000:
				await get_tree().process_frame
			await get_tree().process_frame
			_ok("wait: a hand is up in the room", s._room.seats[q.quiz.hands[0]]["frame"] == 4)
			_tap_student(s, q.quiz.hands[0])
		"talk":
			q._use("talk")
			for pid in q.quiz.talkers_:
				_tap_student(s, pid)
				limit = Time.get_ticks_msec() + 4000
				while not pid in q.quiz.cards and Time.get_ticks_msec() < limit:
					await get_tree().process_frame
			_ok("talk: walking round, all three are overheard", q.quiz.cards.size() == 3)
			q._board.touched.emit()
			await _free(s)
			_ok("talk: three cards on the ledge", q._cards.size() == 3 and not q._tray["wait"].visible)
			q._drop(one, Vector2(200, 470))
		"ahead":
			q._drop("ahead", s._room.to_page(s._room.seat_pos(PRIYA) + Vector2(0, -100)))
			await _free(s)
			_ok("ahead: the note reaches Priya, who starts to write", q.quiz.ready.has(PRIYA))
			while float(q.quiz.ready[PRIYA]) > 0.0:
				await get_tree().process_frame
			await _press(KEY_RIGHT)
			_ok("ahead: arrow keys point at a student, the nearest one first", s._room.pick == PRIYA)
			await _press(KEY_ENTER)
		"anyone":
			q._use("anyone")
			_tap_student(s, first)
	limit = Time.get_ticks_msec() + 30000
	if way != "nothing":
		while q.quiz.ideas.is_empty() and Time.get_ticks_msec() < limit:
			await get_tree().process_frame
		await _free(s)
		_ok("%s: somebody's idea is heard (%s)" % [way, q.quiz.ideas], q.quiz.ideas.size() == 1 and q.quiz.ideas[0]["who"] == {"wait": q.quiz.slower[0], "talk": one, "ahead": PRIYA, "anyone": first}[way])
		await get_tree().process_frame
		_ok("%s: now the bars can be shaded" % way, q._board.open)
		for i in 2:
			var r: Rect2 = q._board._row(i)
			var x := r.position.x + r.size.x * 0.55           # any part of the bar
			q._board._gui_input(_click(Vector2(x, r.get_center().y)))
			var up := _click(Vector2(x, r.get_center().y))
			up.pressed = false
			q._board._gui_input(up)
	else:
		Engine.time_scale = 40.0
	while not s.over and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	Engine.time_scale = 10.0
	_ok("%s: and the lesson ends" % way, s.over and q._board.is_done())
	await get_tree().create_timer(4.5).timeout
	Engine.time_scale = 1.0
	var page: Control = s.get_child(s.get_child_count() - 1)
	var next: Button = null
	for i in 6:                                         # as many pages as the lines need
		next = page.find_child("Start", true, false)
		if next != null:
			break
		page.find_child("More", true, false).pressed.emit()
		await get_tree().process_frame
	_ok("%s: the summary goes on to the question" % way, next != null)
	next.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var done: Button = page.find_child("Done", true, false)
	_ok("%s: which cannot be tapped away as it appears" % way, done != null and done.disabled)
	s.queue_free()
	await get_tree().process_frame

## Chooses two agreements and does them by hand, as the player would.
func _check_opening(pair: Array) -> void:
	var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
	add_child(s)
	s.setup({"cause": "friend", "seed": 5, "log_path": DIARY})
	s._open()
	var o = s._opening
	_ok("%s: cannot start with none chosen" % [pair], o._go.disabled)
	o._toggle("token" if pair[0] != "token" and pair[1] != "token" else "door")     # change your mind: the oldest goes
	for k in pair:
		if not k in o.picked:
			o._toggle(k)
	_ok("%s: exactly two chosen %s" % [pair, o.picked], o.picked.size() == 2 and pair[0] in o.picked and pair[1] in o.picked and not o._go.disabled)
	Engine.time_scale = 10.0
	o._start()
	var uses := 0
	var limit := Time.get_ticks_msec() + 20000
	while s._opening != null and Time.get_ticks_msec() < limit:
		if o.ready_to_use:
			uses += 1
			var e := InputEventAction.new()
			e.action = "ui_accept"
			e.pressed = true
			o._on_pad(e)
		await get_tree().process_frame
	var seated := true
	for pid in s._room.seats:
		seated = seated and s._room.seats[pid]["spr"].visible
	_ok("%s: done by hand in %d steps, then class starts with everyone seated" % [pair, uses], s.playing and seated and uses == (8 if "door" in pair else 0) + (2 if "signal" in pair else 0) + (2 if "token" in pair else 0))
	_ok("%s: the rules know, and the hand signal is there only if practised" % [pair], s.model.agreed == pair and (s._signal_b != null) == ("signal" in pair))
	if s._signal_b != null:
		s._raise_hand()
		_ok("%s: raising a hand is noted" % [pair], s.model.log.any(func(x): return x["what"] == "signal"))
	Engine.time_scale = 1.0
	s.queue_free()
	await get_tree().process_frame

## Leave answers a real click or finger while the start card is open, and the card still gets its own.
func _check_leave() -> void:
	var was: Variant = GameState.settings.get("language", "en")
	var win := get_window()
	var full := win.size
	for lang in ["en", "ko"]:
		GameState.settings["language"] = lang
		for px in [Vector2i(1280, 720), Vector2i(844, 390)]:
			win.size = px
			for touch in [false, true]:
				var got := []
				for id in ["Leave", "Work"]:
					var shell := Control.new()              # as in the real game: a parent with no size
					add_child(shell)
					var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
					shell.add_child(s)
					s.setup({"cause": "friend", "seed": 5, "log_path": DIARY})
					for k in ["Leave", "Work"]:             # only note which one was pressed
						var b: Button = s._page.find_child(k, true, false)
						b.pressed.disconnect(s._leave if k == "Leave" else s._to_work)
						b.pressed.connect(func(): got.append(k))
					await get_tree().process_frame
					var at: Vector2 = win.get_final_transform() * (s._page.find_child(id, true, false) as Button).get_global_rect().get_center()
					for down in [true, false]:
						var e: InputEvent = InputEventScreenTouch.new() if touch else _click(at)
						e.position = at
						e.pressed = down
						Input.parse_input_event(e)
						await get_tree().process_frame
					shell.queue_free()
					await get_tree().process_frame
				_ok("start card open, %s, %s, %s: Leave and the lesson button both answer %s" % [lang, px, "touch" if touch else "mouse", got], win.size == px and got == ["Leave", "Work"])
	win.size = full
	GameState.settings["language"] = was

func _check_wording() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/real_class/lines.json"))["lines"]
	var bad := []
	for k in lines:
		if str(lines[k]["en"]) == "" or str(lines[k]["ko"]) == "" or not lines[k]["from"] in ["design", "added"]:
			bad.append(k)
	_ok("every line has both languages and says where it came from %s" % [bad], bad.is_empty())
	var missing := []
	for cause in ReturnModel.CAUSES:
		for f in [0.0, 0.5, 1.0]:
			for arg in [true, false]:
				var k: String = Review.why(cause, {"fit": f, "argued": arg})
				if not lines.has(k):
					missing.append(k)
	_ok("every return has its reason %s" % [missing], missing.is_empty())

func _check_board() -> void:
	for b in [2, 4, 8]:
		var s: Control = load("res://scenes/realclass/ShadeStrip.gd").new()
		s.size = Vector2(456, 112)
		add_child(s)
		s.setup(1, b, false, false)
		var c: Rect2 = s._cell(0)
		var x := c.position.x + 3.0
		var e := _click(Vector2(x, 50))
		s._gui_input(e)
		while x < c.end.x - 3.0:                     # a quick hand: few, wide steps
			x = minf(x + 14.0, c.end.x - 2.0)
			var m := InputEventMouseMotion.new()
			m.position = Vector2(x, 50)
			s._gui_input(m)
		_ok("one quick stroke shades a part of 1/%d" % b, s.is_done())
		s.queue_free()

func _hash(p: String) -> String:
	return FileAccess.get_md5(p) if FileAccess.file_exists(p) else "none"

func _check_diary() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIARY))
	var at := RealClassLog.place(12, DIARY)
	_ok("a given seed starts at the first play", at == {"seed": 12, "play": 0})
	RealClassLog.begun(at, DIARY)
	_ok("a lesson that has begun uses up the turn, finished or not", RealClassLog.place(12, DIARY)["play"] == 1 and RealClassLog.place(-1, DIARY) == {"seed": 12, "play": 1})
	_ok("another seed starts its own count", RealClassLog.place(30, DIARY)["play"] == 0)
	for i in 45:
		RealClassLog.add({"n": i}, DIARY)
	_ok("and finished lessons leave the count alone", RealClassLog.place(12, DIARY)["play"] == 1)
	_ok("the diary keeps the newest 40", RealClassLog.read(DIARY).size() == 40 and int(RealClassLog.read(DIARY)[-1]["n"]) == 44)

func _click(at: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	return e

## Everything the game save is made of, as text.
func _state() -> String:
	var out := {}
	for p in GameState.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not str(p["name"]).begins_with("_"):
			out[p["name"]] = GameState.get(p["name"])
	return var_to_str(out)

## Plays the real scene from start to end and checks what it leaves behind.
func _check_scene() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIARY))
	GameState.save_game()
	var save := _hash(GameState.Edition.save_path(GameState.SAVE_PATH))
	var own := _hash(RealClassLog.PATH)
	var state := _state()
	var raw: bool = Telemetry.capture_raw_input
	Telemetry._last_heartbeat_ms = -60000               # a heartbeat is due: it must wait
	var shell := Control.new()                          # as in the real game: a parent with no size
	add_child(shell)
	var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
	shell.add_child(s)
	s.setup({"cause": "hard", "who": PRIYA, "seed": 7, "log_path": DIARY})
	var events: int = Telemetry._f.get_position()
	await get_tree().process_frame
	s._begin()
	Input.parse_input_event(_click(Vector2(700, 300)))
	var speed := 12.0
	var r = s._room                                     # a desk dragged onto a spot stays there
	_ok("nobody is chosen or named before you choose", s.target == "" and s._tray["say"].get_node("Text").text == "Remind a student")
	s._use("say")
	_ok("a thing used first asks who it is for", s.picking == "say" and s.model.log.is_empty())
	s._stop_picking()
	s._set_target(PRIYA)
	_ok("the button names the one you chose", s._tray["say"].get_node("Text").text == "Remind Priya")
	r.hold_desk(r.to_page(r.SPOTS[0]))
	_ok("a dragged desk can be put down on a spot", r.spot_at(r.to_page(r.SPOTS[0] + Vector2(0, -40))) == 0)
	r.drop_back()
	Engine.time_scale = speed
	Engine.max_physics_steps_per_frame = 64
	var used := {}
	var limit := Time.get_ticks_msec() + 60000
	while not s.over and Time.get_ticks_msec() < limit:
		if s._question != null and not s._question.busy:
			s._question._call("noah_g5_fractions")
		if s._sheet != null and s._sheet.open and s._sheet.done.is_empty():
			s._sheet.shade(0)
			s._sheet.part_done.emit(0)
		if s._cards != null:
			s._answer("short")
		if s.busy == "" and s.target != PRIYA:
			s._set_target(PRIYA)
		if s.busy == "seat" and not s._room.walking() and s._room._spots_on:
			s._move_to(0)
		if s.model.phase == "loud" and s.busy == "" or (s.model.t > 60.0 and s.model.phase == "calm" and s.busy == "" and s._room.out == ""):
			for id in ["say", "paper", "seat", "job"]:
				if not used.has(id):
					used[id] = true
					s._use(id)
					break
		await get_tree().process_frame
	_ok("the scene reaches its end", s.over)
	_ok("the whole window takes taps", s.size == get_viewport().get_visible_rect().size)
	_ok("telling, first step, seat and job all work %s" % [used.keys()], used.size() == 4)
	await get_tree().create_timer(1.5).timeout
	Engine.time_scale = 1.0
	var page: Control = s.get_child(s.get_child_count() - 1)
	var again: Button = page.find_child("Again", true, false)
	_ok("the summary cannot be tapped away as it appears", again != null and again.disabled)
	await get_tree().create_timer(1.4).timeout
	for i in 8:                                         # still tapping
		Input.parse_input_event(_click(Vector2(250, 476)))
		await get_tree().create_timer(0.25).timeout
	_ok("nor by someone who keeps tapping", again != null and again.disabled)
	await get_tree().create_timer(1.3).timeout
	_ok("and its buttons work a moment later", again != null and not again.disabled)
	var runs := RealClassLog.read(DIARY)
	_ok("the question is in the diary", runs.size() == 1 and runs[0]["question"]["heard"].size() > 0)
	_ok("one run in its own diary", runs.size() == 1 and runs[0]["cause"] == "hard" and not runs[0]["events"].is_empty())
	_ok("no grade, score or badge in it", not JSON.stringify(runs).to_lower().contains("score") and not JSON.stringify(runs).to_lower().contains("badge"))
	GameState.save_game()
	_ok("the game save is unchanged", save != "none" and _hash(GameState.Edition.save_path(GameState.SAVE_PATH)) == save)
	_ok("the game state is unchanged", state == _state())
	_ok("a run under test does not touch the player's diary", _hash(RealClassLog.PATH) == own)
	_ok("nothing was written to the main game's events", Telemetry._f.get_position() == events)
	_played = true
	s.queue_free()
	await get_tree().process_frame
	_ok("the main game's recorder is back as it was", Telemetry.capture_raw_input == raw and Telemetry.is_processing())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIARY))
