extends Node
## No line from Coach Vee is cut off, and none leaves its plate: the longest the server may send, and every
## line written for the classroom. English and Korean, both text sizes, with and without a touch screen.
const Edition = preload("res://scripts/Edition.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const UiText = preload("res://scripts/UiText.gd")
const EN := "You asked about their thinking and then waited, which gave them room to try. Next time, name the part of the idea that is right before you ask about the part that is not, so they can tell which piece to keep and which piece to look at again. Then let them put it in their own words and check it on the bars."
const KO := "아이의 생각을 먼저 묻고 기다려 준 덕분에 스스로 말해 볼 틈이 생겼어요. 다음에는 맞은 부분을 먼저 짚어 준 다음 아직 헷갈리는 부분을 물어보세요. 그러면 아이가 무엇을 그대로 두고 무엇을 다시 볼지 알 수 있어요. 그다음 막대 그림을 보면서 자기 말로 다시 설명하게 하고 끝까지 들어 주세요. 서두르지 않아도 괜찮아요, 천천히 가요."
var _bad := 0
var _n := 0

func _ready() -> void:
	LLMClient.use_stub = true
	TTSClient.enabled = false
	Telemetry._net = false
	var keep: int = InputFeel._touch
	for edition in [true, false]:
		Edition.force(edition)
		for large in [false, true]:
			for lang in ["en", "ko"]:
				GameState.set_language(lang)
				GameState.settings["large_text"] = large
				UiText.apply_text_scale()
				var at := "%s%s%s" % [lang, " large" if large else "", "" if edition else " usual"]
				var tip: String = EN if lang == "en" else KO
				await _crisis(at, tip)
				await _talk(at, tip)
				if edition:
					await _table(at, tip)
					for touch in [0, 1]:
						InputFeel._touch = touch
						await _room(at + (" touch" if touch else ""))
					InputFeel._touch = keep
					await _lecture(at)
	print("COACH LINE TEST: %s (%d lines, %d cut)" % ["PASS" if _bad == 0 else "FAIL", _n, _bad])
	get_tree().quit(0 if _bad == 0 else 1)

func _high(l: Label) -> float:
	return l.get_line_count() * float(l.get_line_height() + l.get_theme_constant("line_spacing"))

func _check(ok: bool, what: String) -> void:
	_n += 1
	if not ok:
		_bad += 1
		print("CUT ", what)

func _open(path: String, data: Dictionary) -> Node:
	var s: Node = load(path).instantiate()
	add_child(s)
	if s.has_method("setup"):
		s.setup(data)
	for i in 3:
		await get_tree().process_frame
	return s

func _shut(s: Node) -> void:
	s.queue_free()
	await get_tree().process_frame

func _crisis(at: String, tip: String) -> void:
	var cfg = load("res://scripts/Content.gd").json("res://data/scenarios/gym_capstone.json")
	var g = await _open("res://scenes/encounter/GymEncounter.tscn", {"scenario": cfg})
	for said in ["Okay.", tip.left(220 if at.begins_with("en") else 130)]:
		for coach in ["Good.", tip.left(300 if at.begins_with("en") else 180)]:
			g._dialogue.text = said
			g._coach.text = "Coach Vee: " + coach
			g._result.text = "Composure -12  |  Understanding +8  |  Two moves in a row that did not fit them" if at.begins_with("en") else "평정 -12  |  이해 +8  |  아이에게 맞지 않는 행동을 두 번 이어서 했어요"
			for i in 3:
				await get_tree().process_frame
			for l in [g._dialogue, g._result, g._coach]:
				_check(_high(l) <= l.size.y + 1.0 and l.get_theme_font_size("font_size") >= 12, "crisis %s: %s needs %d has %d at %dpx" % [at, l.text.left(24), _high(l), l.size.y, l.get_theme_font_size("font_size")])
			if g.get("_board") != null:
				var strip: Control = g._board["strip"]
				_check(g._coach.position.y + _high(g._coach) <= strip.position.y + strip.size.y + 1.0 and strip.position.y + strip.size.y <= 457.0, "crisis %s: coach below the plate" % at)
				_check(g._dialogue.position.y + _high(g._dialogue) <= strip.position.y + 1.0, "crisis %s: the student's words reach the coach" % at)
				_check((g._board["talk"] as Control).position.y >= 270.0, "crisis %s: plate over their faces, top %d" % [at, (g._board["talk"] as Control).position.y])
	await _shut(g)

func _talk(at: String, tip: String) -> void:
	Game.current_scenario_id = "discussion_fractions"
	Game.start_lesson("discussion_fractions", 300.0)
	var e = await _open("res://scenes/encounter/Encounter.tscn", {"persona_id": "noah_g5_fractions", "display_name": "Noah"})
	for said in ["Okay.", tip.left(220 if at.begins_with("en") else 130)]:
		e._dialogue.text = said
		e._coach.text = "Coach Vee: " + tip.left(300 if at.begins_with("en") else 180)
		e._talk.fit()
		await get_tree().process_frame
		for l in [e._dialogue, e._coach]:
			l.visible_characters = -1
			_check(_high(l) <= l.size.y + 1.0, "talk %s: %s needs %d has %d" % [at, l.text.left(24), _high(l), l.size.y])
	await _shut(e)

func _table(at: String, tip: String) -> void:
	Game.current_scenario_id = "group_work_fractions"
	Game.start_lesson("group_work_fractions", 300.0)
	var g = await _open("res://scenes/encounter/GroupCheckIn.tscn", {"members": [{"persona_id": "noah_g5_fractions", "display_name": "Noah"}, {"persona_id": "talia_dominator", "display_name": "Talia"}, {"persona_id": "priya_quiet", "display_name": "Priya"}]})
	g._set_dialogue(tip.left(220 if at.begins_with("en") else 130))
	g._set_coach("Coach Vee: " + tip.left(300 if at.begins_with("en") else 180))
	await get_tree().process_frame
	_check(_high(g._dialogue) <= 57.0, "table %s: words %d" % [at, _high(g._dialogue)])
	_check(_high(g._coach) <= 41.0, "table %s: coach %d" % [at, _high(g._coach)])
	await _shut(g)

func _room(at: String) -> void:
	Game.current_scenario_id = "discussion_fractions"
	Game.clear_lesson()
	Game.start_lesson("discussion_fractions", 300.0)
	var r = await _open("res://scenes/overworld/Overworld.tscn", {})
	var lines: Array = ["Coach Vee: you've heard everyone. Settle the room, then end the lesson when you like.",
		"Coach Vee: you've heard everyone. Keep the room together a little longer, then you can end the lesson."]
	for ev in r.INTERRUPTS:
		for o in ev["options"]:
			lines.append("Coach Vee: " + str(o.get("coach", "")))
	r.set_process(false)
	for t in lines:
		r._coach_hint.text = t
		await get_tree().process_frame
		var l: Label = r._coach_hint
		var w: float = l.get_theme_font("font").get_string_size(l.atr(t), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		_check(w <= l.size.x + 0.5, "room %s: %d of %d: %s" % [at, w, l.size.x, l.atr(t).left(200)])
	await _shut(r)

func _lecture(at: String) -> void:
	var s = await _open("res://scenes/encounter/LectureScene.tscn", {"scenario": load("res://scripts/Content.gd").json("res://data/scenarios/lecture_fractions.json")})
	var src := FileAccess.get_file_as_string("res://scenes/encounter/LectureScene.gd")
	for m in RegEx.create_from_string("\"((?:[^\"\\\\\\n]|\\\\.){30,})\"").search_all(src):
		var t := m.get_string(1)
		if not (t.contains(". ") or t.ends_with(".") or t.contains("  |  ")) or t.contains("res://") or not src.substr(maxi(0, m.get_start() - 400), 400).contains("_result.text"):
			continue
		s._result.text = t.replace("%s", "+12").replace("%d", "12")
		var l: Label = s._result
		var w: float = l.get_theme_font("font").get_string_size(l.atr(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		_check(w <= l.size.x + 0.5, "lecture %s: %d of %d: %s" % [at, w, l.size.x, l.atr(l.text).left(200)])
	await _shut(s)
