extends RefCounted
## The report card after a lecture, a crisis or a table check-in: the same card, words and order of
## sections as after a classroom period (ResultsCard). Reads what the lesson already knows; it
## decides, saves and logs nothing.

const ResultsCard = preload("res://scripts/ResultsCard.gd")
const UiText = preload("res://scripts/UiText.gd")

## Why a lecture move did nothing, in plain words. The log keeps its own wording.
const PLAIN := {
	"that was Present": "it was the third Present in a row",
	"the confusion gap": "they were already lost",
	"comprehension was only": "too few of them had it yet",
	"you picked before": "you moved on before the wait bar was full",
	"the room was mostly": "most of them had it already",
	"the same move again": "you had used it already, and no other move had landed since",
}
const NAMES := {"present": "Present", "ask": "Question", "wait": "Wait", "reexplain": "Repair", "poll": "Check"}

static func lecture(host: Control, won: bool, run: Dictionary, reward: Dictionary, s: Dictionary, moves: Array, buttons: Array) -> Control:
	var most := 0
	var row := 0
	var asked := 0
	for m in moves:
		row = row + 1 if str(m["tag"]) == "present" else 0
		most = maxi(most, row)
		asked += 1 if str(m["tag"]) in ["ask", "poll"] else 0
	var parts := [
		_part("Understanding", s["comprehension"], "you never checked what they understood" if asked == 0 else "you asked or checked %d times" % asked if asked > 1 else "you asked or checked once"),
		_part("Attention", s["attention"], "you talked %d times in a row" % most if most > 2 else "never more than two Presents in a row"),
		_part("Progress", s["progress"], "you got to the end" if float(s["progress"]) >= 100.0 else "the lesson stopped partway"),
	]
	# A goal on the board that was missed is named before any praise.
	var goal := float(s.get("attention_goal", 0.0))
	if float(s["attention"]) < goal:
		s["verdict"] = tr_("Cleared: they learned it. For an A, keep them listening too: attention was %d%%, the goal is %d%%." if won else "Attention ended at %d%%. The goal was %d%%.") % [int(s["attention"]), int(goal)]
	elif won and not (s.get("short_of", []) as Array).is_empty():
		s["verdict"] = tr_("Cleared. For an S, one thing is missing: %s.") % str(s["short_of"][0])
	var more: Array = []
	if float(s["attention"]) < goal:
		var low := 0
		var at := -1
		for i in moves.size():
			var m := RegEx.create_from_string("Attention -([0-9]+)").search(str(moves[i].get("meter", "")))
			if m != null and int(m.get_string(1)) >= maxi(low, 1):
				low = int(m.get_string(1))
				at = i
		if at >= 0:
			more.append({"kind": "wrong", "text": tr_("Move %d  %s  ->  attention fell by %d  ->  that is where they slipped.") % [at + 1, tr_(str(NAMES.get(str(moves[at]["tag"]), ""))), low]})
	return _open(host, "LectureComplete", str(s["title"]) + "  ·  lecture review", won, run, reward, str(s["badge"]), s["score"], parts, moves, {
		"Understanding": "Check the whole class before you add anything new, and use Repair when they fall behind.",
		"Attention": "Keep each Present short. Then wait, and ask or check before the next one.",
		"Progress": "Go in small steps, but do keep going. Present again as soon as they are with you.",
	}, "Want more? Ask a different student each time.", buttons, str(s.get("verdict", "")), more)

static func crisis(host: Control, won: bool, run: Dictionary, reward: Dictionary, s: Dictionary, moves: Array, buttons: Array) -> Control:
	var told := moves.filter(func(m): return str(m["tag"]) == "tell").size()
	var parts := [
		{"label": "Reach", "frac": float(s["reached"]) / maxi(1, s["of"]), "value": "%d/%d" % [s["reached"], s["of"]],
			"cause": "you got to every one of them" if s["reached"] == s["of"] else "someone was still waiting for you"},
		_part("Order", s["order"], "the room stayed calm" if float(s["order"]) >= 66.0 else "the ones left waiting got louder"),
		_part("Composure", s["composure"], "you told instead of asking %d times" % told if told > 1 else "you kept your head"),
	]
	return _open(host, "GymComplete", str(s["title"]) + "  ·  review", won, run, reward, str(s["badge"]), s["score"], parts, moves, {
		"Reach": "Go to the most restless one first. One good move, then on to the next student.",
		"Order": "Don't stay at one desk. Look up, and settle whoever is getting loud.",
		"Composure": "Ask before you tell. Telling wears you down fastest.",
	}, "Want more? Get to all of them in fewer moves.", buttons)

static func table(host: Control, run: Dictionary, reward: Dictionary, s: Dictionary, moves: Array, buttons: Array) -> Control:
	var landed := moves.filter(func(m): return bool(m.get("targets", false))).size()
	var looked: bool = not moves.is_empty() and str(moves[0]["tag"]) in ["observe", "probe"]
	var parts := [
		_part("Understanding", float(s["understanding"]) * 100.0, "their thinking is out in the open"),
		_part("Shared talk", float(s["participation"]) * 100.0, "everyone at the table got a turn" if float(s["participation"]) >= 0.75 else "one or two still did most of the talking"),
		{"label": "Your moves", "frac": float(landed) / maxi(1, moves.size()), "value": "%d/%d" % [landed, moves.size()], "cause": "moves that helped the table"},
	]
	return _open(host, "GroupComplete", str(s["title"]) + "  ·  table review", true, run, reward, str(s["badge"]), s["score"], parts, moves, {
		"Understanding": "Press again later, with another move in between. The same move twice does nothing." if looked else "Observe first. Press once the mistake is out in the open.",
		"Shared talk": "Use Redistribute earlier, so the quiet one gets a turn.",
		"Your moves": "Change your move each time. The same one twice does nothing." if looked else "Watch before you talk. It costs nothing and shows you who to ask.",
	}, "Want more? Get there with fewer moves.", buttons)

static func _part(label: String, pct, cause: String) -> Dictionary:
	return {"label": label, "frac": float(pct) / 100.0, "value": "%d%%" % int(pct), "cause": cause}

static func _open(host: Control, name: String, title: String, won: bool, run: Dictionary, reward: Dictionary, badge: String, score: int,
		parts: Array, moves: Array, tips: Dictionary, best: String, buttons: Array, said := "", more: Array = []) -> Control:
	var page := Control.new()
	page.name = name
	page.size = UiText.DESIGN
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.z_index = 10
	host.add_child(page)
	UiText.keep_centered(page)
	var rank := str(run.get("rank", GameState._rank_for_score(score)))
	if not won and not rank in ["C", "D"]:
		rank = "C"                                   # not cleared: the stamp may not look like a win
	var weak := ResultsCard.weakest(parts)
	var badge_name := tr_(badge.capitalize())
	page.set_meta("card", ResultsCard.build(page, {
		"title": title, "rank": rank, "verdict": said if said != "" else ResultsCard.verdict(rank, str(parts[weak]["label"])), "parts": parts,
		"rewards": {"badge": badge if bool(reward.get("badge_new", false)) else "",
			"caption": "First clear" if bool(reward.get("badge_new", false)) else "Mission badge",
			"level_up": bool(reward.get("level_up", false)), "level_after": int(reward.get("level_after", 0)), "items": reward.get("items_awarded", {}),
			"none": "This mission has no badge." if badge == "" else tr_("You already have the %s badge.") % badge_name if not reward.is_empty() else tr_("Clear the mission to earn the %s badge.") % badge_name},
		"moments": more + moments(moves), "next": best if float(parts[weak]["frac"]) >= 0.9 else tips[str(parts[weak]["label"])], "buttons": buttons,
	}))
	return page

static func tr_(t: String) -> String:
	return TranslationServer.translate(t)

## The first move that helped and the first that did not, as in the classroom's review.
static func moments(moves: Array) -> Array:
	var out: Array = []
	for want in [true, false]:
		for i in moves.size():
			var m: Dictionary = moves[i]
			if bool(m.get("targets", false)) != want:
				continue
			var tag := str(m["tag"])
			var called := tr_(str(NAMES.get(tag, tag.capitalize())))
			if want:
				out.append({"kind": "right", "text": tr_("Move %d  %s  ->  it was what they needed  ->  they got further.") % [i + 1, called]})
			else:
				var why := "it wasn't what they needed yet"
				for k in PLAIN:
					if str(m.get("note", "")).begins_with(k):
						why = PLAIN[k]
				out.append({"kind": "early" if why == PLAIN["you picked before"] else "wrong", "text": tr_("Move %d  %s  ->  didn't land  ->  %s.") % [i + 1, called, tr_(why)]})
			break
	return out
