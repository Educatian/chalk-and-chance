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

const TOPIC := "fraction number half quarter third fourth eighth numerator denominator top bottom part piece whole shade equal size same different big small more less line bar circle dot draw board count divide cut split compare share add answer question why how explain think thought know understand see notice look show tell say said idea agree sure ready next another again way make sense mean clear follow confus lost wrong right true wait take time pause moment thumb hand everyone everybody anyone who which what's try work remember point left help check slow start begin move on together"
## Not the lesson, whatever else the line says.
const ELSEWHERE := ["pizza topping", "pineapple", "video game", "favorite", "favourite", "movie", "weekend", "soccer", "football", "birthday", "tiktok", "youtube", "좋아하는", "게임", "주말", "영화", "생일", "파인애플", "축구"]
const MATH := ["fraction", "number", "half", "quarter", "third", "fourth", "eighth", "part", "piece", "slice", "shade", "equal", "분수", "분모", "분자", "조각", "칸", "부분", "똑같이"]
const TOPIC_KO := ["분", "수", "크", "큰", "작", "같", "왜", "어떻", "어떤", "생각", "설명", "부분", "조각", "칠", "반", "몇", "이해", "알", "모르", "보", "그", "답", "나누", "말", "다시", "다른", "손", "엄지", "기다", "잠깐", "질문", "전체", "막대", "선", "점", "하나", "누", "뭐", "무엇", "확인", "시간", "다음", "여기", "이거", "이제"]

## In a lecture about fractions: is the line about the lesson at all? Loose on purpose. It only stops lines with
## no word of fractions, of asking or of thinking in them ("I love pizza").
static func on_topic(line: String, names: Array = []) -> bool:
	var t := line.to_lower()
	for who in names:
		t = t.replace(str(who).to_lower(), " ")
	if t.strip_edges(true, true).length() < 4 or RegEx.create_from_string("[0-9]").search(t) != null:
		return true
	for q in t.split("?", false):                 # the last question is what they would answer
		if q.strip_edges() != "" and t.contains("?"):
			t = q
	if ELSEWHERE.any(func(w): return t.contains(w)) and not MATH.any(func(w): return t.contains(w)):
		return false
	for w in TOPIC.split(" "):
		if RegEx.create_from_string("(^|[^a-z])" + w).search(t) != null:
			return true
	return TOPIC_KO.any(func(w): return t.contains(w))

const NUMBERS := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
const PARTS := {"half": 2, "halves": 2, "third": 3, "fourth": 4, "quarter": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9, "tenth": 10}
const THEIRS := ["you think", "you said", "you say", "you're saying", "you are saying", "you wrote", "you told", "so you", "why you", "somebody", "someone", "some people", "what if", "imagine", "pretend", "if ", "not true", "wrong", "다고", "라고", "라면", "다면", "맞을까", "틀", "다는", "paper says", "it says", " say ", " says", "told me", "you thought", "you believe", "you mean", "you guess", "you figured", "you picked", "you chose", "생각했", "했었", "you got", "you put", "you have", "되어 있", "쓰여", "써 있"]
## Checking that they agree, not asking: "1/8 is bigger than 1/4, right?"
const TAG_ON := "(?:, *|- *| )(?:right|okay|ok|correct|everyone agree|you know|yes|yeah|no|huh|got it|remember|see|(?:is|are|do|does|was|did|has|have)(?:n't| not)? (?:it|they|you|we|that))\\?$|(?:지|죠|지요|잖아|잖아요|거야|거예요|그렇지|그렇죠|맞지|맞죠)\\?$"
const ASKING := "^(?:(?:so|and|but|ok|okay|hey|well|now|wait|hm+|[a-z-]+,)[, ]+)*(?:is|are|isn't|aren't|do|does|did|don't|doesn't|can|could|would|will|should|might|has|have|was|were|when|where|who|whose|what|which|why|how|true or false|really)\\b"
const TELLING := "\\b(?:did you know|do you see|don't you see|can you see|do you know) (?:that|how)\\b|^(?:(?:so|and|ok|okay)[, ]+)*(?:see|remember|notice)\\b"
const FRACTION := "(?:[0-9]+ */ *[0-9]+|[0-9]+\\.[0-9]+|(?:a|an|one|two|three) [a-z]+)"
const CLAIM_ONLY := "^(?:(?:so|and|but|ok|okay|because)[, ]+)*" + FRACTION + " (?:is|equals) (?:[a-z]+ ){0,3}(?:than |to |as )?" + FRACTION + "\\?$"

## A line that compares two fractions the wrong way round. Only a sentence that says so outright, also when it
## ends in "right?" or is the bare claim with a question mark. Everything else with a question mark, and their
## own words said back, may be said.
static func _only_asks(s: String, more_asked: bool) -> bool:
	if RegEx.create_from_string("\\bor (?:is|are|isn't|not|maybe|the other)\\b[^,]*\\?$").search(s) != null:
		return true
	if RegEx.create_from_string(TELLING).search(s) != null or RegEx.create_from_string(TAG_ON).search(s) != null and RegEx.create_from_string(ASKING).search(s) == null:
		return false
	return more_asked or RegEx.create_from_string(CLAIM_ONLY).search(s) == null

static func wrong_math(line: String) -> bool:
	if not load("res://scripts/Edition.gd").on():
		return false
	var parts := RegEx.create_from_string("(?:[^.!?]|\\.(?=[0-9]))+[.!?]?").search_all(line.to_lower().replace("’", "'"))
	if RegEx.create_from_string("(?:because|왜냐하면) *(?:\\.{2,}|…)+ *\\??$").search(line.to_lower().strip_edges()) != null:      # left open for them to finish
		return false
	for part in parts:
		var s := part.get_string().strip_edges()
		if s.ends_with("?") and _only_asks(s, part != parts[-1] and line.strip_edges().ends_with("?")) or THEIRS.any(func(w): return s.contains(w)):
			continue
		var worth: Array = []
		var out := ""
		var at := 0
		for m in RegEx.create_from_string("\\b([0-9]+) */ *([0-9]+)|([0-9]+) *분의 *([0-9]+)|\\b(a|an|" + "|".join(NUMBERS) + ")[ -](" + "|".join(PARTS.keys()) + ")s?\\b|\\bhalf\\b|([0-9]+\\.[0-9]+)|\\b(?:one|1|a) whole\\b").search_all(s):
			var top := 1.0
			var bottom := 2.0
			if m.get_string(1) != "":
				top = float(m.get_string(1))
				bottom = float(m.get_string(2))
			elif m.get_string(3) != "":
				top = float(m.get_string(4))
				bottom = float(m.get_string(3))
			elif m.get_string(6) != "":
				top = float(maxi(1, NUMBERS.find(m.get_string(5))))
				bottom = float(PARTS[m.get_string(6)])
			elif m.get_string().ends_with("whole"):
				bottom = 1.0
			elif m.get_string(7) != "":
				top = float(m.get_string(7))
				bottom = 1.0
			if bottom == 0.0:
				continue
			out += s.substr(at, m.get_start() - at) + "<%d>" % worth.size()
			worth.append(top / bottom)
			at = m.get_end()
		out += s.substr(at)
		var said := RegEx.create_from_string("<(\\d+)>(?: is|'s| are)(?: always| really| actually| much| a bit| a little)* (smaller|less|bigger|larger|greater|more) than <(\\d+)>").search(out)
		if said != null:
			var a: float = worth[int(said.get_string(1))]
			var b: float = worth[int(said.get_string(3))]
			if not (a < b if said.get_string(2) in ["smaller", "less"] else a > b):
				return true
		said = RegEx.create_from_string("<(\\d+)> ?([<>]) ?<(\\d+)>").search(out)
		if said != null:
			var e: float = worth[int(said.get_string(1))]
			var f: float = worth[int(said.get_string(3))]
			if not (e < f if said.get_string(2) == "<" else e > f):
				return true
		said = RegEx.create_from_string("<(\\d+)> is (?:the )?(smaller|bigger|larger|greater)(?: one| fraction| piece)?,? (?:and|but|so) <(\\d+)>").search(out)
		if said != null:
			var g: float = worth[int(said.get_string(1))]
			var h: float = worth[int(said.get_string(3))]
			if not (g < h if said.get_string(2) == "smaller" else g > h):
				return true
		said = RegEx.create_from_string("<(\\d+)>(?: is| equals| =|=| is equal to| is the same as) ?<(\\d+)>").search(out)
		if said != null and not is_equal_approx(worth[int(said.get_string(1))], worth[int(said.get_string(2))]):
			return true
		said = RegEx.create_from_string("<(\\d+)>(?:은|는|이|가)? *<(\\d+)> *보다 *(?:더 *)?(커|크|큽|큰|작)").search(out)
		if said != null:
			var c: float = worth[int(said.get_string(1))]
			var d: float = worth[int(said.get_string(2))]
			if not (c < d if said.get_string(3) == "작" else c > d):
				return true
	return false

## Telling someone to settle down: the lecture has no move for that.
static func settles(line: String) -> bool:
	var t := line.to_lower()
	return QUIET.any(func(q): return t.contains(q))
