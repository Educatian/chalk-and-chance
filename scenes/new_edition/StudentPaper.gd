extends Control
## New edition: the child's own paper, beside the talk the whole time. What is on it is what they say:
## data/new_edition/student_work.json has one paper per mission, child and language. Drawn, not judged.
## Tap it to hold it closer; tap again to put it back.
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const Cast = preload("res://scripts/Cast.gd")
const Content = preload("res://scripts/Content.gd")
const DATA := "res://data/new_edition/student_work.json"
const PENCIL := Color("33457f")
const MUTED := Color("6e5a55")
const RED := Color("b8433a")
const PAD := 14.0

var work: Dictionary = {}
var face_down := false
var closer := false
var _panel: Panel
var _box: VBoxContainer
var _home := Rect2()
var _changed := false

## {task, draw, write, answer, back, then}. Korean papers follow the Korean casting.
static func for_child(scenario_id: String, pid: String, persona: Dictionary = {}) -> Dictionary:
	var all = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var lang := Content.lang()
	var m: Dictionary = all.get(scenario_id, {}) if typeof(all) == TYPE_DICTIONARY else {}
	var cfg := Cast.scenario(scenario_id)
	var out: Dictionary = (m.get(lang, {}) as Dictionary).get(pid, {})
	if out.is_empty() or (lang == "ko" and Cast.active(cfg)):
		out = _from_words(str(persona.get("opening_line", "")), str(persona.get("win_line", "")))
		out["task"] = str(cfg.get("title", ""))
	else:
		out = out.duplicate(true)
		out["task"] = str((m["task"] as Dictionary)[lang])
		out["article"] = str((m.get("article", {}) as Dictionary).get(lang, ""))
	return out

## An imported lesson has no drawn paper: what the child says out loud is what they wrote.
static func _from_words(says: String, later: String) -> Dictionary:
	return {"write": [] if says.begins_with("(") else [says], "then": {"write": [] if later.begins_with("(") else [later]}}

func show_work(w: Dictionary, r: Rect2) -> void:
	name = "StudentPaper"
	work = w
	face_down = bool(w.get("back", false))
	_home = r
	position = r.position
	size = r.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Tap to hold the paper closer."
	_panel = UiKit.panel("paper")
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 1)
	add_child(_box)
	_fill()

## The strip under it may need room: the paper gives way, its words never do.
func fit(height: float) -> void:
	_home.size.y = height
	if not closer:
		size.y = height
	_lay()

func turn_over() -> void:
	if face_down:
		face_down = false
		Sfx.play("cards", -3.0)
		_fill()

## They worked it out: the old answer is crossed out and the new one is written under it.
func show_then() -> void:
	face_down = false
	_changed = true
	_fill()

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		hold_closer(not closer)
		accept_event()

func hold_closer(on: bool) -> void:
	closer = on
	z_index = 40 if on else 0
	Sfx.play("cards", -6.0)
	pivot_offset = Vector2.ZERO
	if str(work.get("article", "")) != "":      # the text they read is on the sheet you pick up
		_fill()
	size = Vector2(_home.size.x, _need()) if on else _home.size
	var k := minf(1.9, 500.0 / size.y)
	scale = Vector2.ONE * (k if on else 1.0)
	position = (UiText.DESIGN - size * k) * 0.5 if on else _home.position
	_lay()

## Room the words and drawings need.
func _need() -> float:
	return _box.get_combined_minimum_size().y + PAD * 2.0

func fits() -> bool:
	return _need() <= size.y + 0.5

func words() -> String:
	var t := ""
	for l in _box.find_children("*", "Label", true, false):
		t += l.text + "\n"
	return t

func _lay() -> void:
	_panel.size = size
	_box.position = Vector2(PAD, PAD)
	_box.scale = Vector2.ONE
	_box.size = Vector2(size.x - PAD * 2.0, 0)
	var room := size.y - PAD * 2.0
	var want := _box.get_combined_minimum_size().y
	if want > room and want > 0.0:       # last resort, very long words: smaller, never cut off
		_box.scale = Vector2.ONE * (room / want)

func _fill() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_text(str(work.get("task", "")), 12, MUTED)
	if closer and str(work.get("article", "")) != "":
		_text(str(work["article"]), 11, Color("2b2136"))
	if face_down:
		_text(str(work.get("back_note", "The paper is face down.")), 13, MUTED)
		_lay()
		return
	var then: Dictionary = work.get("then", {}) if _changed else {}
	for d in then.get("draw", work.get("draw", [])):
		_drawing(d)
	var row: HBoxContainer = null
	var head := ""
	for w in work.get("write", []):
		var struck := typeof(w) == TYPE_DICTIONARY
		var t := str(w["t"]) if struck else str(w)
		struck = struck or (_changed and bool(then.get("cross", true)))
		if t.length() > 9:
			_text(t, 14, PENCIL, struck)
			head = ""
			continue
		if head == "" or t.left(2) != head:      # "1) 1/8" crossed out and "1) 1/4 ?" beside it: one line of the paper
			row = HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override("separation", 14)
			_box.add_child(row)
			head = t.left(2)
		_text(t, 14, PENCIL, struck, row)
	for w in then.get("write", []):
		_text(str(w), 14, PENCIL)
	var was := str(work.get("answer", ""))
	var now := str(then.get("answer", was))
	if now != "":
		row = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		_box.add_child(row)
		if was != "" and was != now:
			_text(was, 17, PENCIL, true, row)
		var l := _text(now, 17, PENCIL, false, row)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = PENCIL
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(12)
		ring.content_margin_left = 12
		ring.content_margin_right = 12
		l.add_theme_stylebox_override("normal", ring)
	_lay()

func _text(t: String, fs: int, c: Color, struck := false, into: Control = null) -> Label:
	var l := Label.new()
	l.text = t
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if into != null or c == PENCIL else Node.AUTO_TRANSLATE_MODE_INHERIT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", UiText.fs(fs))
	l.add_theme_color_override("font_color", Color(c, 0.6) if struck else c)
	l.add_theme_constant_override("line_spacing", -3)
	if into == null:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = _home.size.x - PAD * 2.0
	if struck:
		l.draw.connect(func():
			var lh := float(l.get_line_height() + l.get_theme_constant("line_spacing"))
			var f := l.get_theme_font("font")
			var w := minf(l.size.x, f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
			for i in l.get_line_count():
				l.draw_line(Vector2(0, lh * (i + 0.55)), Vector2(w, lh * (i + 0.5)), RED, 2.0))
	(into if into != null else _box).add_child(l)
	return l

# --- what children draw ------------------------------------------------------------------------

const TALL := {"bar": 22.0, "uneven": 22.0, "pies": 46.0, "line": 34.0, "chart": 40.0, "smudge": 20.0, "door": 44.0}

func _drawing(d: Dictionary) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kind := str(d["kind"])
	c.custom_minimum_size = Vector2(_home.size.x - PAD * 2.0, TALL.get(kind, 24.0) + float(GameState.ui_font_delta()))
	_box.add_child(c)
	c.draw.connect(func(): call("_draw_" + kind, c, d))

func _put(c: Control, t: String, at: Vector2, fs := 13, col := PENCIL) -> void:
	c.draw_string(c.get_theme_default_font(), at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(fs), col)

## {"kind":"bar","n":8,"fill":1,"w":1.0,"label":"1/8"}: a strip cut in n, w = its length beside the others.
func _draw_bar(c: Control, d: Dictionary) -> void:
	var n := int(d["n"])
	var full := 208.0
	var w := roundf(full * float(d.get("w", 1.0)) / n) * n
	for i in n:
		var r := Rect2(1.0 + i * w / n, 3, w / n, 16)
		if i < int(d.get("fill", 0)):
			c.draw_rect(r, Color(PENCIL, 0.35))
		c.draw_rect(r, PENCIL, false, 2.0)
	_put(c, str(d.get("label", "")), Vector2(w + 8, 17))

## {"kind":"uneven","parts":[3,5,2,6]}: pieces that are not the same size.
func _draw_uneven(c: Control, d: Dictionary) -> void:
	var all := 0.0
	for p in d["parts"]:
		all += float(p)
	var x := 1.0
	for p in d["parts"]:
		var w := roundf(208.0 * float(p) / all)
		c.draw_rect(Rect2(x, 3, w, 16), PENCIL, false, 2.0)
		x += w

## {"kind":"pies","of":[[8,1,"1/8"],[4,1,"1/4"]]}
func _draw_pies(c: Control, d: Dictionary) -> void:
	var x := 22.0
	for p in d["of"]:
		var at := Vector2(x, 23)
		var n := int(p[0])
		for i in int(p[1]):
			var pts := PackedVector2Array([at])
			for k in 7:
				pts.append(at + Vector2.from_angle(-PI / 2 + TAU * (i + k / 6.0) / n) * 20.0)
			c.draw_colored_polygon(pts, Color(PENCIL, 0.35))
		c.draw_arc(at, 20, 0, TAU, 28, PENCIL, 2.0)
		if n > 1:
			for i in n:
				c.draw_line(at, at + Vector2.from_angle(-PI / 2 + TAU * i / n) * 20.0, PENCIL, 2.0)
		_put(c, str(p[2]), at + Vector2(27, 6))
		x += 110.0

## {"kind":"line","marks":[["0.45",0.6],["0.5",0.4]]}: where the child put each number, 0 to 1 of the line.
func _draw_line(c: Control, d: Dictionary) -> void:
	c.draw_line(Vector2(4, 24), Vector2(244, 24), PENCIL, 2.0)
	for m in d["marks"]:
		var x := 4.0 + 240.0 * float(m[1])
		c.draw_line(Vector2(x, 17), Vector2(x, 31), PENCIL, 2.0)
		_put(c, str(m[0]), Vector2(x - 12, 14))

## {"kind":"chart","rows":[["0","4","5"],["0","5",""]],"heads":["1","0.1","0.01"]}
func _draw_chart(c: Control, d: Dictionary) -> void:
	for r in 2:
		for k in 3:
			c.draw_rect(Rect2(1 + k * 40, 1 + r * 19, 40, 19), PENCIL, false, 2.0)
			_put(c, str(d["rows"][r][k]), Vector2(16 + k * 40, 16 + r * 19))

func _draw_smudge(c: Control, _d: Dictionary) -> void:
	for i in 9:
		c.draw_line(Vector2(8 + i * 9, 4 + (i * 5) % 7), Vector2(20 + i * 9, 14 + (i * 3) % 5), Color(PENCIL, 0.16), 5.0)

func _draw_door(c: Control, _d: Dictionary) -> void:
	c.draw_rect(Rect2(10, 3, 26, 38), PENCIL, false, 2.0)
	c.draw_rect(Rect2(30, 20, 3, 3), PENCIL)
	c.draw_line(Vector2(36, 34), Vector2(84, 34), PENCIL, 2.0)
	c.draw_rect(Rect2(84, 22, 6, 14), PENCIL, false, 2.0)
	c.draw_rect(Rect2(83, 16, 8, 6), Color("d9822b"))
