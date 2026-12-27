extends Node
## Dev: the game follows the approved role table (2026-12-26, "fixed table"). The table is
## written out here on purpose, so a changed data file fails instead of agreeing with itself.
## Checks the data, then what each real screen loads. Prints ROLETABLE PASS/FAIL.
const Cast = preload("res://scripts/Cast.gd")
const Content = preload("res://scripts/Content.gd")
const Narrative = preload("res://scripts/Narrative.gd")

const TABLE := {
	"lecture_fractions": {"talia_dominator": "dominator", "diego_ell": "anxious", "jordan_skeptic": "off_task", "marcus_volatile": "skeptic", "priya_quiet": "misconception", "meilin_anxious": "explodes", "deshawn_offtask": "needs_time", "noah_g5_fractions": "quiet_knower"},
	"independent_fractions": {"riley_avoidant": "needs_time", "marcus_volatile": "anxious", "deshawn_offtask": "quiet_knower", "noah_g5_fractions": "off_task", "meilin_anxious": "misconception", "sam_withdrawn": "explodes", "diego_ell": "withdrawn", "priya_quiet": "refuses"},
	"discussion_fractions": {"talia_dominator": "dominator", "sam_withdrawn": "withdrawn", "diego_ell": "skeptic", "jordan_skeptic": "quiet_knower", "priya_quiet": "needs_time", "noah_g5_fractions": "misconception"},
	"reading_main_idea": {"talia_dominator": "withdrawn", "sam_withdrawn": "misconception", "diego_ell": "quiet_knower", "jordan_skeptic": "skeptic", "priya_quiet": "dominator", "noah_g5_fractions": "needs_time"},
	"culturally_responsive_intro": {"jordan_skeptic": "misconception", "diego_ell": "needs_time", "riley_avoidant": "off_task", "sam_withdrawn": "refuses", "deshawn_offtask": "skeptic", "noah_g5_fractions": "withdrawn"},
	"custom_comparing_decimals": {"talia_dominator": "skeptic", "sam_withdrawn": "quiet_knower", "diego_ell": "needs_time", "jordan_skeptic": "dominator", "priya_quiet": "withdrawn", "noah_g5_fractions": "misconception"},
	"group_work_fractions": {"talia_dominator": "withdrawn", "noah_g5_fractions": "off_task", "meilin_anxious": "quiet_knower", "diego_ell": "misconception", "deshawn_offtask": "anxious", "marcus_volatile": "dominator", "priya_quiet": "explodes", "sam_withdrawn": "needs_time"},
	"science_force_motion": {"talia_dominator": "anxious", "noah_g5_fractions": "dominator", "meilin_anxious": "needs_time", "diego_ell": "explodes", "deshawn_offtask": "off_task", "marcus_volatile": "misconception", "priya_quiet": "withdrawn", "sam_withdrawn": "quiet_knower"},
	"gym_capstone": {"noah_g5_fractions": "explodes", "deshawn_offtask": "misconception", "marcus_volatile": "quiet_knower", "priya_quiet": "off_task"},
}
## The original role of each child (what rows logged before cast_version mean).
const ORIGINAL := {"deshawn_offtask": "off_task", "marcus_volatile": "explodes", "jordan_skeptic": "skeptic", "riley_avoidant": "refuses", "noah_g5_fractions": "misconception", "meilin_anxious": "anxious", "sam_withdrawn": "withdrawn", "priya_quiet": "quiet_knower", "diego_ell": "needs_time", "talia_dominator": "dominator"}

var fails := 0
var checks := 0

func _ok(label: String, cond: bool) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("ROLETABLE | [XX] %s" % label)

func _ready() -> void:
	LLMClient.use_stub = true
	TTSClient.enabled = false
	Telemetry._net = false
	GameState.settings["language"] = "en"
	_data()
	_imports()
	_logs()
	_story()
	await _screens()
	_korean()
	print("ROLETABLE | %d checks" % checks)
	print("ROLETABLE %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	get_tree().quit(0 if fails == 0 else 1)

func _same_scoring(label: String, got: Dictionary, legacy: Dictionary) -> void:
	var steps := func(d): return (d.get("paths", []) as Array).map(func(p): return p["steps"])
	_ok(label + ": paths follow the role", steps.call(got) == steps.call(legacy) and not steps.call(got).is_empty())
	_ok(label + ": badge follows the role", got.get("badge") == legacy.get("badge"))
	_ok(label + ": Connect follows the role", got.get("connect_resolves") == legacy.get("connect_resolves"))
	_ok(label + ": airtime follows the role", got.get("traits", {}).get("talkativeness", 0.5) == legacy.get("traits", {}).get("talkativeness", 0.5))

func _data() -> void:
	var changed := 0
	var seats := 0
	var per_child := {}
	var by_role := {}
	for pid in ORIGINAL:
		by_role[ORIGINAL[pid]] = pid
	var names: Array = ORIGINAL.keys().map(func(p): return str(Cast.child(p)["display_name"]))
	for role in by_role:
		var blob := " " + JSON.stringify(Cast.role(role)).to_lower() + " "
		var re := RegEx.new()
		re.compile("\\b(%s)\\b" % "|".join(names).to_lower())
		_ok("role %s names no child" % role, re.search(blob) == null)
		re.compile("\\b(he|she|him|his|her|hers|himself|herself)\\b")
		_ok("role %s has no he/she" % role, re.search(blob) == null)
	for sid in TABLE:
		var cfg := Cast.scenario(sid)
		var roster: Array = (cfg["roster"] as Array).map(func(r): return str(r["id"]))
		_ok("%s: cast covers the roster exactly" % sid, roster.size() == (TABLE[sid] as Dictionary).size() and (cfg["cast"] as Dictionary).size() == roster.size())
		var before: Array = roster.map(func(p): return ORIGINAL[p])
		var after: Array = roster.map(func(p): return Cast.role_id(cfg, p))
		before.sort()
		after.sort()
		_ok("%s: same set of roles as before" % sid, before == after)
		for pid in roster:
			var at := "%s/%s" % [sid, pid]
			var role := str(TABLE[sid].get(pid, "?"))
			seats += 1
			changed += int(role != ORIGINAL[pid])
			per_child[pid] = per_child.get(pid, []) + [role]
			_ok(at + ": role is the approved one", Cast.role_id(cfg, pid) == role)
			var got := Cast.persona(cfg, pid)
			_same_scoring(at, got, Cast.child(by_role[role]))
			_ok(at + ": still the same child", got["display_name"] == Cast.child(pid)["display_name"] and got["assets"] == Cast.child(pid)["assets"])
			for f in ["opening_line", "win_line"]:
				_ok("%s: own %s" % [at, f], str(cfg["cast"][pid].get(f, "")) == str(got[f]) and str(got[f]) != "")
			if str(cfg["mode"]) == "overworld" and str(cfg["format"]) != "group_work":
				_ok(at + ": own connect_line", str(cfg["cast"][pid].get("connect_line", "")) != "")
			if role == "misconception":
				_ok(at + ": the wrong idea is this lesson's", str(cfg["cast"][pid].get("misconception", "")) != "")
	_ok("60 seats", seats == 60)
	_ok("51 seats changed", changed == 51)
	for pid in per_child:
		for r in per_child[pid]:
			_ok("%s has %s at most twice" % [pid, r], (per_child[pid] as Array).count(r) <= 2)
	print("ROLETABLE | seats %d, changed %d, off-task+explodes held by Deshawn/Marcus %d of 11" % [seats, changed,
		(per_child["deshawn_offtask"] + per_child["marcus_volatile"]).filter(func(r): return r in ["off_task", "explodes"]).size()])

func _imports() -> void:
	var LI = load("res://scripts/LessonImport.gd")
	for pair in [["a discussion", "discussion_fractions"], ["a lecture", "lecture_fractions"], ["group work", "group_work_fractions"], ["independent work", "independent_fractions"]]:
		var s: Dictionary = LI.plan_to_scenario("Title: Rocks\n%s for 40 minutes" % pair[0])
		for r in s["roster"]:
			_ok("import %s: %s keeps the table" % [pair[0], r["id"]], Cast.role_id(s, r["id"]) == str(TABLE[pair[1]].get(r["id"], "?")))
			var p := Cast.persona(s, r["id"])
			_ok("import: no fraction line in a rocks lesson (%s)" % r["id"], not (str(p["opening_line"]) + str(p["win_line"]) + str(p["connect_line"])).to_lower().contains("fourth"))
	# A lesson saved before the recast has no cast block and plays as it did.
	var old := {"id": "custom_old", "roster": [{"id": "deshawn_offtask"}], "persona_overrides": {"deshawn_offtask": {"opening_line": "old line"}}}
	_ok("old import keeps the original role", Cast.role_id(old, "deshawn_offtask") == "off_task" and Cast.version(old) == 1)
	_ok("old import keeps its lines", Cast.persona(old, "deshawn_offtask")["opening_line"] == "old line")

func _logs() -> void:
	Telemetry.log_event({"event": "resolve", "scenario_id": "gym_capstone", "persona_id": "marcus_volatile"})
	var e: Dictionary = Telemetry._buffer[-1]
	_ok("log: role_id and cast_version", e.get("role_id") == "quiet_knower" and int(e.get("cast_version", 0)) == 2 and e.get("persona_id") == "marcus_volatile")
	Competency.reset_estimates()
	Game.current_scenario_id = "discussion_fractions"
	Competency.observe("elicit", "misconception", ["elicit"], {"targets": true}, {})
	_ok("competency item is move::role", Competency.beta.has("elicit::misconception"))
	Competency.reset_estimates()
	var CF = load("res://scripts/CoachFeedback.gd")
	Game.current_scenario_id = "independent_fractions"
	var ways: Array = CF.analyze([{"turn": 1, "tag": "wait", "targets": true, "fit": "advance", "student": "Deshawn", "path": "Deliberate call with time"}])["ways"]
	_ok("coach advice follows the role, not the child", str(ways).contains("Build on their idea") and not str(ways).contains("Least-to-most"))

func _story() -> void:
	Narrative._data = {}
	var said := func(sid):
		var out := ""
		for b in Narrative.chapter(sid)["intro"]:
			out += Narrative.line_text(b, Cast.scenario(sid)) + "\n" + str(b.get("fallback", "")) + "\n"
		return out
	_ok("story 2: Sam, not Marcus, is stuck", said.call("independent_fractions").contains("Sam has erased") and not said.call("independent_fractions").contains("Marcus"))
	_ok("story 8: nobody is 'the angry one'", not said.call("science_force_motion").contains("angry") and not said.call("science_force_motion").contains("dumb"))
	_ok("story 9: no crying, no thrown chair", said.call("gym_capstone").contains("Deshawn's hand is up") and not said.call("gym_capstone").contains("crying") and not said.call("gym_capstone").contains("Marcus"))

func _screens() -> void:
	for sid in TABLE:
		Game.current_scenario_id = sid
		var cfg := Cast.scenario(sid)
		Game.start_lesson(sid, 120.0)
		match str(cfg["mode"]):
			"gym", "lecture":
				var gym := str(cfg["mode"]) == "gym"
				var s: Node = load("res://scenes/encounter/%s.tscn" % ("GymEncounter" if gym else "LectureScene")).instantiate()
				add_child(s)
				s.setup({"scenario": cfg})
				await get_tree().process_frame
				if gym:
					for st in s.students:
						_ok("gym screen: %s" % st["pid"], st["role_id"] == TABLE[sid][st["pid"]] and st["opening_line"] == cfg["cast"][st["pid"]]["opening_line"])
				else:
					for r in s._build_scenario_context(0)["roster"]:
						_ok("lecture request: %s" % r["persona_id"], r["role_id"] == TABLE[sid][r["persona_id"]] and r["opening_line"] == cfg["cast"][r["persona_id"]]["opening_line"])
				s.queue_free()
			_:
				var ow: Node = load("res://scenes/overworld/Overworld.tscn").instantiate()
				add_child(ow)
				await get_tree().process_frame
				_ok("%s: everyone is in the room" % sid, ow._npcs.size() == (TABLE[sid] as Dictionary).size())
				if str(cfg["format"]) == "group_work":
					for t in ow._npcs:
						var pod: Array = ow._build_pod(ow._npcs[t])
						for m in pod:
							_ok("%s pod: %s" % [sid, m["persona_id"]], m["role_id"] == TABLE[sid][m["persona_id"]])
						for pt in ow._group_scenario_context(pod)["pod_targets"]:
							_ok("%s pod line: %s" % [sid, pt["persona_id"]], pt["opening_line"] == cfg["cast"][pt["persona_id"]]["opening_line"])
				ow.queue_free()
				await get_tree().process_frame
				if str(cfg["format"]) != "group_work":
					for pid in TABLE[sid]:
						var e: Node = load("res://scenes/encounter/Encounter.tscn").instantiate()
						add_child(e)
						e.setup({"persona_id": pid, "display_name": "x"})
						_ok("%s encounter: %s role and line" % [sid, pid], e.role_id == TABLE[sid][pid] and e.opening_line == cfg["cast"][pid]["opening_line"]
							and str(e._dialogue.text).contains(e.opening_line))
						_ok("%s encounter: %s badge" % [sid, pid], e.target_badge == str(Cast.role(e.role_id)["badge"]))
						e.queue_free()
						await get_tree().process_frame

## Korean lines for the new roles come later: until then the whole Korean game keeps the
## original casting, so no line can contradict the role behind it.
func _korean() -> void:
	GameState.settings["language"] = "ko"
	Narrative._data = {}
	var hangul := RegEx.new()
	hangul.compile("[가-힣]")
	for sid in TABLE:
		var cfg := Cast.scenario(sid)
		_ok("ko %s: original casting" % sid, Cast.version(cfg) == 1)
		for pid in TABLE[sid]:
			var p := Cast.persona(cfg, pid)
			_ok("ko %s/%s: original role" % [sid, pid], p["role_id"] == ORIGINAL[pid])
			for f in ["opening_line", "win_line", "connect_line", "asset_hint", "target_label"]:
				_ok("ko %s/%s: %s is Korean" % [sid, pid, f], hangul.search(str(p[f])) != null)
	var m9 := ""
	for b in Narrative.chapter("gym_capstone")["intro"]:
		m9 += Narrative.line_text(b, Cast.scenario("gym_capstone"))
	_ok("ko story 9 is the original scene, all names filled", m9.contains("태민") and not m9.contains("{"))
	GameState.settings["language"] = "en"
	Narrative._data = {}
