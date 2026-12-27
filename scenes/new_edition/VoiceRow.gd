extends Node
## New edition: the row you type or speak in. A push-to-talk button, a line that always says what the
## microphone is doing, the words the browser heard shown in full, and the question asked once before
## the microphone is first used.
const VoiceTurn = preload("res://scenes/new_edition/VoiceTurn.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const Hands = preload("res://scripts/Hands.gd")
const TAP_MS := 350              # shorter than this is a tap: the mic stays on until the next tap
const DOT := {"asking": Color("f5cf6b"), "listening": Color("ff6b57"), "working": Color("f5cf6b"), "heard": Color("7fd08a")}

var enc: Control
var ear: Node                    # VoiceTurn
var _btn: Button
var _row: Control
var _says: Label
var _full: Label
var _dot: Panel
var _off: Button
var _card: Control
var _down := 0
var _heard := ""                 # what the browser wrote for the turn being prepared
var _taken := ""
var _held_at := 0

func build(e: Control) -> void:
	name = "VoiceRow"
	enc = e
	ear = VoiceTurn.new()
	add_child(ear)
	ear.changed.connect(_show)
	ear.heard.connect(_write)
	enc._text_input.size.x = 440
	_btn = enc._mic_btn
	Hands.unlogged(_btn)
	for c in _btn.pressed.get_connections():
		_btn.pressed.disconnect(c["callable"])
	_btn.disabled = false
	_btn.tooltip_text = ""
	UiKit.style_button(_btn, UiText.fs(14))
	_btn.position.x = 464
	_btn.size = Vector2(206, 62)
	_btn.button_down.connect(_press)
	_btn.button_up.connect(_let_go)
	enc._text_input.text_changed.connect(func(_t): _preview())
	_row = Control.new()
	_row.name = "VoiceState"
	_row.position = Vector2(16, 390)
	_row.size = Vector2(760, 62)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.visible = false
	enc._layer.add_child(_row)
	var back := UiKit.panel("plate")
	back.size = _row.size
	_row.add_child(back)
	_dot = Panel.new()
	_dot.position = Vector2(12, 10)
	_dot.size = Vector2(12, 12)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_dot)
	_says = _label(Vector2(32, 5), Vector2(610, 20), 12, Color("f2eedd"))
	_full = _label(Vector2(32, 21), Vector2(714, 41), 12, Color("ffe9a8"))
	_full.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_full.clip_text = true
	_full.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_full.add_theme_constant_override("line_spacing", -4)
	_off = Hands.unlogged(Button.new())
	_off.text = "Stop using the mic"
	UiKit.style_board_button(_off, UiText.fs(12), 2)
	_off.position = Vector2(596, 2)
	_off.pressed.connect(func():
		ear.cancel()
		GameState.set_setting(VoiceTurn.CONSENT, false)
		_show("off"))
	_row.add_child(_off)
	_off.size = Vector2(160, 58)
	_show("off")

func _label(at: Vector2, sz: Vector2, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", UiText.fs(fs))
	l.add_theme_color_override("font_color", c)
	_row.add_child(l)
	l.size = sz
	return l

func asking() -> bool:
	return _card != null

func _process(_d: float) -> void:
	if enc == null:
		return
	_row.visible = _btn.visible and not enc._resolved
	# Speaking, and reading the question, are not silence: the wait clock stands still.
	var now := Time.get_ticks_msec()
	if asking() or ear.state in ["asking", "listening", "working"]:
		if _held_at > 0 and not enc._busy and enc._ready_at_ms > 0:
			enc._ready_at_ms = mini(now, enc._ready_at_ms + now - _held_at)
		_held_at = now
	else:
		_held_at = 0
	if not _btn.visible and ear.state in ["asking", "listening", "working"]:
		ear.cancel()

func _press() -> void:
	if enc._busy or enc._resolved or asking():
		return
	if ear.listening():              # the second tap; before the browser has said yes it calls the whole thing off
		_down = 0
		if ear.state == "asking":
			ear.cancel()
		else:
			ear.stop()
		return
	if not ear.supported():
		ear._to("unsupported")
		return
	if not VoiceTurn.agreed():
		_down = 0
		_ask()
		return
	_down = Time.get_ticks_msec()
	ear.start()

func _let_go() -> void:
	if _down > 0 and Time.get_ticks_msec() - _down >= TAP_MS and not ear.undecided():
		if ear.state == "asking":    # already allowed, but let go before the mic was on
			ear.cancel()
		else:
			ear.stop()
	# Undecided: you let go to answer the browser's question, and the mic stays on after a yes, until Stop.
	_down = 0

func _write(text: String) -> void:
	var was: String = enc._text_input.text.strip_edges()
	enc._text_input.text = (was + " " + text) if was != "" else text
	enc._text_input.caret_column = enc._text_input.text.length()
	enc._text_input.grab_focus()
	_heard = (_heard + " " + text).strip_edges()
	_preview()

## A long turn does not fit the box, so all of it is shown above.
func _preview() -> void:
	var t: String = enc._text_input.text
	_full.text = t if _heard != "" else ""
	if t == "":                 # sent, or wiped: remembered until something new is written
		if _heard != "":
			_taken = _heard
		_heard = ""
	elif _heard == "":
		_taken = ""

## How the turn that was just sent came about: {via: menu|typed|voice, edited}.
func take(said: String) -> Dictionary:
	var out := {"via": "menu", "edited": false}
	if said == "":              # a move from the menu; words still waiting in the box stay as they are
		return out
	if _heard == "":
		_heard = _taken
	_taken = ""
	if said != "":
		out = {"via": "voice", "edited": said.strip_edges() != _heard} if _heard != "" else {"via": "typed", "edited": false}
		_full.text = ""
		if ear.state == "heard":
			ear.cancel()
	_heard = ""
	return out

func _show(state: String) -> void:
	_btn.text = {"listening": "Stop", "asking": "Stop", "working": "One moment..."}.get(state, "Hold to talk")
	_btn.disabled = state == "working"
	_says.text = VoiceTurn.words(state)
	var s := StyleBoxFlat.new()
	s.bg_color = DOT.get(state, Color("7f8a9c"))
	s.border_color = Color("221a2c")
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	_dot.add_theme_stylebox_override("panel", s)
	_off.visible = VoiceTurn.agreed() and state != "heard"     # the words you said need that room

func close() -> void:
	ear.cancel()
	if _card != null:
		_card.queue_free()
		_card = null

func _ask() -> void:
	_card = ColorRect.new()
	_card.name = "MicQuestion"
	(_card as ColorRect).color = Color(0.03, 0.04, 0.08, 0.6)
	_card.position = Vector2(-1000, -600)
	_card.size = Vector2(2960, 1740)
	_card.z_index = 50
	enc._layer.add_child(_card)
	var p := UiKit.panel("paper")
	p.position = Vector2(1180, 690)
	p.size = Vector2(600, 350)
	_card.add_child(p)
	var box := VBoxContainer.new()
	box.position = Vector2(28, 24)
	box.custom_minimum_size = Vector2(544, 0)
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	for t in [["Before you use the mic", 17], ["Your browser turns your speech into text. To do that, some browsers, Chrome for one, send the sound to the company that makes them.", 14],
			["This game never gets the sound and keeps none of it. It only gets the words. You can change them before you send them.", 14],
			["Don't say the name of a real student. You can type instead at any time, and stop using the mic whenever you like.", 14]]:
		var l := Label.new()
		l.text = t[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 544
		l.add_theme_font_size_override("font_size", UiText.fs(t[1]))
		l.add_theme_color_override("font_color", Color("2b2136"))
		box.add_child(l)
	var no := _card_button(p, "Keep typing", 28, false)
	no.pressed.connect(_answer.bind(false))
	var yes := _card_button(p, "OK, use the mic", 312, true)
	yes.pressed.connect(_answer.bind(true))
	no.grab_focus()

func _card_button(p: Control, text: String, x: float, primary: bool) -> Button:
	var b: Button = Hands.unlogged(Button.new())
	b.text = text
	if primary:
		UiKit.style_primary(b, UiText.fs(14))
	else:
		UiKit.style_button(b, UiText.fs(14))
	b.position = Vector2(x, 264)
	p.add_child(b)
	b.size = Vector2(260, 62)
	return b

func _answer(yes: bool) -> void:
	_card.queue_free()
	_card = null
	GameState.set_setting(VoiceTurn.CONSENT, yes)
	Telemetry.log_event({"event": "mic_question", "scenario_id": str(Game.current_scenario_id), "agreed": yes})
	_show("off")
	if yes:
		_btn.grab_focus()
	else:
		enc._text_input.grab_focus()
