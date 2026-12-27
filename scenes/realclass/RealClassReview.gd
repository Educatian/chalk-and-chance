extends Control
## How the period went, in plain words: what the student was showing, what you tried, when it came
## back and why that makes sense. No grade, no count to beat, no advice about a right answer.
signal again
signal closed
const Lines = preload("res://scripts/realclass/Lines.gd")
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const HOLD := 2.2                      # and only once the tapping has stopped for a moment
const QUIET := 0.9
const INK := Color("221a2c")
const NOISE := Color("a072b5")
const DID := Color("2b8288")

var model: RefCounted
var _quiz: RefCounted                   # the question nobody answered, when the class got that far
var _page: Control
var _held: Array = []
var _opens := HOLD

func build(m: RefCounted, quiz: RefCounted = null) -> void:
	model = m
	_quiz = quiz
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.12, 0.66)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var page := Control.new()
	page.size = UiText.DESIGN
	page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)
	_page = page
	UiText.keep_centered(page)
	var card := UiKit.panel("paper")
	card.position = Vector2(100, 14)
	card.size = Vector2(760, 512)
	page.add_child(card)
	_text(page, Lines.say("sum_head"), Rect2(134, 32, 690, 26), 18, INK).add_theme_font_override("font", UiKit.pixel_font())
	_text(page, Lines.say("sum_showing"), Rect2(134, 66, 690, 20), 13, Color("9b3540"))
	_text(page, Lines.say("show_" + str(m.cause)), Rect2(134, 86, 690, 44), 14, INK)
	var line := Control.new()
	line.position = Vector2(134, 146)
	line.size = Vector2(690, 44)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.draw.connect(_draw_line.bind(line))
	page.add_child(line)
	if m.agreed.is_empty():
		_text(page, Lines.say("sum_you"), Rect2(134, 190, 690, 20), 13, Color("9b3540"))
	var sc := ScrollContainer.new()
	var up := 0.0 if m.agreed.is_empty() else 16.0
	sc.position = Vector2(134, 212 - up)
	sc.size = Vector2(700, 222 + up)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(sc)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 3)
	sc.add_child(box)
	if not m.agreed.is_empty():
		_text(box, Lines.say("sum_open"), Rect2(0, 0, 670, 0), 13, Color("9b3540"))
		var began: bool = m.log.any(func(e): return e["what"] == "start")
		for k in m.agreed:
			_text(box, Lines.say("o_door_late" if k == "door" and began else "o_" + k), Rect2(0, 0, 670, 0), 14, INK)
		_text(box, Lines.say("sum_you"), Rect2(0, 0, 670, 0), 13, Color("9b3540"))
	for r in rows():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		box.add_child(h)
		var mark := Control.new()                     # the same marks as on the strip above
		mark.custom_minimum_size = Vector2(14, 20)
		mark.draw.connect(func():
			if r["noise"]:
				mark.draw_rect(Rect2(1, 6, 11, 11), NOISE)
			else:
				mark.draw_colored_polygon(PackedVector2Array([Vector2(1, 16), Vector2(12, 16), Vector2(6.5, 7)]), DID))
		h.add_child(mark)
		_text(h, "%d:%02d" % [int(r["t"]) / 60, int(r["t"]) % 60], Rect2(0, 0, 44, 0), 14, Color("6a5a4a"))
		_text(h, r["text"], Rect2(0, 0, 584, 0), 14, Color("54326b") if r["noise"] else INK)
	if m.promised:
		_text(box, Lines.say("promise"), Rect2(0, 0, 670, 0), 14, DID)
	_buttons([["again", 134.0, false, again.emit], ["done", 596.0, true, closed.emit] if quiz == null else ["start", 596.0, true, _second.call_deferred]])

func _buttons(what: Array) -> void:
	for d in what:
		var b := Hands.unlogged(Button.new())
		b.text = Lines.say(d[0])
		b.name = str(d[0]).capitalize()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if d[2]:
			UiKit.style_primary(b, UiText.fs(14))
		else:
			UiKit.style_button(b, UiText.fs(14))
		b.pressed.connect(d[3])
		_page.add_child(b)
		b.position = Vector2(d[1], 446)
		b.size = Vector2(228, 62)
		b.disabled = true                               # a last tap on the board must not skip this page
		_held.append(b)

## The second page: the question, what the class heard, and what you tried. Same rule as the first:
## what happened, and nothing about what should have.
func _second() -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	var card := UiKit.panel("paper")
	card.position = Vector2(100, 14)
	card.size = Vector2(760, 512)
	_page.add_child(card)
	_text(_page, Lines.say("k_head"), Rect2(134, 32, 690, 26), 18, INK).add_theme_font_override("font", UiKit.pixel_font())
	_text(_page, Lines.say("ask"), Rect2(134, 62, 690, 22), 14, INK)
	var sc := ScrollContainer.new()
	sc.position = Vector2(134, 94)
	sc.size = Vector2(700, 340)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page.add_child(sc)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 5)
	sc.add_child(box)
	_text(box, Lines.say("k_heard"), Rect2(0, 0, 670, 0), 13, Color("9b3540"))
	if _quiz.ideas.is_empty():
		_text(box, Lines.say("k_none"), Rect2(0, 0, 670, 0), 14, INK)
	for i in _quiz.ideas:
		var pid := str(i["who"])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		box.add_child(h)
		var face := TextureRect.new()
		var a := AtlasTexture.new()
		a.atlas = load("res://assets/v3/cast/%s_seat.png" % pid)
		a.region = Rect2(5, 2, 30, 27)
		face.texture = a
		face.custom_minimum_size = Vector2(40, 36)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		h.add_child(face)
		_text(h, Lines.who(pid), Rect2(0, 0, 76, 0), 14, DID).size_flags_vertical = SIZE_SHRINK_CENTER
		_text(h, Lines.say("idea_" + pid.get_slice("_", 0)), Rect2(0, 0, 530, 0), 14, INK).size_flags_vertical = SIZE_SHRINK_CENTER
	_text(box, Lines.say("k_did"), Rect2(0, 0, 670, 0), 13, Color("9b3540"))
	for r in asked(_quiz):
		_text(box, r, Rect2(0, 0, 670, 0), 14, INK)
	_buttons([["again", 134.0, false, again.emit], ["done", 596.0, true, closed.emit]])
	_opens = QUIET

## What you tried when nobody answered, as sentences.
static func asked(quiz: RefCounted) -> Array:
	var out := []
	var first: bool = quiz.log.any(func(e): return e["what"] == "talk" and not e["who"].is_empty())
	for e in quiz.log:
		var key := "k_" + str(e["what"])
		var who: Array = e["who"] if e.get("who") is Array else ([e["who"]] if e.has("who") else [])
		match str(e["what"]):
			"wait":
				if who.is_empty():
					continue
				if who.size() > 1:
					key = "k_wait_two"
			"talk":
				if not who.is_empty():
					key = "k_talk_heard"
			"anyone":
				who = [quiz.FAST]
			"idea":
				if e["how"] == "fast":
					key = "k_fast" if quiz.ideas.size() == 1 else "k_fast_some"
				elif e["how"] == "ahead":
					key = "k_ahead_said"
				elif first and e["how"] == "pair":
					key = "k_first"
					first = false
				else:
					continue
		out.append(Lines.say(key).format({"name": Lines.names(who)}))
	return out

## Somebody still tapping at the board when the bell goes: wait until they have stopped.
func _input(e: InputEvent) -> void:
	if not _held.is_empty() and (e is InputEventMouseButton or e is InputEventKey or e is InputEventScreenTouch):
		_opens = maxf(_opens, QUIET)

func _process(dt: float) -> void:
	if _held.is_empty():
		return
	_opens -= dt
	if _opens <= 0.0:
		for b in _held:
			b.disabled = false
		(_held[1] as Button).grab_focus()
		_held = []

func _text(on: Node, t: String, r: Rect2, px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(r.size.x, 0)
	l.add_theme_font_size_override("font_size", UiText.fs(px))
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	on.add_child(l)
	l.position = r.position
	l.size = r.size
	return l

## The diary as sentences.
func rows() -> Array:
	var out := []
	for e in model.log:
		var w := str(e["what"])
		var t := ""
		if w == "start":
			t = Lines.say("r_start")
		elif w == "back":
			t = Lines.say("r_back_soft" if float(e["strength"]) < 0.9 else "r_back") + " " + Lines.say(why(model.cause, e))
		elif w == "signal" and float(e["pull"]) < 0.8:
			t = Lines.say("r_signal_weak")
		elif w == "say" and int(e["same"]) > 1:
			t = Lines.say("r_say_again")
		else:
			t = Lines.say("r_" + w)
		out.append({"t": e["t"], "text": t, "noise": w in ["start", "back", "faded", "talk_back"]})
	if out.is_empty():
		out.append({"t": 0, "text": Lines.say("r_none"), "noise": false})
	return out

static func why(cause: String, e: Dictionary) -> String:
	if bool(e.get("argued", false)):
		return "w_argued"
	if float(e["fit"]) >= 1.0:
		return "w_%s_fit" % cause
	if cause == "attention" and float(e["fit"]) > 0.0:
		return "w_attention_half"
	return "w_" + cause

## The two minutes as a strip: how loud, how long, and a tick for each thing you did.
func _draw_line(n: Control) -> void:
	var span := maxf(float(model.T["lesson"]["length"]), model.t)
	var w := n.size.x
	n.draw_rect(Rect2(0, 32, w, 3), Color("a8957a"))
	var f := get_theme_default_font()
	for m in int(span / 30.0) + 1:
		n.draw_string(f, Vector2(m * 30.0 / span * w - (0.0 if m == 0 else (26.0 if m * 30.0 >= span - 5.0 else 13.0)), -2), "%d:%02d" % [m / 2, m % 2 * 30], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("8a7a66"))
	var from := -1.0
	var high := 0.0
	for e in model.log + [{"t": model.t, "what": "end"}]:
		var x := float(e["t"]) / span * w
		var what := str(e["what"])
		if what in ["start", "back"]:
			from = x
			high = 24.0 * float(e["strength"])
		elif from >= 0.0 and what != "talk_back":
			n.draw_rect(Rect2(from, 32 - high, maxf(5.0, x - from), high), NOISE)
			for h in model.hush:                          # gaps: turned to the board, and it paused
				var q := float(h) / span * w
				if q > from and q < x:
					n.draw_rect(Rect2(q - 0.5, 31 - high, 1.6, high + 1), Color("fdf8ea"))
			from = -1.0
		if not what in ["start", "back", "faded", "talk_back", "end"]:
			n.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 44), Vector2(x + 5, 44), Vector2(x, 36)]), DID)
