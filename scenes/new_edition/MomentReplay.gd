extends Control
## New edition: one moment of a finished talk, tried again. The child is put back where they were, you
## make one move, and the two results stand side by side. Recorded apart from the first try, and it
## never touches the score, the bond, the badges, the class time or the skill record.
signal closed
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const PathJudge = preload("res://scripts/PathJudge.gd")
const MoveLabel = preload("res://scripts/MoveLabel.gd")
const TeacherTalk = preload("res://scripts/TeacherTalk.gd")
const Tuning = preload("res://scripts/Tuning.gd")
const INK := Color("2b2136")
const MUTED := Color("6e5a55")

var talk: Node
var first: Dictionary
var again: Dictionary = {}
var tried := 0
var busy := false
var _p: Panel
var _pick: Control
var _shown: Control
var _line: LineEdit

func open(t: Node, turn: Dictionary) -> void:
	name = "MomentReplay"
	talk = t
	first = turn
	size = Vector2(2960, 1740)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.08, 0.6)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_p = UiKit.panel("paper")
	_p.position = Vector2(1070, 640)
	_p.size = Vector2(820, 460)
	add_child(_p)
	_ask()

func _exit_tree() -> void:
	if LLMClient.reply_ready.is_connected(_on_reply):
		LLMClient.reply_ready.disconnect(_on_reply)

func _text(into: Control, t: String, at: Vector2, w: float, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.position = at
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", UiText.fs(fs))
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("line_spacing", -2)
	into.add_child(l)
	return l

func _button(into: Control, t: String, r: Rect2, primary := false) -> Button:
	var b := Button.new()
	b.text = t
	if primary:
		UiKit.style_primary(b, UiText.fs(14))
	else:
		UiKit.style_button(b, UiText.fs(14))
	b.position = r.position
	into.add_child(b)
	b.size = r.size
	return b

func _page() -> Control:
	var c := Control.new()
	c.size = _p.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p.add_child(c)
	return c

# --- choosing ----------------------------------------------------------------------------------

func _ask() -> void:
	if _shown != null:
		_shown.queue_free()
		_shown = null
	_pick = _page()
	var child: String = talk.enc.display_name
	_text(_pick, tr("Turn %d again") % talk.shown(first["n"]), Vector2(24, 18), 500, 18, INK)
	var line := str((first["before"] as Dictionary)["line"])
	_text(_pick, tr("%s had just said: %s") % [child, line.trim_prefix(child + ": ")], Vector2(24, 54), 772, 14, INK)
	_text(_pick, tr("The first time you chose %s. What would you do now? The pause is already counted for you.") % tr(str(first["tag"]).capitalize()), Vector2(24, 116), 772, 14, MUTED)
	var moves: Array = talk.enc.MOVES
	for i in moves.size():
		var b := _button(_pick, str(moves[i][0]), Rect2(24 + (i % 4) * 194, 170 + (i / 4) * 70, 186, 62))
		b.tooltip_text = str(talk.enc.MOVE_HELP[moves[i][1]])
		b.pressed.connect(choose.bind(str(moves[i][1]), ""))
		if i == 0:
			b.grab_focus()
	_line = LineEdit.new()
	_line.keep_editing_on_text_submit = true
	_line.placeholder_text = "Or type what you'd say now..."
	_line.add_theme_font_size_override("font_size", UiText.fs(14))
	_line.position = Vector2(24, 312)
	_pick.add_child(_line)
	_line.size = Vector2(570, 62)
	_line.text_submitted.connect(func(_t): _say())
	_button(_pick, "Say", Rect2(606, 312, 186, 62)).pressed.connect(_say)
	_button(_pick, "Back to the turns", Rect2(24, 384, 220, 62)).pressed.connect(func(): closed.emit())

func _say() -> void:
	var t := _line.text.strip_edges()
	if TeacherTalk.hurts(t) or TeacherTalk.wrong_math(t):
		_line.text = ""
		_line.placeholder_text = "That would hurt them. Say it another way." if TeacherTalk.hurts(t) else "Check the math in that before you say it to them."
		Sfx.play("bump", -6.0)
		return
	if t != "":
		choose("", t)

func choose(tag: String, text: String) -> void:
	if busy:
		return
	busy = true
	for b in _pick.find_children("*", "Button", true, false):
		b.disabled = true
	var was: Dictionary = first["before"]
	var enc: Control = talk.enc
	var said: String = text if text != "" else tr(str(enc._move_gloss(tag)))
	if tag == "praise":
		said = tr("You walked me through how you got that. That's what I want to see.") if bool(was["specific"]) else tr("Good job!")
	again = {"said": said, "via": "typed" if text != "" else "menu"}
	if tag == "connect":            # judged here, as in the talk itself; there is nothing to ask the AI
		_on_reply.call_deferred({"judge": {"move_tags": ["connect"]}, "student_utterance": {"text": enc.connect_line if enc.connect_line != "" else tr("Oh... when you put it in my world, it actually makes sense.")}})
		return
	var move := {"input_mode": "free_text", "text": text} if text != "" else {"input_mode": "menu", "menu_tag": tag}
	move["wait_time_ms"] = maxi(3000, GameState.wait_threshold_ms())
	move["raw_wait_time_ms"] = move["wait_time_ms"]
	LLMClient.reply_ready.connect(_on_reply, CONNECT_ONE_SHOT)
	LLMClient.send_move({
		"scenario_id": str(Game.current_scenario_id), "scenario_context": enc._scenario_context, "target_behavior": "elicit_student_thinking",
		"active_persona_id": enc.persona_id, "role_id": enc.role_id,
		"runtime_state": {"understanding": was["understanding"], "engagement": float(was["engagement"]) / 100.0, "trust_in_teacher": float(was["rapport"]) / 100.0,
			"misconception_resolved": false, "turns_elapsed": int(was["turns"]) + 1},
		"teacher_move": move, "win_moves": enc.win_moves, "dialogue_tail": (was["tail"] as Array) + [{"speaker": "teacher", "text": said}],
		"move_history": was["moves"], "model_profile": "openrouter_gemini", "replay": true})

# --- judging, with the child as they were --------------------------------------------------------

func judge(tag: String) -> Dictionary:
	var was: Dictionary = first["before"]
	if tag == "praise" and not bool(was["specific"]):
		return {"fit": "miss", "credit": 0.0, "note": "the praise named nothing they did"}
	if tag == "":
		return {"fit": "", "credit": 0.0, "note": ""}
	var pj: RefCounted = PathJudge.for_persona(talk.enc._persona_data, talk.enc.win_moves)
	pj.strict = true
	pj.progress = (was["progress"] as Dictionary).duplicate()
	pj._last_tag = was["last_tag"]
	pj._streak = was["streak"]
	pj._landed = was["landed"]
	return pj.evaluate(tag, true, false)

func _on_reply(resp: Dictionary) -> void:
	busy = false
	tried += 1
	var tags: Array = (resp.get("judge", {}) as Dictionary).get("move_tags", [])
	var tag := str(tags[0]) if not tags.is_empty() else ""
	var fit := judge(tag)
	var how := MoveLabel.certainty(again["said"] if again["via"] == "typed" else "", tag, tags)
	again.merge({"tag": tag, "reply": str((resp.get("student_utterance", {}) as Dictionary).get("text", "")), "fit": str(fit["fit"]), "spent": bool(fit.get("spent", false)),
		"note": str(fit["note"]), "credit": float(fit["credit"]), "sure": how["sure"], "also": how["also"]}, true)
	var rec := {"scenario_id": str(Game.current_scenario_id), "persona_id": talk.enc.persona_id, "talk_try": talk.tries, "turn": int(first["n"]), "replay_try": tried,
		"first": _short(first), "again": _short(again)}
	GameState.replays.append(rec.merged({"unix": Time.get_unix_time_from_system()}))
	while GameState.replays.size() > 60:
		GameState.replays.pop_front()
	GameState.save_game()
	Telemetry.log_event(rec.merged({"event": "moment_replay"}))
	_compare()

static func _short(t: Dictionary) -> Dictionary:
	return {"move": t["tag"], "input": t["via"], "label_sure": t["sure"], "fit": t["fit"], "credit": t["credit"], "spent": t["spent"]}

## One sentence on the difference; it claims no more than the two results show.
func difference() -> String:
	var a := float(first["credit"])
	var b := float(again["credit"])
	if str(first["tag"]) == str(again["tag"]) and is_equal_approx(a, b):
		return tr("The same move, and the same result.")
	if is_equal_approx(a, b):
		return tr("A different move, and their thinking moved just as far.") if a > 0.0 else tr("Neither move got their thinking going at this moment.")
	return tr("This time their thinking moved further.") if b > a else tr("The first time their thinking moved further.")

func _compare() -> void:
	_pick.queue_free()
	_shown = _page()
	_text(_shown, tr("Turn %d, both tries") % talk.shown(first["n"]), Vector2(24, 18), 600, 18, INK)
	_column(24, tr("First try"), first)
	_column(418, tr("This try"), again)
	_text(_shown, difference(), Vector2(24, 336), 772, 14, Color("1f6157"))
	var b := _button(_shown, "Try this moment once more", Rect2(24, 384, 300, 62))
	b.pressed.connect(_ask)
	var back := _button(_shown, "Back to the turns", Rect2(576, 384, 220, 62), true)
	back.pressed.connect(func(): closed.emit())
	back.grab_focus()

func _column(x: float, head: String, t: Dictionary) -> void:
	var sc := ScrollContainer.new()
	sc.position = Vector2(x, 56)
	sc.size = Vector2(378, 270)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shown.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	var w := 364.0
	var review: Control = get_parent()
	_text(v, head, Vector2.ZERO, w, 12, MUTED)
	_text(v, (tr(str(t["tag"]).capitalize()) if str(t["tag"]) != "" else tr("No clear move")) + ("" if t["sure"] else "  " + tr("(not sure)")), Vector2.ZERO, w, 18, Color("1f6157"))
	_text(v, tr("You: %s") % str(t["said"]), Vector2.ZERO, w, 14, INK)
	if str(t["reply"]) != "":
		_text(v, "%s: %s" % [talk.enc.display_name, str(t["reply"]).trim_prefix(talk.enc.display_name + ": ")], Vector2.ZERO, w, 14, INK)
	_text(v, review.verdict(t), Vector2.ZERO, w, 14, MUTED)
	_text(v, tr("Understanding: +%d") % int(round(float(t["credit"]) * 100.0)), Vector2.ZERO, w, 14, INK)

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and not busy:
		closed.emit()
		get_viewport().set_input_as_handled()
