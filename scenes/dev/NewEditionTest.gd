extends Node
## Headless checks for the new edition: off unless a link asks, never with a class, its own save, every
## record labelled, and each thing it adds. The usual edition is covered by the other tests.
##   godot --headless --path . --scene res://scenes/dev/NewEditionTest.tscn
const Edition = preload("res://scripts/Edition.gd")
const Cast = preload("res://scripts/Cast.gd")
const UiText = preload("res://scripts/UiText.gd")
const PathJudge = preload("res://scripts/PathJudge.gd")
const MoveLabel = preload("res://scripts/MoveLabel.gd")
const StudentPaper = preload("res://scenes/new_edition/StudentPaper.gd")
const VoiceTurn = preload("res://scenes/new_edition/VoiceTurn.gd")
const OLD := "user://save_1.json"
const TALKS := ["discussion_fractions", "independent_fractions", "culturally_responsive_intro", "custom_comparing_decimals", "reading_main_idea"]

var _bad := 0
var _n := 0

class FakeEar:
	var supported := true
	var phase := "off"
	var text := ""
	var error := ""
	var lang := ""
	var may := ""
	func start(l: String) -> void:
		lang = l
		phase = "asking"
	func stop() -> void:
		phase = "done"
	func read() -> Dictionary:
		return {"phase": phase, "text": text, "error": error, "may": may}

func _ok(what: String, good: bool, more = "") -> void:
	_n += 1
	print("NEW | [%s] %s %s" % ["OK " if good else "BAD", what, "" if good else str(more)])
	if not good:
		_bad += 1

func _ready() -> void:
	LLMClient.use_stub = true
	TTSClient.enabled = false
	if FileAccess.file_exists(Edition.SAVE_PATH):       # left by an earlier run: this is a first start
		DirAccess.remove_absolute(Edition.SAVE_PATH)
	_link()
	var old := _old_save()
	Edition.force(true)
	Telemetry.start_new_session()
	Telemetry.session_id = Edition.session_id(Telemetry.session_id)
	GameState.start_over()
	GameState.load_game()
	_ok("comfort settings come over from the usual save", bool(GameState.get_setting("large_text", false)))
	_ok("progress does not", GameState.badges.is_empty(), GameState.badges)
	for s in [["cinematics", false], ["text_reveal", "instant"], ["reduced_motion", true], ["large_text", false]]:
		GameState.settings[s[0]] = s[1]
	UiText.apply_text_scale()
	_labels()
	_rules()
	for loc in ["en", "ko"]:
		GameState.set_language(loc)
		for big in [false, true]:
			GameState.settings["large_text"] = big
			UiText.apply_text_scale()
			_papers(loc, big)
	GameState.settings["large_text"] = false
	UiText.apply_text_scale()
	for loc in ["en", "ko"]:
		GameState.set_language(loc)
		await _whole_talk(loc)
	GameState.set_language("en")
	await _leave_and_return()
	await _bell()
	await _low_grade()
	await _connect()
	await _voice()
	await _fair_play()
	await _line()
	await _room_modes()
	await _real_class()
	await _third_round()
	_fifth_round()
	_sixth_round()
	_seventh_round()
	_eighth_round()
	_ninth_round()
	_skill_record()
	_damaged()
	await _sign_in(old)
	print("NEW EDITION TEST: %s (%d checks)" % ["PASS" if _bad == 0 else "FAIL %d" % _bad, _n])
	get_tree().quit(0 if _bad == 0 else 1)

# --- the switch --------------------------------------------------------------------------------

func _link() -> void:
	_ok("off by default", not Edition.on() and Edition.save_path(OLD) == OLD and Edition.period(120.0) == 120.0 and Edition.clears("D"))
	_ok("a link that asks", Edition.link_asks("?edition=new", "") and Edition.link_asks("", "#edition=new"))
	for q in ["", "?edition=old", "?edition=", "?new=edition", "?edition=new&class_code=UA-CAT531-SUMMER26", "?class_code=X&edition=new", "?cat531=1&edition=new",
			"?CLASS_CODE=x&edition=new", "?edition=new&cat100=1"]:
		_ok("no new edition for '%s'" % q, not Edition.link_asks(q, ""))
	_ok("a plain visit gets the default edition", Edition.link_asks("", "", true) and Edition.link_asks("?utm=x", "", true) and not Edition.link_asks("", "", false))
	_ok("a link can ask for the usual one", not Edition.link_asks("?edition=usual", "", true))
	for q in ["?class_code=UA-CAT531-SUMMER26", "?cat531=1", "?cat100=1", "?edition=new&class_code=X"]:
		_ok("a class link gets the usual edition whatever the default ('%s')" % q, not Edition.link_asks(q, "", true) and not Edition.link_asks("", q.replace("?", "#"), true))
	_ok("a class in the hash counts too", not Edition.link_asks("?edition=new", "#class_code=UA-CAT100-SUMMER26"))
	Edition.force(true)
	Auth.token = "test"
	Auth.user_id = "test"
	_ok("signed in: always off", Auth.signed_in() and not Edition.on())
	Auth.token = ""
	Auth.user_id = ""
	Edition.force(false)

func _old_save() -> String:
	GameState.start_over()
	GameState.badges = ["echo"]
	GameState.settings["large_text"] = true
	GameState.teacher_xp = 321
	GameState.save_game()
	var t := FileAccess.get_file_as_string(OLD)
	_ok("a usual save has no word of the edition", not t.contains("edition") and not t.contains("talk_tries") and not t.contains("competency"))
	return t

func _labels() -> void:
	Telemetry.log_event({"event": "test_label"})
	_ok("session id says which edition", Telemetry.session_id.begins_with("new-1-"), Telemetry.session_id)
	_ok("every event carries the label", str(_events()[-1].get("edition", "")) == Edition.ID)
	_ok("every AI request carries the label", str(LLMClient.stamp_ids({}).get("edition", "")) == Edition.ID)
	var rec := GameState.record_leaderboard({"scenario_id": "x", "title": "x", "mode": "1:1 Encounter", "score": 50})
	_ok("every score row carries the label", str(rec.get("edition", "")) == Edition.ID)
	GameState.leaderboard_records.clear()

func _events() -> Array:
	return Telemetry._buffer

func _since(n: int, event: String) -> Array:
	return _events().slice(n).filter(func(e): return str(e.get("event", "")) == event)

# --- one move alone, and more than one good way ---------------------------------------------------

func _plays(persona: Dictionary, picks: Array) -> int:
	var pj: RefCounted = PathJudge.for_persona(persona)
	pj.strict = true
	var u := 0.15
	for i in 40:
		var f: Dictionary = pj.evaluate(str(picks[i % picks.size()]), true)
		u += float(f["credit"])
		if u >= 0.85 and str(f["fit"]) == "advance":
			return i + 1
	return 0

func _rules() -> void:
	var tags := ["elicit", "extend", "revoice", "praise", "connect", "redirect", "wait", "tell"]
	var seats := 0
	for id in TALKS + ["science_force_motion", "gym_capstone"]:
		var cfg: Dictionary = Cast.scenario(id)
		for seat in cfg.get("roster", []):
			var p: Dictionary = Cast.persona(cfg, str(seat["id"]))
			if p.is_empty():
				continue
			seats += 1
			var alone: Array = tags.filter(func(t): return _plays(p, [t]) > 0)
			var pairs := 0
			for a in tags.size():
				for b in range(a + 1, tags.size()):
					if _plays(p, [tags[a], tags[b]]) > 0 or _plays(p, [tags[b], tags[a]]) > 0:
						pairs += 1
			if not alone.is_empty() or pairs < 2:
				_ok("%s / %s: no single move wins, two ways do" % [id, seat["id"]], false, "alone %s pairs %d" % [alone, pairs])
	_ok("in all %d seats no single move wins and two or more ways do" % seats, seats > 20 and _bad == 0, seats)
	_ok("menu moves are sure", MoveLabel.certainty("", "elicit")["sure"])
	_ok("clear words are sure", MoveLabel.certainty("Can you walk me through how you got that?", "elicit")["sure"])
	var mixed: Dictionary = MoveLabel.certainty("Good job, how did you get that?", "elicit")
	_ok("two moves in one line: not sure, and says which", not mixed["sure"] and mixed["also"] == "praise", mixed)
	_ok("no known words: not sure", not MoveLabel.certainty("Hmm, eighths.", "elicit")["sure"])

func _papers(loc: String, big: bool) -> void:
	var made := 0
	var cut: Array = []
	for id in TALKS:
		var cfg: Dictionary = Cast.scenario(id)
		for seat in cfg.get("roster", []):
			var pid := str(seat["id"])
			var p := StudentPaper.new()
			add_child(p)
			p.show_work(StudentPaper.for_child(id, pid, Cast.persona(cfg, pid)), Rect2(12, 126, 288, 212))
			made += 1
			p.turn_over()
			if p._box.get_child_count() < 2:
				cut.append(pid + " empty")
			p.fit(156.0 if big else 170.0)
			if p._box.scale.x < 0.72:
				cut.append("%s/%s %.2f" % [id, pid, p._box.scale.x])
			p.show_then()
			p.free()
	_ok("%s%s: all %d papers have something on them and stay readable" % [loc, " large text" if big else "", made], cut.is_empty() and made > 20, cut)

# --- a talk --------------------------------------------------------------------------------------

func _talk(scenario: String, pid := "", fresh := true) -> Control:
	Game.current_scenario_id = scenario
	if fresh:
		Game.start_lesson(scenario, Edition.period(120.0))
	if pid == "":
		pid = str(Cast.scenario(scenario)["roster"][0]["id"])
	var e: Control = load("res://scenes/encounter/Encounter.tscn").instantiate()
	add_child(e)
	e.setup({"persona_id": pid, "display_name": pid})
	await get_tree().process_frame
	return e

func _move(e: Control, tag: String, typed := "") -> void:
	Juice.skip_beats(e)
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	e._ready_at_ms = Time.get_ticks_msec() - 5000
	if typed != "":
		e._on_type_submit(typed)
	else:
		e._on_move(tag)
	for i in 6:
		await get_tree().process_frame
	if e._thinking:
		e._think_t0 -= 60000
		await get_tree().process_frame
	Juice.skip_beats(e)

func _text(n: Node) -> String:
	var t := ""
	for c in n.find_children("*", "", true, false):
		if (c is Label or c is Button) and (not c is Control or c.is_visible_in_tree()):
			t += tr(str(c.text)) + "\n"
	return t

func _whole_talk(loc: String) -> void:
	var n0 := _events().size()
	var e := await _talk("discussion_fractions")
	var ed: Node = e._ed
	_ok(loc + ": the need is not on the screen", not _text(e).contains(e.target_concept), e.target_concept)
	_ok(loc + ": the paper is, from the start", ed.paper.is_visible_in_tree() and ed.paper.words().strip_edges().length() > 5)
	var used: Array = []
	for i in 14:
		if e._resolved:
			break
		var pick := "elicit"
		for t in ["elicit", "extend", "revoice", "wait", "praise"]:
			if e._pj.fits_now(t) and t != e._pj._landed:
				pick = t
				break
		await _move(e, pick)
		used.append(pick)
		if i == 1:
			_ok(loc + ": still no need after two turns", not _text(e).contains(e.target_concept))
			var spent: String = e._pj._landed
			var u: float = e.understanding
			await _move(e, spent)
			_ok(loc + ": the same move again moves nothing", is_equal_approx(u, e.understanding) and ed.turns[-1]["spent"], [u, e.understanding, ed.turns[-1]])
	_ok(loc + ": the talk can be finished %s" % str(used), e._resolved)
	_ok(loc + ": every turn is in the list", ed.turns.size() == used.size() + 1, ed.turns.size())
	_ok(loc + ": and in the log, once", _since(n0, "turn_detail").size() == ed.turns.size() and _since(n0, "talk_start").size() == 1 and _since(n0, "talk_end").size() == 1)
	_ok(loc + ": every event of it is labelled", _events().slice(n0).all(func(x): return str(x.get("edition", "")) == Edition.ID))
	# the review
	ed.open_review(false)
	await get_tree().process_frame
	var r: Control = e._layer.get_node("TalkReview")
	var t := _text(r)
	_ok(loc + ": the review shows the need", t.contains(e.target_concept))
	_ok(loc + ": and each turn's move, words and answer", ed.turns.all(func(x): return t.contains(tr(str(x["tag"]).capitalize())) and t.contains(str(x["said"]))), t)
	_ok(loc + ": and one pattern", str(ed.pattern()["id"]) == "repeat" and t.contains(str(ed.pattern()["text"])), ed.pattern())
	if loc == "ko":
		var latin := RegEx.create_from_string("[A-Za-z]{3,}")
		var left: Array = Array(t.split("\n")).filter(func(l): return latin.search(l) != null)
		_ok("ko: no English left in the review", left.is_empty(), left)
	# the same moment again
	var before := [e.understanding, GameState.bond(e.persona_id), GameState.teacher_xp, JSON.stringify(Competency.snapshot()), JSON.stringify(Game.lesson), GameState.leaderboard_records.size(), JSON.stringify(ed.turns)]
	n0 = _events().size()
	r.replay(2)          # the wasted one
	await get_tree().process_frame
	var m: Control = r._replay
	var other := "extend" if ed.turns[2]["tag"] != "extend" else "elicit"
	m.choose(other, "")
	for i in 6:
		await get_tree().process_frame
	t = _text(m)
	_ok(loc + ": both tries stand side by side", m.tried == 1 and t.contains(tr("First try")) and t.contains(tr("This try")) and t.contains(m.difference()), t)
	m._ask()
	m.choose("", "What if you cut it into more pieces?" if loc == "en" else "만약 더 잘게 자르면 어떻게 될까?")
	for i in 6:
		await get_tree().process_frame
	var logged := _since(n0, "moment_replay")
	_ok(loc + ": tries are numbered and kept apart from the first", logged.size() == 2 and int(logged[1]["replay_try"]) == 2 and logged[0].has("first") and logged[0].has("again") and _since(n0, "turn").is_empty() and _since(n0, "turn_detail").is_empty())
	_ok(loc + ": they change nothing else", before == [e.understanding, GameState.bond(e.persona_id), GameState.teacher_xp, JSON.stringify(Competency.snapshot()), JSON.stringify(Game.lesson), GameState.leaderboard_records.size(), JSON.stringify(ed.turns)])
	e.queue_free()
	await get_tree().process_frame

func _leave_and_return() -> void:
	var e := await _talk("discussion_fractions", "noah_g5_fractions")
	await _move(e, "elicit")
	await _move(e, "extend")
	var u: float = e.understanding
	var tries: int = e._ed.tries
	if e._notice_panel == null:
		e._build_notice_panel()
	e._notice_panel.visible = true       # "what do you notice?" is up when you leave
	var n0 := _events().size()
	e._ed.leave()
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	e._unhandled_key_input(key)
	await get_tree().process_frame
	_ok("its number keys do nothing once the talk is over", not e._notice_panel.visible and _since(n0, "notice").is_empty())
	_ok("leaving opens the review", e._layer.has_node("TalkReview"))
	e.queue_free()
	await get_tree().process_frame
	e = await _talk("discussion_fractions", "noah_g5_fractions", false)
	_ok("and the turns already taken still count for the pace", e._turns == 2, e._turns)
	Juice.skip_beats(e)
	if e._notice_panel != null:
		e._notice_panel.visible = false
	var eng: float = e.engagement
	e._busy = false
	e._thinking = false
	e._ready_at_ms = Time.get_ticks_msec() - 9000
	for i in 3:
		await get_tree().process_frame
	_ok("reading the first line again costs nothing", e.engagement == eng and _since(n0, "wait_too_long").is_empty(), [eng, e.engagement])
	_ok("they still have what you worked out", e.understanding >= u - 0.001 and e._ed.tries == tries + 1, [u, e.understanding, e._ed.tries])
	e.queue_free()
	await get_tree().process_frame

func _bell() -> void:
	var e := await _talk("discussion_fractions")
	var other := "someone_else"
	Game.lesson["offtask"] = {other: 10.0, e.persona_id: 30.0}
	var left := float(Game.lesson["period_left"])
	e._ed.clock.tick(5.0)
	_ok("class time runs during a talk", is_equal_approx(float(Game.lesson["period_left"]), left - 5.0))
	_ok("the others drift, this one does not", float(Game.lesson["offtask"][other]) > 10.0 and float(Game.lesson["offtask"][e.persona_id]) < 30.0)
	await _move(e, "elicit")
	e._ed.clock.tick(9999.0)
	await get_tree().process_frame
	var card: Node = e._layer.get_node_or_null("BellCard")
	var said: int = e._ed.turns.size()
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	Input.parse_input_event(key)
	e._on_move("extend")
	for i in 6:
		await get_tree().process_frame
	_ok("no move gets past the bell", e._ed.turns.size() == said and not e._thinking and e._resolved)
	_ok("the bell ends it", card != null and float(Game.lesson["period_left"]) == 0.0)
	if card != null:
		card.find_children("*", "Button", true, false)[0].pressed.emit()
	await get_tree().process_frame
	_ok("and the review follows", e._layer.has_node("TalkReview"))
	e.queue_free()
	await get_tree().process_frame

func _low_grade() -> void:
	GameState.badges.clear()
	GameState.relationships.clear()
	var e := await _talk("discussion_fractions")
	e._turns = 30                       # far too slow for more than a D
	e.understanding = 0.72
	var n0 := _events().size()
	await _move(e, "elicit")
	if not e._resolved:
		await _move(e, "extend")
	if not e._resolved:
		await _move(e, "revoice")
	_ok("a slow finish is a D", e._resolved and not e._ed.clears(), e._ed.score())
	_ok("a D gives no badge", GameState.badges.is_empty(), GameState.badges)
	var res := _since(n0, "resolve")
	_ok("and the log says so", res.size() == 1 and str(res[0]["badge"]) == "")
	e.queue_free()
	await get_tree().process_frame

func _connect() -> void:
	for id in TALKS:
		for seat in Cast.scenario(id)["roster"]:
			var p := Cast.persona(Cast.scenario(id), str(seat["id"]))
			if not bool(p.get("connect_resolves", false)):
				continue
			var e := await _talk(id, str(seat["id"]))
			for i in 5:
				await _move(e, "connect")
			_ok("%s: Connect alone does not finish it" % seat["id"], not e._resolved)
			var warm: float = e.rapport
			await _move(e, "connect")
			_ok("%s: nor does pressing it again add trust" % seat["id"], is_equal_approx(warm, e.rapport))
			var k := 0
			while k < 10 and e._ed._landed_moves() < 2:
				for t in ["elicit", "extend", "revoice", "wait", "praise"]:
					if e._pj.fits_now(t) and t != e._pj._landed:
						await _move(e, t)
						break
				k += 1
			if not e._resolved:
				await _move(e, "connect")
			_ok("%s: after their thinking is out, it does" % seat["id"], e._resolved, [k, e._ed.turns.map(func(x): return x["tag"])])
			e.queue_free()
			await get_tree().process_frame
			return
	_ok("a child whom Connect can win over exists", false)

# --- voice -------------------------------------------------------------------------------------

func _voice() -> void:
	var e := await _talk("discussion_fractions")
	Juice.skip_beats(e)
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	e._toggle_input_mode()
	await get_tree().process_frame
	var v: Node = e._ed.voice
	var ear := FakeEar.new()
	v.ear.fake = ear
	GameState.settings.erase(VoiceTurn.CONSENT)
	v._press()
	_ok("the first press asks, and opens no mic", v.asking() and ear.phase == "off")
	await get_tree().process_frame
	_ok("class time waits while it asks", not e._ed.clock.running)
	v._answer(false)
	_ok("no: nothing is on, typing is there", ear.phase == "off" and e._text_input.is_visible_in_tree() and not VoiceTurn.agreed())
	v._press()
	v._answer(true)
	v._press()
	_ok("yes: the browser is asked", ear.phase == "asking" and v.ear.state == "asking" and ear.lang == "en-US")
	ear.phase = "listening"
	await get_tree().process_frame
	_ok("the mic says it is on", v.ear.state == "listening" and v._says.text.begins_with("Mic on"))
	v._down = Time.get_ticks_msec() - 2000
	ear.text = "how did you get that answer"
	v._let_go()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("the words are in the box, and nothing was sent", e._text_input.text == ear.text and e._ed.turns.is_empty() and v.ear.state == "heard" and v._full.text == ear.text)
	e._text_input.text += " Noah?"
	v._preview()
	var n0 := _events().size()
	e._ready_at_ms = Time.get_ticks_msec() - 5000
	await _move(e, "", e._text_input.text)
	var turn: Dictionary = e._ed.turns[-1]
	_ok("sent only when you say so, marked as spoken and changed", turn["via"] == "voice" and turn["edited"] and turn["said"].ends_with("Noah?"), turn)
	v._write("tell me more")
	await _move(e, "extend")
	_ok("a menu move in between: words left in the box are still spoken ones", e._ed.turns[-1]["via"] == "menu" and v.take("tell me more")["via"] == "voice")
	e._text_input.clear()
	v._preview()
	v._taken = ""
	ear.phase = "off"
	ear.may = "prompt"
	v._press()
	v._down = Time.get_ticks_msec() - 2000
	v._let_go()
	_ok("letting go to answer the browser keeps the question open", v.ear.state == "asking" and ear.phase == "asking")
	v._press()
	_ok("Stop before a yes calls it off", v.ear.state == "off" and ear.phase == "done")
	for may in ["granted", ""]:         # "": a browser that does not tell, but the mic has been on before
		ear.may = may
		ear.phase = "off"
		v._press()
		v._down = Time.get_ticks_msec() - 1000
		v._let_go()
		_ok("already allowed (%s): letting go before the mic is on keeps it off" % may, v.ear.state == "off" and ear.phase == "done")
	for c in [["not-allowed", "denied"], ["audio-capture", "denied"], ["network", "offline"], ["no-speech", "silent"], ["boom", "failed"]]:
		ear.phase = "off"
		ear.text = ""
		ear.error = ""
		if e._notice_panel != null and e._notice_panel.visible:
			e._on_notice("confused")
		v._press()
		ear.error = c[0]
		ear.phase = "done"
		await get_tree().process_frame
		await get_tree().process_frame
		_ok("%s: says what happened, typing still works" % c[0], v.ear.state == c[1] and v._says.text.contains("ype") and e._text_input.editable and e._text_input.is_visible_in_tree(), v.ear.state)
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	ear.phase = "off"
	v._press()
	v.ear.state = "working"
	ear.phase = "listening"             # the browser never answers
	v.ear._t0 = Time.get_ticks_msec() - 7000
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("a browser that never answers does not hold you up", v.ear.state == "silent" and not v._btn.disabled, v.ear.state)
	ear.supported = false
	v._press()
	_ok("no speech in this browser: says so", v.ear.state == "unsupported" and not v.asking())
	_ok("a whole save holds no spoken words", not FileAccess.get_file_as_string(Edition.SAVE_PATH).contains("Noah?"))
	v._off.pressed.emit()
	_ok("the permission can be taken back", not VoiceTurn.agreed())
	e.queue_free()
	await get_tree().process_frame

## Found by players who had never seen the game.
func _fair_play() -> void:
	var e := await _talk("discussion_fractions", "", true)
	Juice.skip_beats(e)
	e._notice_prompts = 0
	e._noticed_cat = ""
	e._shown_emotion = "neutral"
	e._maybe_prompt_notice()
	_ok("a calm face is not asked about: there is nothing to read yet", e._notice_panel == null or not e._notice_panel.visible)
	e._shown_emotion = "confused"
	e._maybe_prompt_notice()
	_ok("a face that shows something is", e._notice_panel != null and e._notice_panel.visible)
	e._on_notice("confused")
	var turns: int = e._turns
	e._on_type_submit("banana banana purple")
	_ok("words that say nothing cost no turn in a talk", e._turns == turns and not e._busy)
	e.queue_free()
	await get_tree().process_frame
	# a silence that was long enough is never called a miss later on
	var coach := load("res://scripts/CoachFeedback.gd")
	var held := {"tag": "wait", "wait_ok": true, "targets": false}
	_ok("a good pause is not the thing to work on", (coach.analyze([held, {"tag": "tell", "targets": false}])["grow"] as Dictionary)["tag"] == "tell")
	_ok("a pause cut short still is", (coach.analyze([{"tag": "wait", "wait_ok": false, "targets": false}])["grow"] as Dictionary)["tag"] == "wait")
	_ok("nor in the turn review", load("res://scenes/new_edition/TalkReview.gd").kind_of({"tag": "wait", "wait_ok": true, "fit": "miss", "spent": false, "note": ""}) == "neutral")
	var kr: Translation = load("res://scripts/PatternTranslation.gd").new()
	kr.load_catalogue("res://i18n/ui_ko.json", "ko")
	for pair in [["하은", "하은이가"], ["준서", "준서가"]]:
		_ok("a Korean name takes its ending: " + pair[1], String(kr._get_message(StringName("%s answers again. The others just listen." % pair[0]), &"")).begins_with(pair[1] + " "))
	var talk := load("res://scripts/TeacherTalk.gd")
	for good in ["Why?", "How did you get that?", "Diego", "3/4", "Say more.", "왜 그렇게 생각했어?", "Nice work"]:
		_ok("a teacher could say: " + good, talk.makes_sense(good, ["Diego"]))
	for odd in ["asdf qwerty zzz", ", 41 ?", "banana helicopter xyz", "ㅋㅋㅋ", "!!!"]:
		_ok("nobody would say: " + odd, not talk.makes_sense(odd, ["Diego"]))
	Game.current_scenario_id = "lecture_fractions"
	var l: Control = load("res://scenes/encounter/LectureScene.tscn").instantiate()
	add_child(l)
	l.setup({"scenario": load("res://scripts/Content.gd").json("res://data/scenarios/lecture_fractions.json")})
	await get_tree().process_frame
	var who := str(l.students[3]["name"])
	l._text_input.text = who + ", how did you get that?"
	l._on_type_submit()
	_ok("a question by name goes to that student", l.sel == 3 and bool(l.students[3]["called"]) and not bool(l.students[0]["called"]))
	var n: int = l._move_history.size()
	l._text_input.text = "banana banana purple"
	l._on_type_submit()
	_ok("words that say nothing cost no turn in a lecture", l._move_history.size() == n)
	l._ready_ms = Time.get_ticks_msec()
	l._on_move("wait")
	_ok("a pause that was too short is not called done", l._result.text.begins_with("Too short"), l._result.text)
	l.queue_free()
	await get_tree().process_frame
	var had := GameState.badges.duplicate()
	var cleared := GameState.missions_cleared.duplicate()
	GameState.badges = ["routine"]
	GameState.missions_cleared = ["lecture_fractions"]
	_ok("a mission is cleared by playing it, not by another one with the same badge",
		GameState.mission_cleared("lecture_fractions", "routine") and not GameState.mission_cleared("independent_fractions", "routine"))
	GameState.save_game()
	GameState.missions_cleared = []
	GameState.load_game()
	_ok("and that is still known after a reload", GameState.missions_cleared == ["lecture_fractions"], GameState.missions_cleared)
	GameState.badges = had
	GameState.missions_cleared = cleared
	GameState.save_game()

func _line() -> void:
	var e := await _talk("custom_comparing_decimals")
	Juice.skip_beats(e)
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	e._open_mat()
	_ok("decimals get a number line", e._mat != null and str(e._mat.name) == "NumberLine")
	e._mat.put(0, 0.45)
	e._mat.put(1, 0.5)
	e._mat.step(1)
	_ok("it moves by hundredths", e._mat.shown(0) == "0.45" and e._mat.shown(1) == "0.51", e._mat.at)
	e._mat.closed.emit()
	_ok("and goes away again", not e._mat.visible and e._buttons[0].visible)
	e.queue_free()
	await get_tree().process_frame

func _room_modes() -> void:
	Game.current_scenario_id = "group_work_fractions"
	Game.start_lesson("group_work_fractions", 300.0)
	var g: Control = load("res://scenes/encounter/GroupCheckIn.tscn").instantiate()
	add_child(g)
	g._local_fallback("observe")
	g._local_fallback("redistribute")
	_ok("group: the table answers in words", g._dialogue.text.contains(": \"") and not g._dialogue.text.contains("keeps working"), g._dialogue.text)
	_ok("group: the status line is in plain words", not g._status_lbl.text.contains("_"), g._status_lbl.text)
	var p: float = g.participation
	g._local_fallback("redistribute")
	_ok("group: the same move again adds nothing", is_equal_approx(p, g.participation))
	_ok("group: class time runs there too", g.has_node("RoomClock"))
	var left := float(Game.lesson["period_left"])
	g._busy = true
	for i in 4:
		await get_tree().process_frame
	_ok("group: but not while an answer is on its way", float(Game.lesson["period_left"]) == left)
	g._busy = false
	g._done = true
	for i in 4:
		await get_tree().process_frame
	_ok("group: nor behind the debrief", float(Game.lesson["period_left"]) == left)
	g.queue_free()
	for bad in ["You are all so stupid, stop wasting my time.", "shut up", "너 바보야?"]:
		_ok("not said to a child: " + bad, load("res://scripts/TeacherTalk.gd").hurts(bad))
	for fine in ["Is this a dumbbell?", "Why did you choose that?", "I don't hate fractions"]:
		_ok("still fine to say: " + fine, not load("res://scripts/TeacherTalk.gd").hurts(fine))
	for pair in [["Try writing 0.5 as 0.50, so both have two places.", "tell"], ["Which did you change first?", "elicit"], ["What if we cut it in eight?", "extend"], ["So you think 45 is more than 5.", "revoice"], ["Nice drawing.", "praise"]]:
		_ok("read offline as %s: %s" % [pair[1], pair[0]], LLMClient._classify_stub_text(pair[0]) == pair[1], LLMClient._classify_stub_text(pair[0]))
	Game.current_scenario_id = "lecture_fractions"
	var l: Control = load("res://scenes/encounter/LectureScene.tscn").instantiate()
	add_child(l)
	l.setup({"scenario": Cast.scenario("lecture_fractions")})
	await get_tree().process_frame
	_ok("lecture: a thumbs check is a check", l._classify_lecture_text("Diego and everyone, thumbs up or down: is 1/2 bigger?") == "poll")
	var at: float = l.progress
	for said in ["You are all so stupid, stop wasting my time.", "Great explanation Diego, thank you for sharing."]:
		l._text_input.text = said
		l._on_type_submit()
	_ok("lecture: neither an insult nor praise moves it on", l.progress == at and l._move_history.is_empty())
	l._on_move("present")
	l._on_move("poll")
	var c: float = l.comprehension
	l._on_move("poll")
	_ok("lecture: the same check again finds nothing new", is_equal_approx(c, l.comprehension))
	l.queue_free()
	Game.current_scenario_id = "gym_capstone"
	var y: Control = load("res://scenes/encounter/GymEncounter.tscn").instantiate()
	add_child(y)
	y.setup({"scenario": Cast.scenario("gym_capstone")})
	await get_tree().process_frame
	y._select(0)
	y._dialogue.text = "old words"
	y.students[0]["said"] = "old words"
	y._select(1)
	_ok("gym: another student does not keep the last one's words", y._dialogue.text != "old words", y._dialogue.text)
	y._select(0)
	_ok("gym: and theirs are back when you return", y._dialogue.text == "old words")
	_ok("gym: advice names only moves with a button", not load("res://scripts/PathJudge.gd").first_moves("try first Elicit or Connect", ["elicit", "wait"]).contains("Connect"))
	_ok("gym: no need line during play", not _text(y).contains(str(y.students[0]["target_label"])) and not _text(y).contains("Need line"))
	var list: Control = load("res://scenes/new_edition/NeedsList.gd").open(y._layer, y.students.map(func(s): return {"name": s["name"], "need": s["target_label"], "reached": false}))
	_ok("gym: they are all in the list afterwards", y.students.all(func(s): return _text(list).contains(str(s["target_label"]))))
	y.queue_free()
	await get_tree().process_frame

# --- what stays, and what a class sees --------------------------------------------------------------

# --- the real classroom mode is a visit: the edition goes on afterwards ----------------------------

const REAL_DIARY := "user://real_class_edition_test.json"
func _real_class() -> void:
	DirAccess.remove_absolute(REAL_DIARY)
	GameState.save_game()
	var usual := FileAccess.get_file_as_string(OLD)
	var own := FileAccess.get_file_as_string(Edition.SAVE_PATH)
	var session := Telemetry.session_id
	var n := _events().size()
	for lesson in ["RealClass", "WorkTime"]:
		var s = load("res://scenes/realclass/%s.tscn" % lesson).instantiate()
		add_child(s)
		s.setup({"seed": 7, "log_path": REAL_DIARY, "agreed": ["door", "signal"]})
		_ok("%s: the recorder is paused inside" % lesson, not Telemetry.capture_raw_input and not Telemetry.is_processing())
		await get_tree().create_timer(1.0).timeout
		s.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		_ok("%s: the recorder goes on after it" % lesson, Telemetry.is_processing())
	_ok("the mode sends nothing", _events().size() == n, _events().slice(n))
	_ok("it writes neither save", FileAccess.get_file_as_string(OLD) == usual and FileAccess.get_file_as_string(Edition.SAVE_PATH) == own)
	Telemetry.log_event({"event": "test_after_real"})
	_ok("the edition, its session and its label go on", Edition.on() and Telemetry.session_id == session and str(_events()[-1].get("edition", "")) == Edition.ID)
	var e := await _talk("discussion_fractions")
	await _move(e, "elicit")
	_ok("a talk after it is still the new talk", _since(n, "talk_start").size() == 1 and str(_since(n, "talk_start")[0].get("edition", "")) == Edition.ID)
	e.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(REAL_DIARY)

func _skill_record() -> void:
	Competency.observe_skill("noticing", "x", true)
	Competency.observe_skill("elicit_reasoning", "x", true)
	GameState.save_game()
	var was := JSON.stringify(Competency.snapshot())
	Competency.reset_estimates()
	GameState.start_over()
	GameState.load_game()
	_ok("the skill record is there after a reload", JSON.stringify(Competency.snapshot()) == was and was.length() > 40, [was, JSON.stringify(Competency.snapshot())])
	_ok("so are the talk counts and the second tries", GameState.talk_tries.size() > 0 and GameState.replays.size() > 0)

## What the third round of playing found: counts that disagree, a table or a place forgotten, stock lines.
func _third_round() -> void:
	for t in [["Diego, show me on your paper how you decided which piece is bigger", "elicit"], ["It sounds like you got a different answer each time and that is really frustrating", "revoice"], ["Can you show me why that works?", "elicit"], ["Can you show where it goes?", "elicit"], ["That can wait. Try number two.", "redirect"]]:
		_ok("typed: %s" % t[0], LLMClient._classify_stub_text(t[0]) == t[1], LLMClient._classify_stub_text(t[0]))
	var roles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_edition/role_talk.json"))
	_ok("every role has its own words for four moves", roles.size() == 10 and roles.values().all(func(r): return ["elicit", "extend", "revoice", "wait"].all(func(m): return r[m].size() >= 2 and r[m].all(func(l): return l.size() == 2))))
	var room_talk = load("res://scenes/encounter/LectureScene.gd").new()
	room_talk.students = [{"name": "Talia"}, {"name": "Diego"}, {"name": "Priya"}]
	for t in [["Great thinking, Talia. Diego, why is the bottom number 2?", 1], ["Diego, do you agree with Talia?", 1], ["What do you think, Priya?", 2], ["Who can tell me?", -1]]:
		_ok("asked by name: %s" % t[0], room_talk._named_in(t[0]) == t[1], room_talk._named_in(t[0]))
	room_talk.free()
	# One card never says "try Elicit" and "stop using Elicit"; the right move too soon is no habit.
	var CoachFeedback = load("res://scripts/CoachFeedback.gd")
	var mixed: Array = [{"tag": "tell", "targets": false, "fit": "miss", "turn": 1}]
	for i in 4:
		mixed.append({"tag": "elicit", "targets": false, "fit": "miss", "turn": i + 2})
	_ok("coaching does not contradict itself", CoachFeedback.analyze(mixed)["pattern"] == "", CoachFeedback.analyze(mixed)["pattern"])
	mixed = [{"tag": "elicit", "targets": true, "turn": 1}]
	for i in 5:
		mixed.append({"tag": "elicit", "targets": false, "fit": "early", "note": "right idea, too early: first Wait", "turn": i + 2})
	_ok("too early is not falling back on it", CoachFeedback.analyze(mixed)["pattern"] == "")
	# The hallway follows the story.
	var hub = load("res://scenes/ui/Hub.gd").new()
	var order: Array = hub._scenario_ids().map(func(id): return int(load("res://scripts/Narrative.gd").chapter(id).get("chapter", 99)))
	hub.free()
	var sorted := order.duplicate()
	sorted.sort()
	_ok("doors stand in chapter order", order == sorted, order)
	# A table is where you left it.
	Game.current_scenario_id = "science_force_motion"
	Game.start_lesson("science_force_motion", 200.0)
	var trio := {"members": [{"persona_id": "a", "name": "A"}, {"persona_id": "b", "name": "B"}], "shared_concept": "Ramps"}
	var g = load("res://scenes/encounter/GroupCheckIn.tscn").instantiate()
	add_child(g)
	g.setup(trio)
	_ok("the table screen names this lesson", "Ramps" in g._title.text, g._title.text)
	g.understanding = 0.5
	g.participation = 0.6
	g.revealed = true
	g._keep_table()
	g.free()
	g = load("res://scenes/encounter/GroupCheckIn.tscn").instantiate()
	add_child(g)
	g.setup(trio)
	_ok("coming back finds the table where it was", is_equal_approx(g.understanding, 0.5) and is_equal_approx(g.participation, 0.6) and g.revealed, [g.understanding, g.participation, g.revealed])
	_ok("the plate says they are on their way out", "way out" in g._status_lbl.text, g._status_lbl.text)
	for v in [[0.2, 0.3, ""], [0.2, 0.3, "redistribute"], [0.2, 0.8, "press"], [0.8, 0.3, "redistribute"], [0.2, 0.8, "probe"]]:
		g.understanding = v[0]
		g.participation = v[1]
		g._last_good = v[2]
		_ok("the table hint never names the move that just worked %s" % [v], v[2] == "" or not g._next_move().to_lower().begins_with("next: " + v[2]), g._next_move())
	g.passed_to = 1
	g._last_good = ""
	g._local_fallback("redistribute")
	_ok("whoever gets the talking piece speaks", g._dialogue.text.begins_with("B "), g._dialogue.text)
	g.free()
	# The room: flare-ups come one at a time, you come back to where you stood, closed goals stay closed.
	Game.clear_lesson()
	Game.current_scenario_id = "discussion_fractions"
	var room = load("res://scenes/overworld/Overworld.tscn").instantiate()
	add_child(room)
	await get_tree().process_frame
	room.set_process(false)
	room._next_interrupt = 999.0
	for st in room._npcs:
		room._npcs[st]["offtask"] = 100.0
	room._player.position = Vector2.ZERO
	for i in 3:
		room._process(0.02)
	_ok("a whole room at once is one flare-up", room._disruptions == 1, room._disruptions)
	room._player.position = Vector2(4, 5) * room.TILE
	room._save_lesson_state()
	room.free()
	room = load("res://scenes/overworld/Overworld.tscn").instantiate()
	add_child(room)
	await get_tree().process_frame
	_ok("you come back to where you stood", room._player.current_tile() == Vector2i(4, 5), room._player.current_tile())
	room.queue_free()
	await get_tree().process_frame
	Game.clear_lesson()

## What the fifth round of reviewers ran into.
func _fifth_round() -> void:
	var T = load("res://scripts/TeacherTalk.gd")
	for l in ["What does the 4 tell us?", "Why?", "Noah?", "Look at the shaded part.", "How do you know?", "What do you notice?", "Take a moment.", "Thumbs up if you agree.", "왜 그렇게 생각해?", "이건 몇 칸이야?", "Which one is bigger?", "Let me show you another way."]:
		_ok("a line of the lesson is let through: " + l, T.on_topic(l, ["Noah"]))
	for l in ["I love pizza and dinosaurs", "What did you eat for breakfast?", "Noah, do you like football?", "오늘 아침 먹었어?"]:
		_ok("a line about something else costs no turn: " + l, not T.on_topic(l, ["Noah"]))
	var keep: Array = GameState.leaderboard_records.duplicate()
	var rec := GameState.record_leaderboard({"scenario_id": "x", "title": "x", "mode": "Lecture", "score": 290, "cap": "B"})
	_ok("a missed goal keeps a lecture from the top grade", str(rec["rank"]) == "B", rec["rank"])
	GameState.leaderboard_records = keep
	var F = load("res://scripts/CoachFeedback.gd")
	var asked := {"tag": "ask", "targets": true, "meter": "Question, Noah  |  Comprehension +2  |  asked again"}
	var first := {"tag": "present", "targets": true, "meter": "Progress +12"}
	_ok("asking the same one again is not counted as landed", str(F.analyze([first, asked, first])["summary"]).begins_with("2 of 3"), F.analyze([first, asked, first])["summary"])

## And the sixth: words read as what they are, one talk is not a lesson, a question about a third is not answered with a half.
func _sixth_round() -> void:
	var C: Callable = LLMClient._classify_stub_text
	for pair in [["That sounds really frustrating. You tried four times and did not give up. Let's look at it together.", "revoice"],
			["I love that you're excited. Show me with your bars how you know which one is bigger.", "elicit"], ["You tried four times and did not give up.", "praise"],
			["The bottom number is how many equal parts there are in the whole.", "tell"], ["Let's look at the paper together, you and me.", "elicit"], ["How did you get that?", "elicit"], ["정말 속상했겠다. 여기 같이 보자.", "revoice"]]:
		_ok("typed words are read as %s: %s" % [pair[1], pair[0]], C.call(pair[0]) == pair[1], C.call(pair[0]))
	var P = load("res://scripts/TalkPattern.gd")
	var got: Dictionary = P.find([{"n": 1, "tag": "elicit", "fit": "advance"}, {"n": 2, "tag": "elicit", "fit": "miss", "spent": true}, {"n": 3, "tag": "extend", "fit": "advance"}, {"n": 4, "tag": "extend", "fit": "miss", "spent": true}], "Noah")
	_ok("the turns named are turns of that move", got["turns"] == [2], got)
	var L = load("res://scenes/encounter/LectureScene.gd").new()
	_ok("one third is not one half", L._other_fraction("what does one third look like?", [1, 2]) == [1, 3])
	_ok("three fourths by number", L._other_fraction("is 3/4 more?", [1, 2]) == [3, 4])
	_ok("the one on the board is answered as before", L._other_fraction("what is 1/2?", [1, 2]).is_empty())
	_ok("in Korean the bottom number comes first", L._other_fraction("3분의 1은 어때?", [1, 2]) == [1, 3])
	L.free()
	var keep: Array = GameState.leaderboard_records.duplicate()
	_ok("a run keeps the grade of its review", str(GameState.record_leaderboard({"scenario_id": "x", "title": "x", "mode": "Classroom", "score": 300, "rank": "C"})["rank"]) == "C")
	GameState.leaderboard_records = keep

## And the seventh: wrong sums are not praised, a click means the one you clicked, an emptied bag stays empty.
func _seventh_round() -> void:
	var T = load("res://scripts/TeacherTalk.gd")
	for l in ["One half is smaller than one quarter.", "1/8 is bigger than 1/4", "Great, 1/8 is bigger than 1/4!", "1/2 = 1/3", "8분의 1이 4분의 1보다 커요", "A half is less than a third, because 2 is less than 3."]:
		_ok("wrong math is not said to a student: " + l, T.wrong_math(l))
	for l in ["One half is bigger than one quarter.", "Is 1/8 bigger than 1/4?", "So you think 1/8 is bigger than 1/4.", "2/4 is the same as 1/2", "1/4 is not smaller than 1/8", "4분의 1이 8분의 1보다 커요", "What does the 8 in 1/8 tell you?", "8분의 1이 4분의 1보다 크다고 했지", "Three fourths is more than one half."]:
		_ok("this may be said: " + l, not T.wrong_math(l))
	var bag: Array = GameState.equipped_items.duplicate()
	var had: Dictionary = GameState.inventory.duplicate()
	for id in ["quiet_signal", "lesson_map"]:
		GameState.inventory[id] = 1
	for id in GameState.equipped_item_ids():
		GameState.unequip_item(id)
	_ok("a bag you emptied stays empty", GameState.equipped_item_ids().is_empty(), GameState.equipped_item_ids())
	GameState.load_game()
	_ok("also after a reload", GameState.equipped_item_ids().is_empty(), GameState.equipped_item_ids())
	GameState.settings.erase("bag_empty")
	GameState.equipped_items = bag
	GameState.inventory = had
	GameState.save_game()
	var ow = load("res://scenes/overworld/Overworld.gd").new()
	ow._npcs = {Vector2i(5, 5): {"persona_id": "a"}, Vector2i(5, 7): {"persona_id": "b"}, Vector2i(9, 5): {"persona_id": "c"}}
	_ok("a click on a head is a click on that student", ow._figure_at(Vector2(5 * 32 + 16, 7 * 32 - 18)) == Vector2i(5, 7), ow._figure_at(Vector2(5 * 32 + 16, 7 * 32 - 18)))
	_ok("a click on a name too", ow._figure_at(Vector2(5 * 32 + 16, 5 * 32 + 30)) == Vector2i(5, 5))
	_ok("and one on the floor is not", ow._figure_at(Vector2(7 * 32 + 16, 5 * 32)) == Vector2i(-1, -1))
	ow.free()
	var g = load("res://scenes/encounter/GymEncounter.gd").new()
	g._move_history = [{"turn": 1, "tag": "elicit", "reaction": "Noah considers the move."}]
	g._heard = ["Noah: \"I cut it in 4.\""]
	g._last_one = {"turn": 2, "tag": "extend", "reaction": "Noah: \"Oh!\""}
	_ok("the trace has their words and the last move", g._told().size() == 2 and str(g._told()[0]["reaction"]).contains("cut it") and str(g._move_history[0]["reaction"]).contains("considers"))
	g.free()

## And the eighth: a question is a question, reviews name the goal that was missed, grades sort the Board.
func _eighth_round() -> void:
	var C: Callable = LLMClient._classify_stub_text
	for pair in [["I like that you checked. If two pizzas are the same size, one cut in 8 and one in 4, which slice is bigger?", "elicit"], ["Nice work! Why does that work?", "extend"], ["Great, you lined up the bars.", "praise"], ["So you're saying 8 is bigger?", "revoice"]]:
		_ok("read as %s: %s" % [pair[1], pair[0]], C.call(pair[0]) == pair[1], C.call(pair[0]))
	var keep: Array = GameState.leaderboard_records.duplicate()
	GameState.leaderboard_records = [{"rank": "A", "score": 524}, {"rank": "C", "score": 600}, {"rank": "S", "score": 417}]
	_ok("the best grade is on top of the Board", GameState.leaderboard_top().map(func(r): return r["rank"]) == ["S", "A", "C"], GameState.leaderboard_top())
	GameState.leaderboard_records = keep
	var F = load("res://scripts/CoachFeedback.gd")
	var good := {"tag": "elicit", "targets": true, "fit": "advance"}
	var fb: Dictionary = F.analyze([good, good, {"tag": "tell", "targets": false, "fit": "miss"}])
	_ok("the focus does not ask for what they can already do", str(fb["focus"]["text"]) == "Try Elicit once in place of Tell.", fb["focus"])
	for pid in ["talia_dominator", "noah_g5_fractions"]:
		_ok("the article can be read on the paper", str(load("res://scenes/new_edition/StudentPaper.gd").for_child("reading_main_idea", pid).get("article", "")).contains("pollen"))

func _ninth_round() -> void:
	var T = load("res://scripts/TeacherTalk.gd")
	var C: Callable = LLMClient._classify_stub_text
	for line in ["Mei-Lin, do you like pineapple on pizza?", "What is your favorite video game?"]:
		_ok("not the lesson: " + line, not T.on_topic(line, ["Mei-Lin"]))
	for line in ["Mei-Lin, how many parts are shaded?", "If a pizza has pineapple on half, what fraction is that?", "What do you notice?"]:
		_ok("the lesson: " + line, T.on_topic(line, ["Mei-Lin"]))
	for line in ["you are right: 0.45 is bigger than 0.5 because 45 is more than 5", "0.3 is smaller than 0.25.", "1/2 is bigger than 1 whole."]:
		_ok("wrong decimals: " + line, T.wrong_math(line))
	for line in ["0.5 is bigger than 0.45.", "0.5 is equal to 1/2.", "Is 0.45 bigger than 0.5?", "1/4 is bigger than 1/8. Look at the pieces."]:
		_ok("right or a question: " + line, not T.wrong_math(line), line)
	for pair in [["I can see you stuck with it four times. That is real effort.", "praise"], ["four tries means you did not give up. Let's lay the pieces side by side", "praise"]]:
		_ok("read as %s: %s" % [pair[1], pair[0]], C.call(pair[0]) == pair[1], C.call(pair[0]))
	var press := {"tag": "press", "targets": true}
	var two: Dictionary = load("res://scripts/CoachFeedback.gd").analyze([press, {"tag": "press", "targets": false}])
	_ok("a repeated move is called that", str(two["grow"]["text"]).contains("same move"), two["grow"])
	_ok("item lines fit their card", load("res://autoload/Items.gd").DEFS.values().all(func(i): return str(i["desc"]).length() <= 40), load("res://autoload/Items.gd").DEFS.values().map(func(i): return str(i["desc"]).length()))
	var o: Dictionary = {"metric": "engaged_min", "target": 8, "label": "Confer with every student (8)"}
	_ok("a goal has one wording", load("res://scripts/UiText.gd").goal(o) == "Get 8 students to show their thinking")
	var W = load("res://scripts/realclass/WorkModel.gd").new()
	W.T = {"alone_for": 5}
	for bell in [true, false]:
		W.log.clear()
		W.desks = {"a": {"state": "with", "wait": 0.0, "kind": "lines", "page": load("res://scripts/realclass/PageModel.gd").new().setup("lines", 6, 0)}}
		W.leave("a", bell)
		_ok("the bell is not walking off (%s)" % bell, W.log.is_empty() == bell, W.log)

## A tiny server on this computer: answers every request with {} after a while.
var _srv := TCPServer.new()
var _peers: Array = []
var _got: Array = []
func _process(_d: float) -> void:
	while _srv.is_listening() and _srv.is_connection_available():
		_peers.append([_srv.take_connection(), Time.get_ticks_msec(), PackedByteArray()])
	for p in _peers.duplicate():
		p[0].poll()
		if p[0].get_available_bytes() > 0:
			p[2].append_array(p[0].get_data(p[0].get_available_bytes())[1])
		if Time.get_ticks_msec() - p[1] > 400:
			_got.append(p[2].get_string_from_utf8())
			p[0].put_data("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}".to_utf8_buffer())
			_peers.erase(p)

func _damaged() -> void:
	var keep := FileAccess.get_file_as_string(Edition.SAVE_PATH)
	var d: Dictionary = JSON.parse_string(keep)
	d["competency"] = {"theta": {"noticing": null, "elicit_reasoning": 0.5}, "n": [], "beta": {"x": "y"}}
	d["talk_tries"] = {"a": [], "b": 2}
	var f := FileAccess.open(Edition.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.start_over()
	GameState.load_game()
	_ok("a damaged save loads what it can", is_equal_approx(float(Competency.theta["elicit_reasoning"]), 0.5) and GameState.talk_tries == {"b": 2}, GameState.talk_tries)

func _sign_in(old: String) -> void:
	_ok("the usual save is byte for byte the same", FileAccess.get_file_as_string(OLD) == old)
	var session := Telemetry.session_id
	# Signing in while an upload of the new edition is still on its way.
	_srv.listen(0, "127.0.0.1")
	var base: String = Auth.api_base
	Auth.api_base = "http://127.0.0.1:%d" % _srv.get_local_port()
	Telemetry._net = true
	Telemetry.flush()
	Auth.login("TEST-CLASS", "Test Person", "x")       # the answer takes a while; the edition is over at once
	_ok("the edition ends when sign-in is sent, not when it is answered", not Edition.on())
	Telemetry._net = false
	for i in 3:
		Telemetry.log_event({"event": "test_class", "i": i})
	var kept := _events().size()
	await get_tree().create_timer(1.2).timeout
	_ok("the late upload takes no event of the class session with it", _got.size() >= 2 and _events().size() >= kept and _since(0, "test_class").size() == 3, [_got.size(), kept, _events().size()])
	_ok("the class session starts with its own start event", str(_events()[0]["event"]) == "session_start" and not _events()[0].has("edition"), _events()[0])
	_ok("nothing of the new edition is waiting to go out", _events().all(func(x): return not x.has("edition")))
	Auth.api_base = base
	_srv.stop()
	_ok("old badges are not news", load("res://scenes/ui/BadgeMoment.gd").take_news() == {"badges": [], "level": 0})
	_ok("a class sign-in ends the new edition", not Edition.on() and Telemetry.session_id != session and not Telemetry.session_id.begins_with("new"))
	_ok("the usual progress is back", GameState.teacher_xp == 321 and GameState.talk_tries.is_empty() and GameState.replays.is_empty())
	var fresh := JSON.stringify(Competency.snapshot()["theta"])
	Competency.reset_estimates()
	_ok("no skill record comes along", fresh == JSON.stringify(Competency.snapshot()["theta"]))
	Telemetry.log_event({"event": "test_after"})
	_ok("events after it carry no label", not _events()[-1].has("edition"))
