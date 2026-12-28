extends RefCounted
## Who does what in a run. Every pupil can have every part, and each part is drawn on its own, so none
## of them goes with a name, a gender or a background. One seed and the number of the play decide
## everything: the same seed gives the same plays in the same order, on any device. Pure rules.
const ROWS := [["priya_quiet", "deshawn_offtask", "jordan_skeptic", "noah_g5_fractions"],
	["talia_dominator", "marcus_volatile", "meilin_anxious", "diego_ell"]]
const REASONS := ["hard", "friend", "attention"]
const PAIR_IDEAS := ["share", "big", "same"]                     # overheard, one for each of three pairs
const OTHER_IDEAS := ["drew", "pizza", "number", "wider"]
const WRONG := ["big", "same", "number"]

static func pupils() -> Array:
	return ROWS[0] + ROWS[1]

## The friend is the one at the next desk, two by two, so everyone is somebody's friend equally often.
static func friend_of(pid: String) -> String:
	for row in ROWS:
		var i: int = row.find(pid)
		if i >= 0:
			return row[i + 1 if i % 2 == 0 else i - 1]
	return ""

static func rng(seed_: int, part: String, n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d/%s/%d" % [seed_, part, n])
	r.randi()
	return r

static func shuffled(what: Array, r: RandomNumberGenerator) -> Array:
	var a := what.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var x = a[i]
		a[i] = a[j]
		a[j] = x
	return a

## The pupil for play `n` (0, 1, 2 ...): all eight before anyone repeats, never the same one twice running.
static func turn(seed_: int, part: String, n: int) -> String:
	var bag := []
	var last := ""
	for b in n / 8 + 1:
		var r := rng(seed_, part, b)
		bag = shuffled(pupils(), r)
		if bag[0] == last:
			var j := r.randi_range(1, 7)
			bag[0] = bag[j]
			bag[j] = last
		last = bag[7]
	return bag[n % 8]

## The reason, drawn without looking at the pupil. Never the same one twice running.
static func reason(seed_: int, n: int) -> String:
	var got := ""
	for i in n + 1:
		var pool := REASONS.filter(func(c): return c != got)
		got = pool[rng(seed_, "reason", i).randi_range(0, pool.size() - 1)]
	return got

static func draw(seed_: int, n: int) -> Dictionary:
	return {"who": turn(seed_, "talks", n), "reason": reason(seed_, n), "first": turn(seed_, "first", n),
		"seed": seed_, "play": n, "timing": hash("%d/timing/%d" % [seed_, n])}

## The question at the end: whose hand is always up first, which three pairs have something worth
## hearing, who raises a hand when you wait, and who thinks what. `pairs` is who sits with whom by now.
static func question(seed_: int, n: int, first: String, pairs: Dictionary) -> Dictionary:
	var r := rng(seed_, "question", n)
	var talkers := []
	var seen := [first, pairs.get(first, "")]
	for p in shuffled(pupils(), r):
		if not p in seen:
			talkers.append(p)
			seen += [p, pairs.get(p, "")]
	talkers = talkers.slice(0, 3)
	var ideas := {first: "first"}
	var kinds := shuffled(PAIR_IDEAS, r)
	for i in talkers.size():
		ideas[talkers[i]] = kinds[i]
	var others := shuffled(OTHER_IDEAS, r)
	for p in pupils():
		if not ideas.has(p):
			ideas[p] = others.pop_back()
	return {"first": first, "talkers": talkers, "slower": shuffled(pupils().filter(func(p): return p != first), r), "ideas": ideas}

## The working lesson: who needs a hand, when, and with what. Everyone but the talker does,
## in a drawn order. The first six pages bring the same three kinds of trouble twice; after that every
## three hold one new kind, one of the first two, and one page that is fine.
static func work(seed_: int, n: int, talker: String, slots: Array) -> Array:
	var r := rng(seed_, "work", n)
	var rest := pupils().filter(func(p): return p != talker)
	var out := []
	var kinds := []
	var later := []
	var asks := []
	var order := []
	var had := {}
	for i in slots.size():
		if i % 3 == 0:                            # each kind of trouble once in every three, never twice running
			var before: String = kinds[2] if i > 0 else ""
			var three := ["lines", "count", "fine"]
			if i >= 6:
				if i % 6 == 0:
					later = [shuffled(["blank", "extra"], r), shuffled(["lines", "count"], r)]
				three = [later[0][i / 3 % 2], later[1][i / 3 % 2], "fine"]
			kinds = shuffled(three, r)
			if kinds[0] == before:
				kinds.reverse()
			asks = shuffled([true, true, false], r)       # one in three puts no hand up, whatever the trouble
		if i % 7 == 0:
			var last: String = order[6] if i > 0 else ""
			order = shuffled(rest, r)
			if order[0] == last:                  # nobody twice in a row
				order.reverse()
		var who: String = order[i % 7]
		var parts: int = [5, 6, 8].filter(func(n): return n != had.get(who, 0))[r.randi_range(0, 1)]       # a new problem each time
		had[who] = parts
		out.append({"at": float(slots[i]) + r.randf_range(-2.0, 2.0), "who": who, "kind": kinds[i % 3], "parts": parts, "look": r.randi_range(0, 99999), "quiet": not asks[i % 3]})
	return out
