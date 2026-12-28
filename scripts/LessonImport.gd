extends RefCounted
const Cast = preload("res://scripts/Cast.gd")
## Offline lesson-plan -> scenario converter (no backend needed). Parses plan text for the
## activity format, duration, and subject, and maps them to a valid scenario (seating by
## task, objectives, roster). For content-specific student dialogue, the FastAPI backend
## (tools/llm_backend) fills persona_overrides; this heuristic gives the structure. Custom
## scenarios are written to user://scenarios/ so they work in exported builds.

const NAMES := {
	"talia_dominator": "Talia", "sam_withdrawn": "Sam", "diego_ell": "Diego",
	"jordan_skeptic": "Jordan", "priya_quiet": "Priya", "noah_g5_fractions": "Noah",
	"meilin_anxious": "Mei-Lin", "deshawn_offtask": "Deshawn",
	"riley_avoidant": "Riley", "marcus_volatile": "Marcus",
}

## An imported lesson uses the role table of the built-in mission with the same format (and
## the same students).
const CAST_FROM := {"discussion": "discussion_fractions", "lecture": "lecture_fractions",
	"group_work": "group_work_fractions", "independent": "independent_fractions"}

## Seating ids as the built-in mission titles name them ("Group Discussion (U-shape)").
const SEATING_NAMES := {"ushape": "U-shape", "ushape6": "U-shape", "rows": "rows", "rows8": "rows",
	"clusters": "clusters", "clusters8": "clusters", "pairs": "pairs"}

static func plan_to_scenario(text: String) -> Dictionary:
	var low := text.to_lower()
	var fmt := "discussion"
	var arr := "ushape"
	var badge := "echo"
	# English and Korean plan words (the Korean import screen invites a Korean plan).
	if _has(low, ["group", "collaborat", "station", "team", "jigsaw", "모둠", "협동", "협력", "직소"]):
		fmt = "group_work"; arr = "clusters"; badge = "balance"
	elif _has(low, ["independent", "seatwork", "worksheet", "practice set", "individual work", "개별", "학습지", "혼자 푸"]):
		fmt = "independent"; arr = "rows"; badge = "routine"
	elif _has(low, ["lecture", "direct instruction", "mini-lesson", "presentation", "강의", "설명식", "직접 교수"]):
		fmt = "lecture"; arr = "rows"; badge = "routine"
	elif _has(low, ["discussion", "number talk", "socratic", "seminar", "debate", "토의", "토론", "수 이야기", "하브루타"]):
		fmt = "discussion"; arr = "ushape"; badge = "echo"

	var minutes := _find_minutes(low)
	var period := 120
	if minutes > 0:
		period = clampi(int(round(minutes * 2.5)), 90, 180)

	var subject := _find_subject(text)
	var backdrop := _backdrop_for(fmt, low)
	var ros := _roster_for(fmt, arr)
	var objs: Array = [
		{"id": "attn", "label": "Keep attention at 65%+", "metric": "attention_min", "target": 65},
		{"id": "comp", "label": "Finish with composure at 50%+", "metric": "composure_min", "target": 50},
		{"id": "dis", "label": "At most 3 disruptions", "metric": "disruptions_max", "target": 3},
		{"id": "eq", "label": "Reach every student (%d)" % ros.size(), "metric": "engaged_min", "target": ros.size()},
	]
	if fmt == "discussion" or fmt == "lecture":
		objs.append({"id": "wt", "label": "Use wait time at least 2 times", "metric": "waittime_min", "target": 2})

	var rise := 8.0
	if fmt == "group_work":
		rise = 12.0
	elif fmt == "lecture":
		rise = 11.0

	return {
		"id": "custom_" + _slug(subject),
		"title": "%s  -  %s (%s)" % [subject, _say(_fmt_name(fmt)), _say(SEATING_NAMES.get(arr, arr))],
		"format": fmt, "mode": "lecture" if fmt == "lecture" else "overworld", "arrangement": arr,
		"period_seconds": period, "offtask_rise": rise,
		"roster": ros, "objectives": objs, "badge": badge,
		"cast_version": 2, "cast": Cast.roles_only(CAST_FROM[fmt]),
		"art_from": backdrop,   # the topic-matched mission whose room picture this lesson uses
		"story_hook": _story_hook_for(fmt, subject),
		"_source": "offline_import",
	}

static func save_custom(scenario: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute("user://scenarios")
	var id: String = str(scenario.get("id", "custom_lesson"))
	var f := FileAccess.open("user://scenarios/%s.json" % id, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(scenario, "\t"))
		f.close()
	return id

# --- helpers -----------------------------------------------------------------

static func _has(low: String, keys: Array) -> bool:
	for k in keys:
		if low.find(k) != -1:
			return true
	return false

static func _find_minutes(low: String) -> int:
	var re := RegEx.new()
	re.compile("(\\d{1,3})\\s*(?:min|minute|분)")
	var m := re.search(low)
	if m != null:
		return int(m.get_string(1))
	return 0

static func _find_subject(text: String) -> String:
	for raw in text.split("\n"):
		var line := raw.strip_edges().lstrip("*# ").strip_edges()   # ignore markdown bold/heading marks
		var l := line.to_lower()
		if l.begins_with("subject") or l.begins_with("topic") or l.begins_with("title") \
				or l.begins_with("과목") or l.begins_with("주제") or l.begins_with("단원") or l.begins_with("제목"):
			var idx := line.find(":")
			if idx != -1:
				var val := line.substr(idx + 1).strip_edges().lstrip("*").strip_edges()
				if val != "":
					return _clean_subject(val)
	# else first real markdown heading
	for raw2 in text.split("\n"):
		if raw2.strip_edges().begins_with("#"):
			var h := raw2.strip_edges().lstrip("# ").strip_edges()
			if h != "" and h.to_lower() != "lesson plan" and h != "수업 계획":
				return _clean_subject(h)
	return "Imported Lesson"

static func _clean_subject(s: String) -> String:
	# Drop a leading discipline prefix like "Mathematics - " or "Math — " for a tidy title.
	for sep in [" - ", " — ", " – "]:
		var d := s.find(sep)
		if d != -1 and d < 24:
			s = s.substr(d + sep.length()).strip_edges()
			break
	if s.length() > 40:
		s = s.substr(0, 40)
		var sp := s.rfind(" ")
		if sp > 16:
			s = s.substr(0, sp)
		s = s.strip_edges()
	# drop a dangling unmatched open parenthesis
	var op := s.rfind("(")
	if op != -1 and s.find(")", op) == -1:
		s = s.substr(0, op).strip_edges()
	return s if s != "" else "Imported Lesson"

static func _say(s: String) -> String:
	return str(TranslationServer.translate(s))

static func _fmt_name(fmt: String) -> String:
	match fmt:
		"lecture": return "Lecture"
		"group_work": return "Group Work"
		"independent": return "Independent Work"
		_: return "Discussion"

static func _backdrop_for(fmt: String, low: String) -> String:
	if _has(low, ["decimal", "place value", "hundredth", "tenth", "money", "소수", "자릿값"]):
		return "custom_comparing_decimals"
	if _has(low, ["force", "motion", "ramp", "cart", "push", "pull", "힘과 운동", "빗면", "수레"]):
		return "science_force_motion"
	if _has(low, ["main idea", "reading", "passage", "summary", "literacy", "중심 생각", "읽기", "요약"]):
		return "reading_main_idea"
	match fmt:
		"lecture": return "lecture_fractions"
		"group_work": return "group_work_fractions"
		"independent": return "independent_fractions"
		_: return "discussion_fractions"

static func _story_hook_for(fmt: String, subject: String) -> String:
	match fmt:
		"lecture":
			return "A short mini-lesson. Easy to lose them unless you keep checking who's still with you."
		"group_work":
			return "Groups are working and materials are everywhere. Find out what each group thinks before one kid takes over."
		"independent":
			return "It looks quiet. Walk the room anyway and catch the confusion early."
		_:
			return "Everyone has an idea about %s. Get those ideas out where the class can test them." % subject

static func _roster_for(fmt: String, arr: String) -> Array:
	var ids: Array
	var seats: Array
	match fmt:
		"lecture":
			ids = ["talia_dominator", "diego_ell", "jordan_skeptic", "marcus_volatile", "priya_quiet", "meilin_anxious", "deshawn_offtask", "noah_g5_fractions"]
			seats = [0, 2, 4, 5, 7, 9, 11, 13]
		"group_work":
			ids = ["talia_dominator", "noah_g5_fractions", "meilin_anxious", "diego_ell", "deshawn_offtask", "marcus_volatile", "priya_quiet", "sam_withdrawn"]
			seats = [0, 1, 4, 5, 8, 9, 12, 13]
		"independent":
			ids = ["riley_avoidant", "marcus_volatile", "deshawn_offtask", "noah_g5_fractions", "meilin_anxious", "sam_withdrawn", "diego_ell", "priya_quiet"]
			seats = [1, 3, 5, 7, 8, 10, 12, 14]
		_:
			ids = ["talia_dominator", "sam_withdrawn", "diego_ell", "jordan_skeptic", "priya_quiet", "noah_g5_fractions"]
			seats = [0, 1, 2, 4, 6, 8]
	var out: Array = []
	for i in range(ids.size()):
		out.append({"id": ids[i], "name": NAMES.get(ids[i], "Student"), "seat": seats[i]})
	return out

static func _slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch == " " or ch == "-" or ch == "_":
			out += "_"
	while out.find("__") != -1:
		out = out.replace("__", "_")
	out = out.strip_edges().lstrip("_").rstrip("_")
	if out == "":
		# A Korean (non-Latin) title: a stable short hash, so two imports never share an id.
		out = "lesson_%05d" % (absi(s.hash()) % 100000)
	if out.length() > 28:
		out = out.substr(0, 28)
	return out
