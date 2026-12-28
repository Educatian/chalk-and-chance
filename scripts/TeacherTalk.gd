extends RefCounted
## Is this something a teacher could say? A row of stray letters or "banana banana purple" must not count
## as a turn. It looks only for one ordinary word (or a fraction, or Korean words); what a real sentence is
## worth is judged where it always was. New edition only.

const WORDS := "a about again agree all alright am an and another answer any anyone are as ask at back be because before better big bigger both bring but by can check class close come compare could count did different do does done draw each easy eight equal everybody everyone example excellent explain eyes far feel fine focus for four from give go going good got great group had half hand hands has have hear heard hello help here hey hi hold how i idea if in interesting is it just keep kind know last let lets like listen little long look love make many math maybe me mean minute more most my need next nice no not now of ok okay on one or other our out over paper part parts pause people picture piece pieces please point put quiet ready really right same say see share should show sit slow small smaller so some someone sorry sounds start stay step still stop sure take talk tell than thank thanks that the their them then there these they thing think thinking this those thought time to today together told try turn two up us use voice wait walk want was way we well were what when where which while who whole whose why will with wonder word words work would write wrong yes yet you your"
const QUIET := ["sit down", "stop talking", "be quiet", "stop it", "quiet down", "calm down", "look up here", "pencil down", "pencils down", "eyes up", "pay attention", "앉아", "조용", "그만", "떠들지"]

static var _known := {}

static func makes_sense(line: String, names: Array = []) -> bool:
	if not load("res://scripts/Edition.gd").on():
		return true
	if _known.is_empty():
		for w in WORDS.split(" "):
			_known[w] = true
	var hangul := 0
	for c in line:
		var u := c.unicode_at(0)
		if u >= 0xAC00 and u <= 0xD7A3:
			hangul += 1
	if hangul >= 2:
		return true
	var plain := line.to_lower().replace("'", "").replace("’", "")
	for who in names:
		if plain.contains(str(who).to_lower()):
			return true
	var word := RegEx.create_from_string("[a-z]+|[0-9]+ */ *[0-9]+")
	for m in word.search_all(plain):
		var w := m.get_string()
		if _known.has(w) or w.contains("/"):
			return true
	return false

const HURT := ["stupid", "idiot", "dumb", "shut up", "moron", "loser", "hate you", "i hate", "ugly", "worthless", "wasting my time", "바보", "멍청", "닥쳐", "한심", "꺼져", "시간 낭비"]
const PRAISE := ["great", "nice", "good job", "good work", "well done", "awesome", "excellent", "thank you for", "thanks for", "proud of", "잘했", "훌륭", "멋지", "고마워"]

## Words that would hurt. Nobody practises those here: the line is not sent and costs no turn.
static func hurts(line: String) -> bool:
	return load("res://scripts/Edition.gd").on() and _has(line, HURT)

## Only praise, nothing taught or asked. The lecture has no move for it.
static func praises(line: String) -> bool:
	return not line.contains("?") and _has(line, PRAISE)

static func _has(line: String, words: Array) -> bool:
	var t := line.to_lower().replace("’", "'")
	return words.any(func(w): return RegEx.create_from_string("(^|[^a-z])" + w + ("($|[^a-z])" if w.unicode_at(0) < 0x7f else "")).search(t) != null)

## Telling someone to settle down: the lecture has no move for that.
static func settles(line: String) -> bool:
	var t := line.to_lower()
	return QUIET.any(func(q): return t.contains(q))
