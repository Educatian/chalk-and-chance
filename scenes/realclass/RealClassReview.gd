extends Control
## How the period went, in plain words: what the student was showing, what you tried, when it came
## back and why that makes sense. No grade, no count to beat, no advice about a right answer.
signal again
signal closed
const Lines = preload("res://scripts/realclass/Lines.gd")
const Casting = preload("res://scripts/realclass/Casting.gd")
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const HOLD := 2.2                      # and only once the tapping has stopped for a moment
const QUIET := 0.9
const INK := Color("221a2c")
const NOISE := Color("a072b5")
const DID := Color("2b8288")

var model: RefCounted
var talker := ""
var _work: RefCounted                   # the lesson of walking round, if it was that one
var _quiz: RefCounted                   # the question nobody answered, when the class got that far
var _page: Control
var _todo: Array = []                   # lines still to be shown: what does not fit goes on the next page, never under the edge
var _at_quiz := false
var _y := 0.0
var _held: Array = []
var _opens := HOLD

const LEFT := 114.0
const WIDE := 732.0
const FLOOR := 436.0

func build(m: RefCounted, who: String, quiz: RefCounted = null) -> void:
	model = m
	talker = who
	_quiz = quiz
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.12, 0.66)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	_page = Control.new()
	_page.size = UiText.DESIGN
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	UiText.keep_centered(_page)
	if not m.agreed.is_empty():
		_todo.append({"head": Lines.say("sum_open")})
		var began: bool = m.log.any(func(e): return e["what"] == "start")
		for k in m.agreed:
			_todo.append({"text": Lines.say("o_door_late" if k == "door" and began else "o_" + k)})
	_todo.append({"head": Lines.say("sum_you")})
	_todo += rows()
	if m.promised:
		_todo.append({"text": Lines.about("promise", talker), "color": DID})
	_sheet("sum_head")
	_text(_page, Lines.about("sum_showing", talker), Rect2(LEFT, 62, WIDE, 20), 13, Color("9b3540"))
	_text(_page, Lines.about("show_" + str(m.cause), talker, Casting.friend_of(talker)), Rect2(LEFT, 82, WIDE, 40), 14, INK)
	var tall := _tall(Lines.about("show_" + str(m.cause), talker, Casting.friend_of(talker)), WIDE, 14)
	var line := Control.new()
	line.position = Vector2(LEFT, 82 + tall + 18)
	line.size = Vector2(WIDE, 44)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.draw.connect(_draw_line.bind(line))
	_page.add_child(line)
	_y = line.position.y + 50.0
	_fill()

## After the working lesson: who needed you when, and where you were.
func build_work(m: RefCounted, who: String, work: RefCounted, waiting: Array) -> void:
	model = m
	talker = who
	_work = work
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.12, 0.66)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	_page = Control.new()
	_page.size = UiText.DESIGN
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	UiText.keep_centered(_page)
	var said := short_rows() + visits()
	said.sort_custom(func(a, b): return float(a["t"]) < float(b["t"]))
	_todo = [{"head": Lines.say("sum_you")}] + said
	if not waiting.is_empty():
		_todo.append({"text": Lines.say("v_bell" if waiting.size() == 1 else "v_bell_two").format({"name": Lines.names(waiting)})})
	if not m.agreed.is_empty():
		_todo.append({"head": Lines.say("sum_open")})
		var began: bool = m.log.any(func(e): return e["what"] == "start")
		for k in m.agreed:
			_todo.append({"text": Lines.say("o_door_late" if k == "door" and began else "o_" + k)})
	_sheet("sum_work")
	var line := Control.new()
	line.position = Vector2(LEFT, 66)
	line.size = Vector2(WIDE, _row_h() * lanes().size() + 20.0)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.draw.connect(_draw_lanes.bind(line))
	_page.add_child(line)
	_y = line.position.y + line.size.y + 6.0
	var t := Lines.say("lanes")
	_text(_page, t, Rect2(LEFT, _y, WIDE, 0), 14, INK)
	_y += _tall(t, WIDE, 14) + 8.0
	_text(_page, Lines.about("sum_showing", talker), Rect2(LEFT, _y, WIDE, 20), 13, Color("9b3540"))
	_y += _tall("A", WIDE, 13) + 3.0
	t = Lines.about("show_" + str(m.cause) + ("_work" if m.cause in ["attention", "hard"] else ""), talker, Casting.friend_of(talker))
	_text(_page, t, Rect2(LEFT, _y, WIDE, 0), 14, INK)
	_y = FLOOR                                          # the rest starts on the next page
	_fill()

## The talker's part without the repeats: each reason once, and how often it came back for that reason.
func short_rows() -> Array:
	var out := []
	var seen := {}
	for d in rows():
		var t := str(d["text"])
		if d["w"] in ["near", "faded"]:
			continue
		if d["w"] == "back":
			if seen.has(t):
				seen[t]["more"] += 1
				continue
			seen[t] = d
			d["more"] = 0
		elif d["w"] in ["name", "other_name"]:
			if seen.has(t):
				seen[t]["more"] += 1
				continue
			seen[t] = d
			d["more"] = 0
		out.append(d)
	for d in seen.values():
		if d["more"] > 0:
			d["text"] += " " + Lines.say(("r_more" if d["w"] == "back" else "r_did") + ("" if d["more"] == 1 else "_times")).format({"n": d["more"]})
	return out

func _row_h() -> float:
	return 42.0 if lanes().size() < 6 else 27.0

func lanes() -> Array:
	var who := []
	for e in _work.log:
		if not e["who"] in who:
			who.append(e["who"])
	for e in _work.stood:
		if e["to"] - e["t"] >= 3.0 and not e["who"] in who and e["who"] != talker:
			who.append(e["who"])
	who.sort_custom(func(a, b): return Casting.pupils().find(a) < Casting.pupils().find(b))
	return who + [talker]

## One row for each pupil something happened with: waiting in yellow, talking in purple, you beside them in green.
func _draw_lanes(n: Control) -> void:
	var span := maxf(float(model.T["work"]["length"]), model.t + 0.1)
	for e in _work.stood:
		span = maxf(span, float(e["to"]))
	var x0 := 128.0
	var w := n.size.x - x0
	var f := get_theme_default_font()
	var who := lanes()
	var tall := _row_h()
	var k := tall / 42.0
	for i in who.size():
		var y := i * tall - (42.0 - tall) * 0.5
		n.draw_texture_rect_region(load("res://assets/v3/realclass/%s_seat.png" % who[i]), Rect2(6, y + 21 - 20 * k, 38 * k, 40 * k), Rect2(4, 3, 32, 34))
		n.draw_string(f, Vector2(44, y + 26), Lines.who(who[i]), HORIZONTAL_ALIGNMENT_LEFT, 82, mini(UiText.fs(14), 18), INK)
		n.draw_rect(Rect2(x0, y + 10, w, 22), Color("e9dcc0"))
		if who[i] == talker:
			var from := -1.0
			for e in _work.stood:
				if e["who"] == talker and e["to"] - e["t"] >= 3.0:
					n.draw_rect(Rect2(x0 + float(e["t"]) / span * w, y + 12, (float(e["to"]) - float(e["t"])) / span * w, 18), DID)
			for e in model.log + [{"t": model.t, "what": "end"}]:
				if e["what"] in ["start", "back"]:
					from = float(e["t"])
				elif from >= 0.0 and not str(e["what"]).begins_with("other_"):
					n.draw_rect(Rect2(x0 + from / span * w, y + 12, maxf(3.0, (float(e["t"]) - from) / span * w), 18), NOISE)
					from = -1.0
			for e in model.log:                              # what you did there
				if e["what"] in ["near", "say", "paper", "seat", "job", "name"]:
					n.draw_rect(Rect2(x0 + float(e["t"]) / span * w - 1.0, y + 12, 5, 18), DID)
			continue
		for e in _work.stood:
			if e["who"] == who[i] and e["to"] - e["t"] >= 3.0:
				n.draw_rect(Rect2(x0 + float(e["t"]) / span * w, y + 12, (float(e["to"]) - float(e["t"])) / span * w, 18), DID)
		var up := -1.0
		var by := -1.0
		var still := -1.0                                 # stuck, no hand yet
		for e in _work.log.filter(func(d): return d["who"] == who[i]) + [{"t": model.t, "what": "end"}]:
			var t := float(e["t"])
			var what := str(e["what"])
			if still >= 0.0 and what in ["hand", "visit", "done", "end"]:
				n.draw_rect(Rect2(x0 + still / span * w, y + 12, maxf(3.0, (t - still) / span * w), 18), Color("f3d998"))
				still = -1.0
			if up >= 0.0 and what in ["visit", "down", "peer", "end"]:
				n.draw_rect(Rect2(x0 + up / span * w, y + 12, maxf(3.0, (t - up) / span * w), 18), Color("e2ad3a"))
				up = -1.0
			if by >= 0.0 and what in ["left", "tick", "done", "end"]:
				n.draw_rect(Rect2(x0 + by / span * w, y + 12, maxf(3.0, (t - by) / span * w), 18), DID)
				by = -1.0
			if what in ["stuck", "down", "left"] or what == "tick" and not e["right"]:
				still = t
			elif what == "hand":
				up = t
			elif what == "visit":
				by = t
	for m in 5:
		var x := x0 + m * 60.0 / span * w
		n.draw_string(f, Vector2(x - (0.0 if m == 0 else (26.0 if m == 4 else 12.0)), who.size() * tall + 12), "%d:00" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("8a7a66"))

## Where you went, and who else wanted you just then.
func visits() -> Array:
	var said := []
	for e in _work.log:
		var name_ := Lines.names([e["who"]])
		var t := ""
		match str(e["what"]):
			"visit":
				t = Lines.say("v_back" if e["back"] else ("v_quiet" if e["from"] == "quiet" else ("v_soon" if int(e["wait"]) < 4 else "v_hand"))).format({"name": name_, "s": e["wait"]})
				if not e["others"].is_empty():
					t += " " + Lines.say("v_other" if e["others"].size() == 1 else "v_others").format({"name": Lines.names(e["others"])})
				if e["talking"] != "":
					t += " " + Lines.about("v_talking", e["talking"])
			"left", "tick", "done":                    # how that visit ended, in the same line as the visit
				var key := ""
				if e["what"] == "left":
					var after: Array = _work.log.filter(func(d): return d["who"] == e["who"] and d["t"] > e["t"])
					key = "v_going" if e["going"] and not after.is_empty() and after[0]["what"] == "done" else "v_left"
				elif e["what"] == "tick":
					key = ("v_nod" if int(e["over"]) == 0 else "v_nod_over") if e["right"] else "v_tick"
					var began: Array = _work.log.filter(func(d): return d["who"] == e["who"] and d["what"] in ["hand", "stuck"] and d["t"] <= e["t"])
					if key == "v_nod" and not began.is_empty() and began[-1]["kind"] != "fine":      # it was not fine before you came
						key = "v_nod_with"
				elif int(e.get("over", 0)) > 0:
					key = "v_over"
				for i in range(said.size() - 1, -1, -1):
					if key != "" and said[i].get("who", "") == e["who"]:
						said[i]["text"] += " " + Lines.say(key).format({"name": name_})
						break
				continue
			"peer":
				t = Lines.say("v_peer").format({"name": name_, "friend": Lines.names([e["by"]])})
			"down":
				t = Lines.say("v_down").format({"name": name_, "s": int(e["wait"])})
			_:
				continue
		said.append({"t": e["t"], "text": t, "noise": false, "hand": e["what"] == "down", "who": e["who"]})
	return said

func _sheet(head: String) -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	var card := UiKit.panel("paper")
	card.position = Vector2(80, 8)
	card.size = Vector2(800, 524)
	_page.add_child(card)
	_text(_page, Lines.say(head), Rect2(LEFT, 22, WIDE, 32), 22, INK).add_theme_font_override("font", UiKit.pixel_font())
	_y = 62.0

func _tall(t: String, w: float, px: int) -> float:
	return get_theme_default_font().get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, UiText.fs(px)).y

## As many lines as fit on this page, then the buttons.
func _fill() -> void:
	while not _todo.is_empty():
		var d: Dictionary = _todo[0]
		var x := LEFT
		if d.has("t"):
			x += 76.0
		elif d.has("face"):
			x += 140.0
		var t := str(d.get("head", d.get("text", "")))
		var tall := _tall(t, LEFT + WIDE - x, 13 if d.has("head") else 14)
		if d.has("face"):
			tall = maxf(tall, 44.0)
		var need := tall + (2.2 * _tall("A", WIDE, 14) + 6.0 if d.has("head") else 0.0)          # a heading never stands alone at the bottom
		if _y + need > FLOOR:
			break
		_todo.pop_front()
		if d.has("head"):
			_text(_page, t, Rect2(LEFT, _y + 2.0, WIDE, tall), 13, Color("9b3540"))
			_y += tall + 3.0
			continue
		if d.has("t"):
			var mark := Control.new()                     # the same marks as on the strip above
			mark.position = Vector2(LEFT, _y)
			mark.draw.connect(func():
				if d.get("hand", false):
					mark.draw_rect(Rect2(1, 6, 11, 11), Color("e3a833"))       # yellow, like the raised hands above
				elif d["noise"]:
					mark.draw_rect(Rect2(1, 6, 11, 11), NOISE)
				else:
					mark.draw_colored_polygon(PackedVector2Array([Vector2(1, 16), Vector2(12, 16), Vector2(6.5, 7)]), DID))
			_page.add_child(mark)
			_text(_page, "%d:%02d" % [int(d["t"]) / 60, int(d["t"]) % 60], Rect2(LEFT + 24, _y, 50, 0), 14, Color("6a5a4a"))
		elif d.has("face"):
			var face := TextureRect.new()
			var a := AtlasTexture.new()
			a.atlas = load("res://assets/v3/realclass/%s_seat.png" % d["face"])
			a.region = Rect2(4, 2, 32, 36)                # hair to collar
			face.texture = a
			face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			face.mouse_filter = MOUSE_FILTER_IGNORE
			_page.add_child(face)
			face.position = Vector2(LEFT, _y + (tall - 42.0) * 0.5)
			face.size = Vector2(38, 42)
			var mid := (tall - _tall("A", 90.0, 14)) * 0.5
			_text(_page, Lines.who(d["face"]), Rect2(LEFT + 48, _y + mid, 90, 0), 14, DID)
			_text(_page, t, Rect2(x, _y + (tall - _tall(t, LEFT + WIDE - x, 14)) * 0.5, LEFT + WIDE - x, 0), 14, INK)
			_y += tall + 4.0
			continue
		_text(_page, t, Rect2(x, _y, LEFT + WIDE - x, tall), 14, d.get("color", INK))
		_y += tall + 3.0
	if not _todo.is_empty():
		_buttons([["again", 114.0, false, again.emit], ["more", 618.0, true, _more.call_deferred]])
	elif _quiz != null and not _at_quiz:
		_buttons([["again", 114.0, false, again.emit], ["start", 618.0, true, _second.call_deferred]])
	else:
		_buttons([["again", 114.0, false, again.emit], ["done", 618.0, true, closed.emit]])

func _more() -> void:
	_sheet("k_head" if _at_quiz else ("sum_work" if _work != null else "sum_head"))
	_fill()
	_opens = QUIET

func _buttons(what: Array) -> void:
	_held = []
	for d in what:
		var b := Hands.unlogged(Button.new())
		b.text = Lines.say("more" if d[0] == "start" else d[0])
		b.name = str(d[0]).capitalize()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if d[2]:
			UiKit.style_primary(b, UiText.fs(14))
		else:
			UiKit.style_button(b, UiText.fs(14))
		b.pressed.connect(d[3])
		_page.add_child(b)
		b.position = Vector2(d[1], 448)
		b.size = Vector2(228, 62)
		b.disabled = true                               # a last tap on the board must not skip this page
		_held.append(b)

## The lesson's own Leave lies under this page, so the same button stands here beside the card.
## Like the others it opens only when the hands are off the board.
func keep(under: Button) -> void:
	under.visible = false
	var b := Hands.unlogged(Button.new())
	b.text = under.text
	b.name = "Leave"
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UiKit.style_button(b, UiText.fs(14))
	b.pressed.connect(closed.emit)
	add_child(b)
	b.position = under.position + _page.position
	b.size = Vector2(68, 62)
	b.disabled = true
	_held.append(b)

## The next page: the question, what the class heard, and what you tried. Same rule as the first:
## what happened, and nothing about what should have.
func _second() -> void:
	_at_quiz = true
	_todo = [{"text": Lines.say("ask")}, {"head": Lines.say("k_heard")}]
	if _quiz.ideas.is_empty():
		_todo.append({"text": Lines.say("k_none")})
	for i in _quiz.ideas:
		_todo.append({"face": str(i["who"]), "text": Lines.say("idea_" + str(i["idea"]))})
	_todo.append({"head": Lines.say("k_did")})
	for t in asked(_quiz):
		_todo.append({"text": t})
	_more()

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
				who = [quiz.first]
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
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # sharp pixels drop the top row of letters between two screen rows
	on.add_child(l)
	l.position = r.position
	l.size = r.size
	return l

## The diary as sentences.
func rows() -> Array:
	var said := []
	var friend := Casting.friend_of(talker)
	for e in model.log:
		var w := str(e["what"])
		var who := str(e.get("who", talker))
		var t := ""
		if w == "back":
			t = Lines.about("r_back_soft" if float(e["strength"]) < 0.9 else "r_back", who) + " " + Lines.about(why(model.cause, e) + ("_work" if _work != null and why(model.cause, e) == "w_attention" else ""), who, friend)
		elif w == "signal" and float(e["pull"]) < 0.8:
			t = Lines.say("r_signal_weak")
		elif w == "say" and int(e["same"]) > 1:
			t = Lines.say("r_say_again")
		elif w.begins_with("other_") and w != "other_say":
			t = Lines.about("r_" + w.trim_prefix("other_"), who)
		else:
			t = Lines.about("r_" + w, who)
		said.append({"t": e["t"], "w": w, "text": t, "noise": w in ["start", "back", "faded", "talk_back"]})
	if said.is_empty() and _work == null:
		said.append({"t": 0, "text": Lines.say("r_none"), "noise": false})
	return said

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
