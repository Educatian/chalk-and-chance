extends CanvasLayer
const UiText = preload("res://scripts/UiText.gd")
## Coach Vee's between-round coaching screen. Shows one move that worked, one missed
## opportunity with the better move + a sentence starter, any repeated anti-pattern,
## whether last round's focus was met, and a single focus for an immediate re-rehearsal.
##
##   CoachCard.open(parent, moves, scenario_id, on_rehearse, on_continue)

const CoachFeedback = preload("res://scripts/CoachFeedback.gd")
const ModeReview = preload("res://scripts/ModeReview.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const HubUi = preload("res://scenes/ui/HubUi.gd")
const PIXEL_FONT := "res://ui/fonts/Galmuri11-Bold.ttf"
const VP := Vector2(960, 540)

var _root: Control
var _sections: Array[Control] = []
var _room := ""           # the goal of the room that was missed, so good talks do not hide it
var _group_moves := 0     # table check-ins this period: they are not in the move list, so say so

static func open(parent: Node, moves: Array, scenario_id: String, on_rehearse: Callable, on_continue: Callable, group_moves := 0, room := "") -> CanvasLayer:
	var card = load("res://scenes/ui/CoachCard.gd").new()
	card.layer = 80
	card.name = "CoachCard"
	parent.add_child(card)
	card._group_moves = group_moves
	card._room = room
	card._build(moves, scenario_id, on_rehearse, on_continue)
	return card

## Toast at the top of a rehearsal reminding the player of the focus Coach Vee set.
static func show_focus_banner(parent: Node, scenario_id: String) -> void:
	var focus: Dictionary = GameState.coach_focus.get(scenario_id, {})
	if focus.is_empty() or parent == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 70
	parent.add_child(layer)
	var box := Panel.new()
	box.size = Vector2(520, 40)
	box.position = Vector2((parent.get_viewport().get_visible_rect().size.x - 520) * 0.5, -48)
	box.add_theme_stylebox_override("panel", UiKit.board())
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	var l := Label.new()
	l.text = "COACH VEE'S FOCUS  ·  " + str(focus.get("text", ""))
	l.size = Vector2(520, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UiText.fs(13))
	l.add_theme_color_override("font_color", Color(0.70, 1.0, 0.94))
	box.add_child(l)
	var t := layer.create_tween()
	t.tween_interval(0.6)
	t.tween_property(box, "position:y", 10.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func(): Sfx.play("open", -6.0))
	t.tween_interval(4.0)
	t.tween_property(box, "modulate:a", 0.0, 0.6)
	t.tween_callback(layer.queue_free)

func _build(moves: Array, scenario_id: String, on_rehearse: Callable, on_continue: Callable) -> void:
	var fb := CoachFeedback.analyze(moves)
	var prev_focus: Dictionary = GameState.coach_focus.get(scenario_id, {})
	var prev := CoachFeedback.focus_met(prev_focus, moves)
	if not prev.is_empty():
		Telemetry.log_event({"event": "coach_focus_result", "scenario_id": scenario_id,
			"focus_tag": str(prev_focus.get("tag", "")), "met": bool(prev["met"]), "got": int(prev["got"]), "need": int(prev["need"])})

	_root = Control.new()
	_root.set_meta("card", true)
	_root.size = VP
	_root.position.x = maxf(0.0, (get_viewport().get_visible_rect().size.x - VP.x) * 0.5)   # centred on a wide phone
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.06, 0.12, 0.66)
	dim.position = Vector2(-700, -500)   # past the page edge: a wide phone shows more than 960
	dim.size = Vector2(2400, 1600)
	_root.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(36, 26)
	panel.size = Vector2(888, 488)
	panel.add_theme_stylebox_override("panel", UiKit.paper())
	_root.add_child(panel)

	var ratio := 0.0
	var hits := 0
	for m in moves:
		if typeof(m) == TYPE_DICTIONARY and bool(m.get("targets", false)):
			hits += 1
	if moves.size() > 0:
		ratio = float(hits) / float(moves.size())
	var mood := "proud" if ratio >= 0.6 else ("warm" if ratio >= 0.35 else "thinking")
	var portrait := TextureRect.new()
	portrait.texture = _tex("res://assets/portraits/coach_vee_%s.png" % mood, "res://assets/portraits/coach_vee_neutral.png")
	Crisp.on(portrait)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.position = Vector2(44, 34)
	portrait.size = Vector2(176, 187)
	_root.add_child(portrait)

	var title := _label("COACHING", Vector2(230, 50), Vector2(400, 24), 16, Color(0.98, 0.95, 0.86))
	title.add_theme_font_override("font", load(PIXEL_FONT))
	_root.add_child(title)
	_root.add_child(_label(tr("Coach Vee") + "  ·  " + tr(str(fb.get("summary", "no one-on-one talk recorded" if _group_moves > 0 else "no moves recorded"))), Vector2(230, 80), Vector2(660, 20), 13, Color(0.62, 0.88, 0.95)))

	var y := 108.0
	if not prev.is_empty():
		var ok := bool(prev["met"])
		var line := "Last focus: %s   %s  (%d/%d)" % [str(prev["text"]), "MET" if ok else "NOT YET", int(prev["got"]), int(prev["need"])]
		var pl := _label(line, Vector2(230, y), Vector2(660, 20), 13, Color(0.45, 0.95, 0.60) if ok else Color(0.98, 0.70, 0.45))
		_root.add_child(pl)
		_sections.append(pl)
		y += 26.0
		if ok:
			GameState.coach_focus.erase(scenario_id)

	if fb.is_empty():
		var none := _para("You worked with the tables this period. You didn't sit down with one student, so there is no one-on-one talk to look back on."
			if _group_moves > 0 else "You didn't make any moves this round. Next time, try one that asks a student how they're thinking.", Vector2(230, y), 660.0, 14, Color(0.9, 0.9, 0.9))
		_root.add_child(none)
		_sections.append(none)
		y += maxf(48.0, none.get_content_height() + 10.0)
		# Something to do with that: one good first move and how to say it.
		_sections.append(_section(Vector2(230, y), "A GOOD FIRST MOVE", "Elicit  ·  ask how they got it",
			tr("Ask one student how they got their answer, then wait. You learn what they think before you decide what to teach."),
			"How did you get that?", Color(0.98, 0.82, 0.30)))
		y += 118.0
	else:
		var glow: Dictionary = fb.get("glow", {})
		if not glow.is_empty():
			_sections.append(_section(Vector2(230, y), "WHAT WORKED", "%s  ·  %s" % [glow["when"], glow["label"]], str(glow["text"]), "", Color(0.45, 0.95, 0.60)))
			y += 86.0
		var grow: Dictionary = fb.get("grow", {})
		if not grow.is_empty():
			var head := tr("%s  ·  %s  ->  try %s") % [tr(str(grow["when"])), tr(str(grow["label"])), tr(str(grow.get("better_label", "")))]
			if str(grow.get("better", "")) == str(grow.get("tag", "-")):      # "Wait -> try Wait" says nothing
				head = "%s  ·  %s  ->  the same move, a little longer" % [grow["when"], grow["label"]] if str(grow["tag"]) == "wait" else "%s  ·  %s  ->  the same move, another way" % [grow["when"], grow["label"]]
			var body := tr(str(grow["text"]))
			var note := str(grow.get("note", ""))
			for k in ModeReview.PLAIN:                  # the record's wording, in plain words
				if note.begins_with(k):
					note = ModeReview.PLAIN[k]
			if note != "":
				body += " (" + tr(note) + ")"
			_sections.append(_section(Vector2(230, y), "TRY INSTEAD", head, body, str(grow.get("starter", "")), Color(0.98, 0.82, 0.30)))
			y += 118.0
		var ways: Array = fb.get("ways", [])
		if not ways.is_empty():
			var wl := _para(tr("OTHER WAYS IN") + "\n" + "\n".join(ways.map(func(w): return tr(str(w)))), Vector2(230, y), 660.0, 13, Color(0.62, 0.88, 0.95))
			_root.add_child(wl)
			_sections.append(wl)
			y += maxf(22.0 + 20.0 * ways.size(), wl.get_content_height() + 10.0)      # a long line wraps
		var pattern := str(fb.get("pattern", ""))
		if pattern != "":
			var pat := _para(pattern, Vector2(230, y), 660.0, 13, Color(0.98, 0.62, 0.45))
			_root.add_child(pat)
			_sections.append(pat)
			y += maxf(44.0, pat.get_content_height() + 6.0)

	if _room != "":
		var rm := _para(tr("THE ROOM") + "\n" + tr(_room), Vector2(230, y), 660.0, 13, Color(0.98, 0.62, 0.45))
		_root.add_child(rm)
		_sections.append(rm)
		y += maxf(44.0, rm.get_content_height() + 6.0)

	# The card is as tall as what it has to say: focus and buttons follow the content
	# (never above the portrait), then the whole card is centred on screen.
	y = maxf(y, 220.0)
	var focus: Dictionary = fb.get("focus", {}) if _room == "" else {}      # a missed goal of the room goes first: one thing to work on, not two
	var focus_box := Panel.new()
	focus_box.position = Vector2(56, y + 6)
	focus_box.size = Vector2(848, 40)
	focus_box.add_theme_stylebox_override("panel", UiKit.speech())
	_root.add_child(focus_box)
	var talks := moves.any(func(m): return m.has("student") and m.has("wait_ok"))      # after a room period: this is about the talks
	var ftext := tr("IN YOUR NEXT TALKS:  " if talks and _room == "" else "NEXT ROUND FOCUS:  ") + tr(focus_line(fb) if _room == "" else "The room first. The talks come after that.")
	var fl := _label(ftext, Vector2(70, y + 16), Vector2(820, 22), 14, Color(0.70, 1.0, 0.94))
	_root.add_child(fl)
	_sections.append(focus_box)
	_sections.append(fl)

	var rehearse := Button.new()
	rehearse.text = "Try again with this focus"
	rehearse.position = Vector2(56, y + 58)
	rehearse.size = Vector2(420, HubUi.TAP)
	rehearse.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(rehearse, true)
	rehearse.pressed.connect(func():
		if not focus.is_empty():
			GameState.coach_focus[scenario_id] = focus
			GameState.save_game()
		elif _room != "" and GameState.coach_focus.erase(scenario_id):
			GameState.save_game()
		Telemetry.log_event({"event": "coach_rehearse", "scenario_id": scenario_id, "focus_tag": str(focus.get("tag", ""))})
		queue_free()
		on_rehearse.call())
	_root.add_child(rehearse)
	var cont := Button.new()
	cont.text = "Continue"
	cont.position = Vector2(488, y + 58)
	cont.size = Vector2(416, HubUi.TAP)
	cont.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(cont, false)
	cont.pressed.connect(func():
		GameState.save_game()
		queue_free()
		on_continue.call())
	_root.add_child(cont)
	panel.size.y = y + 58 + HubUi.TAP + 18 - panel.position.y
	var dy := floorf((VP.y - panel.size.y) * 0.5) - panel.position.y
	if panel.size.y > VP.y - 12.0:      # every section at once: ease the whole card down to fit
		_root.pivot_offset = VP * 0.5
		_root.scale = Vector2.ONE * ((VP.y - 12.0) / panel.size.y)
	for c in _root.get_children():
		if c != dim:
			c.position.y += dy
	rehearse.grab_focus()
	Telemetry.log_event({"event": "coach_card", "scenario_id": scenario_id,
		"grow_tag": str(fb.get("grow", {}).get("tag", "")), "focus_tag": str(focus.get("tag", "")),
		"pattern": str(fb.get("pattern", "")) != ""})
	_reveal()

## The focus line. "Do what worked again" only makes sense when something did work.
static func focus_line(fb: Dictionary) -> String:
	var focus: Dictionary = fb.get("focus", {})
	if not focus.is_empty():
		return str(focus.get("text", ""))
	if (fb.get("glow", {}) as Dictionary).is_empty():
		return "Ask one student how they got their answer, then wait."
	if str(fb.get("summary", "")).contains("every one was") and load("res://scripts/Edition.gd").on():
		return "Use a second kind of move next time, right after the first one lands."
	return "Do what worked again, on purpose."

## Sections slide in one after another so the feedback reads like a conversation.
func _reveal() -> void:
	Sfx.play("open")
	if bool(GameState.get_setting("reduced_motion", false)):
		return
	for s in _sections:
		s.modulate.a = 0.0
	var t := create_tween()
	for s in _sections:
		var y0: float = s.position.y
		s.position.y += 10
		t.tween_callback(func(): Sfx.play("tick", -6.0))
		t.tween_property(s, "modulate:a", 1.0, 0.18)
		t.parallel().tween_property(s, "position:y", y0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.12)

func _section(pos: Vector2, kicker: String, head: String, body: String, starter: String, accent: Color) -> Control:
	var box := Control.new()
	box.position = pos
	box.size = Vector2(660, 110)
	_root.add_child(box)
	var bar := ColorRect.new()
	bar.color = accent
	bar.position = Vector2(0, 2)
	bar.size = Vector2(3, 80 if starter == "" else 108)
	box.add_child(bar)
	box.add_child(_label(kicker, Vector2(12, 0), Vector2(640, 16), 11, accent))
	box.add_child(_label(head, Vector2(12, 18), Vector2(640, 20), 14, Color(0.97, 0.96, 0.92)))
	var b := _para(body, Vector2(12, 40), 640.0, 13, Color(0.82, 0.86, 0.94))
	box.add_child(b)
	if starter != "":
		var q := Panel.new()
		q.position = Vector2(12, 82)
		q.size = Vector2(640, 26)
		q.add_theme_stylebox_override("panel", HubUi.plate_style(Color("fbe9b6"), Color("d3a54a")))
		box.add_child(q)
		var ql := _label(tr("Try saying:  ") + tr(starter), Vector2(22, 86), Vector2(620, 20), 13, Color(1.0, 0.92, 0.70))
		box.add_child(ql)
	return box

## The page shows a drawn arrow; the text keeps the typed one, which is what the Korean is keyed by.
func _arrows(t: String) -> String:
	return tr(t).replace("->", "→") if t.contains("->") else t

## Wrapping paragraph (RichTextLabel wraps reliably without a container).
func _para(text: String, pos: Vector2, width: float, fs: int, color: Color) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = false
	rt.text = _arrows(text)
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.position = pos
	rt.size = Vector2(width, 20)
	rt.custom_minimum_size = Vector2(width, 0)
	rt.add_theme_font_size_override("normal_font_size", UiText.fs(fs))
	rt.add_theme_color_override("default_color", HubUi.ink_for(color))
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rt

func _label(text: String, pos: Vector2, size: Vector2, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = _arrows(text)
	l.position = pos
	l.size = size
	l.clip_text = true
	l.add_theme_font_size_override("font_size", UiText.fs(fs))
	l.add_theme_color_override("font_color", HubUi.ink_for(color))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _tex(path: String, fallback: String) -> Texture2D:
	var Art = load("res://scripts/Art.gd")   # v2 portrait first
	var t: Texture2D = Art.tex(path)
	return t if t != null else Art.tex(fallback)
