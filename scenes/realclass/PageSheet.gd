extends Control
## A pupil's page, close up, for your hand: slide a dividing line, count parts with a finger, shade a
## part, or put your tick in the box. Nothing on it says which of these it needs (PageModel knows).
## Keys: left and right choose, Enter does it; a chosen line is picked up, slid and put down.
signal touched
signal acted(what: String)               # line, miss, count, number, shade, tick
signal finished                          # nothing is left to do on it
const UiKit = preload("res://scripts/UiKit.gd")
const INK := Color("221a2c")
const PRINT := Color("31437a")
const PENCIL := Color("377a45")
const YOURS := Color("2b8288")

var page: RefCounted
var skin := Color("d9a071")
var note := ""
var open := true                          # yours to work on
var think := 0.9
var pace := 1.0
var a := 1
var b := 2
var sel := -1
var _grab := -1                          # the line in your hand
var _lifted := false                     # picked up with a key
var _press := Vector2.INF
var _far := 0.0
var _swipe := false
var _wait := 0.0                          # until the pupil goes on
var _move: Array = []                    # what the pupil is doing
var _at := 0.0
var _from := 0.0
var _hot := Vector2(-1, -1)
var _t := 0.0
var _shut := false
var _ghost := -1.0                       # blank: where your line would go, in parts
var _missed := [0.0, 0.0]                # and one that did not fit: where, and how long it still shows

func setup(p: RefCounted) -> void:
	page = p
	a = p.top
	b = p.parts
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_wait = think
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func bar() -> Rect2:
	return Rect2(104, 16, size.x - 232, size.y - 32)

func box() -> Rect2:
	return Rect2(size.x - 100, size.y * 0.5 - 34, 68, 68)

func _x(at: float) -> float:
	return bar().position.x + bar().size.x * at / b

func _edge(i: int) -> float:
	return 0.0 if i <= 0 else (float(b) if i >= b else float(page.lines[i - 1]))

func _cell(i: int) -> Rect2:
	return Rect2(_x(_edge(i)), bar().position.y, _x(_edge(i + 1)) - _x(_edge(i)), bar().size.y)

func _part(p: Vector2) -> int:
	if bar().grow_individual(4, 10, 4, 10).has_point(p):
		for i in b:
			if p.x < _cell(i).end.x or i == b - 1:
				return i
	return -1

func _line(p: Vector2) -> int:
	if page.kind != "blank" and bar().grow_individual(0, 12, 0, 12).has_point(p):
		for i in b - 1:
			if absf(p.x - _x(page.lines[i])) < (17.0 if page.by_hand else 8.0) and not (_move.size() > 1 and _move[0] == "line" and _move[1] == i):
				return i
	return -1

func is_done() -> bool:
	return _shut

# --- time: the pupil goes on when your hand has been still for a moment --------------------------------

func _process(dt: float) -> void:
	_t += dt
	_missed[1] = maxf(0.0, _missed[1] - dt)
	queue_redraw()
	if _shut:
		return
	if page.is_done() or page.ticked:
		_shut = true
		open = false
		finished.emit()
		return
	if not _move.is_empty():
		_at += dt / (_secs() if Juice.motion_ok() else 0.01)
		if _move[0] == "line":
			page.lines[_move[1]] = lerpf(_from, float(int(_move[1]) + 1), smoothstep(0.0, 1.0, minf(1.0, _at)))
		if _at >= 1.0:
			_land()
		return
	if _grab >= 0 or not page.ready():
		return
	_wait -= dt
	if _wait <= 0.0:
		_begin(page.theirs())

func _secs() -> float:
	return {"line": 1.0, "count": 0.24, "write": 0.8, "shade": 1.0, "draw": 0.32, "rub": 0.9}[_move[0]] * pace

func _begin(m: Array) -> void:
	_move = m
	_at = 0.0
	if m[0] == "line":
		_from = page.lines[m[1]]
		Sfx.play("chalk_a", -8.0, 1.4)

func _land() -> void:
	var m := _move
	_move = []
	page.they_do(m)
	Sfx.play("tock", -3.0, 1.0 + 0.04 * page.touched.size())
	var n: Array = page.theirs()
	if n != [] and n[0] in ["count", "write", "draw"]:            # carries straight on
		_begin(n)
	else:
		_wait = think

## You are leaving: what the pupil had begun counts.
func hurry() -> void:
	if _grab >= 0:
		_let_go()
	if not _move.is_empty():
		_land()
		_move = []

# --- your hand -------------------------------------------------------------------------------------------

func _busy_with_it() -> void:
	_wait = think if page.kind != "fine" else 3.0       # they wait to see whether you do the next one, too

func _drop_at(i: int) -> void:
	var was_off: bool = i in page.off
	if page.drop(i):
		Sfx.play("tock", 0.0, 1.05)
		acted.emit("line")
	else:
		Sfx.play("dull", -10.0, 1.3)
		if was_off:
			acted.emit("miss")
		else:
			acted.emit("fine_line")
	_busy_with_it()

func _let_go() -> void:
	var i := _grab
	_grab = -1
	_lifted = false
	_drop_at(i)

## Your line on an empty bar.
func _place(at: float) -> void:
	if page.place(at):
		Sfx.play("chalk_a", -4.0, 1.2)
		acted.emit("draw")
	else:
		_missed = [at, 0.7]
		Sfx.play("dull", -8.0, 1.3)
		acted.emit("miss")
	_busy_with_it()

func _on_bar(p: Vector2) -> bool:
	return bar().grow_individual(6, 12, 6, 12).has_point(p)

func _part_at(p: Vector2) -> float:
	return clampf((p.x - bar().position.x) / bar().size.x * b, 0.05, b - 0.05)

func _tap_part(i: int) -> void:
	if i < 0:
		return
	if page.kind == "extra":
		if i in page.rubbed:                  # one press too many is not the start of counting
			return
	if page.kind == "extra" and page.cells.has(i):
		if not _move.is_empty() and _move[1] == i:          # they are rubbing that one out
			return
		if page.rub(i):
			Sfx.play("chalk_b", -4.0, 1.3)
			acted.emit("rub")
			_busy_with_it()
		return
	if page.touched.is_empty() and page.shade(i):        # once you are counting, a finger counts
		Sfx.play("tock", 0.0, 0.95)
		acted.emit("shade")
	else:
		var n: int = page.touch(i)
		if n == 0:
			return
		Sfx.play("tock", -4.0, 0.95 + 0.05 * n)
		acted.emit("count")
	_busy_with_it()

func _tap_box() -> void:
	if page.is_done():
		return
	page.tick()
	Sfx.play("stamp" if Sfx._streams.has("stamp") else "tock", -2.0)
	acted.emit("tick")

func _tap_number() -> void:
	if page.write():
		Sfx.play("tock", 0.0, 0.9)
		acted.emit("number")
	else:
		Sfx.play("dull", -12.0, 1.4)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			touched.emit()
			sel = -1
			_lifted = false
			_press = e.position
			_far = 0.0
			_swipe = false
			if open and page.kind == "blank" and _on_bar(e.position):
				_ghost = _part_at(e.position)
			elif open:
				_grab = _line(e.position)
				if _grab >= 0:
					Sfx.play("lift", -14.0, 1.5)
		elif _press != Vector2.INF:
			if _ghost >= 0.0:
				if open:
					_place(_ghost)
				_ghost = -1.0
			elif _grab >= 0 and _far >= 6.0:
				_let_go()
			else:
				_grab = -1
				if open and not _swipe:
					if box().grow(10).has_point(_press):
						_tap_box()
					elif _press.x < 92.0:
						_tap_number()
					else:
						_tap_part(_part(_press))
			_press = Vector2.INF
	elif e is InputEventMouseMotion:
		_hot = e.position
		if _press == Vector2.INF or not open:
			return
		_far = maxf(_far, absf(e.position.x - _press.x))
		if _ghost >= 0.0:
			_ghost = _part_at(e.position)
			return
		if _grab >= 0:
			if _far >= 6.0:
				page.hold(_grab, (e.position.x - bar().position.x) / bar().size.x * b)
		elif _far > 12.0:                             # a finger drawn along the parts
			if not _swipe:
				_swipe = true
				_tap_part(_part(_press))
			_tap_part(_part(e.position))
	elif e.is_action_pressed("ui_accept"):
		touched.emit()
		accept_event()
		_enter()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hot = Vector2(-1, -1)

## What a key can choose, from left to right: the number, the lines or the parts, the box.
func _stops() -> Array:
	var out := [["number", 0]]
	if page.kind == "blank":                       # every half part along the empty bar
		return out + range(1, b * 2).map(func(i): return ["spot", i]) + [["box", 0]]
	for i in (b - 1 if page.kind == "lines" else b):
		out.append(["line" if page.kind == "lines" else "part", i])
	return out + [["box", 0]]

func arrow(way: int) -> void:
	if not open:
		return
	touched.emit()
	if _lifted and _grab >= 0:
		page.hold(_grab, float(page.lines[_grab]) + way * 0.08)
		return
	sel = clampi(sel + way, 0, _stops().size() - 1) if sel >= 0 else (1 if way > 0 else _stops().size() - 1)
	Sfx.play("tock", -16.0, 1.6)

func _enter() -> void:
	if not open:
		return
	if _lifted and _grab >= 0:
		_let_go()
		return
	if sel < 0:
		arrow(1)
		return
	var s: Array = _stops()[sel]
	match str(s[0]):
		"number":
			_tap_number()
		"line":
			if not (_move.size() > 1 and _move[1] == s[1]):
				_grab = s[1]
				_lifted = true
				Sfx.play("lift", -14.0, 1.5)
		"part":
			_tap_part(s[1])
			sel = mini(sel + 1, _stops().size() - 2)
		"spot":
			_place(s[1] * 0.5)
		"box":
			_tap_box()

# --- how it looks -------------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(2, 2, size.x - 4, size.y - 4), Color("e6d8bb"))
	draw_rect(Rect2(7, 7, size.x - 14, size.y - 14), Color("fdf8ea"))
	var f := UiKit.pixel_font()
	var mid := size.y * 0.5
	var count: bool = page.kind == "count"
	var num := PENCIL
	_num(f, str(a), Vector2(52, mid - 22), 32, num)
	draw_rect(Rect2(33, mid - 2, 38, 4), num)
	var writing: bool = not _move.is_empty() and _move[0] == "write"
	if count and (page.wrote == b or writing):              # rubbed out, and written again
		for i in 5:
			draw_line(Vector2(36 + i * 7, mid + 34), Vector2(42 + i * 7, mid + 12), Color(PENCIL, 0.22), 3.0)
	if not writing or _at > 0.55:
		_num(f, str(b if writing else page.wrote), Vector2(52, mid + 24), 32, YOURS if count and page.wrote == b and page.over > 0 else num)
	for i in b:
		var r := _cell(i)
		if page.cells.has(i):
			_shade(r, 1.0, PENCIL if page.cells[i] else YOURS)
		elif not _move.is_empty() and _move[0] == "shade" and _move[1] == i:
			_shade(r, _at, PENCIL)
		elif i in page.rubbed:
			_shade(r, 1.0, Color(PENCIL, 0.13))
	if not _move.is_empty() and _move[0] == "rub":
		var r := _cell(_move[1])
		draw_rect(Rect2(r.position, Vector2(r.size.x * minf(1.0, _at), r.size.y)).grow(-3), Color(Color("fdf8ea"), 0.85))
	draw_rect(bar(), PRINT, false, 3.0)
	if page.kind == "blank":
		if _missed[1] > 0.0:
			draw_rect(Rect2(_x(_missed[0]) - 2, bar().position.y, 4, bar().size.y), Color(YOURS, _missed[1]))
		var at: float = _ghost
		if at < 0.0 and open and _press == Vector2.INF and _hot.x >= 0.0 and _on_bar(_hot):
			at = _part_at(_hot)
		if at >= 0.0:
			for k in 6:
				draw_rect(Rect2(_x(at) - 2, bar().position.y + k * bar().size.y / 6.0, 4, bar().size.y / 9.0), YOURS)
	for i in b - 1:
		if not page.shown(i):
			if not _move.is_empty() and _move[0] == "draw" and _move[1] == i:
				draw_rect(Rect2(_x(i + 1.0) - 2, bar().position.y, 4, bar().size.y * minf(1.0, _at)), PENCIL)
			continue
		var x := _x(page.lines[i])
		var mine := _grab == i
		if mine:
			draw_rect(Rect2(x - 6, bar().position.y - 6, 12, bar().size.y + 12), Color(Color("f0bd4a"), 0.75))
		if page.by_hand:
			for k in 6:
				var h := bar().size.y / 6.0
				draw_rect(Rect2(x - 2.0 + [0, 1, 0, -1, 0, 1][(k + i) % 6], bar().position.y + k * h, 4, h + 1), PENCIL)
		else:
			draw_rect(Rect2(x - 1.5, bar().position.y, 3, bar().size.y), PRINT)
	for k in page.touched.size():                        # counted with a finger
		var c := _cell(page.touched[k]).get_center()
		draw_circle(c, 17.0, INK)
		draw_circle(c, 14.5, Color("fbdc82"))
		_num(f, str(k + 1), c + Vector2(1, 0), 20, INK)
	var q := box()
	draw_rect(q, PRINT, false, 3.0)
	if page.tick_before and not page.ticked:
		_tick(q, Color(YOURS, 0.25))
	if page.ticked:
		_tick(q, YOURS)
	if sel >= 0 and has_focus() and _grab < 0 and open:
		var s: Array = _stops()[sel]
		var r: Rect2 = {"number": Rect2(24, 12, 56, size.y - 24), "box": q.grow(5)}.get(s[0], Rect2())
		if s[0] == "part":
			r = _cell(s[1]).grow(-3)
		elif s[0] == "spot":
			r = Rect2(_x(s[1] * 0.5) - 7, bar().position.y - 7, 14, bar().size.y + 14)
		elif s[0] == "line":
			r = Rect2(_x(page.lines[s[1]]) - 9, bar().position.y - 7, 18, bar().size.y + 14)
		draw_rect(r, Color("e2902a"), false, 4.0)
	elif _press == Vector2.INF and open and _hot.x >= 0.0 and _line(_hot) >= 0:
		draw_rect(Rect2(_x(page.lines[_line(_hot)]) - 5, bar().position.y - 5, 10, bar().size.y + 10), Color(Color("f0bd4a"), 0.45))
	_hand()
	if has_focus():
		draw_rect(Rect2(3, 3, size.x - 6, size.y - 6), Color("f0bd4a"), false, 3.0)
	if note != "":
		var tf := get_theme_default_font()
		var ws := tf.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var at := Vector2(size.x - ws.x - 14, -9)
		draw_rect(Rect2(at.x - 10, at.y - 15, ws.x + 20, 30), Color(INK, 0.86))
		draw_string(tf, at + Vector2(0, 5), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fdf8ea"))

func _shade(r: Rect2, part: float, col: Color) -> void:
	var n := int(r.size.x / 7.0)
	for i in int(n * minf(1.0, part)):
		var x := r.position.x + 3.0 + i * 7.0
		draw_line(Vector2(x, r.end.y - 5), Vector2(minf(x + 7.0, r.end.x - 3), r.position.y + 5), col, 3.4)

func _tick(q: Rect2, col: Color) -> void:
	draw_polyline(PackedVector2Array([q.position + Vector2(12, 36), q.position + Vector2(28, 54), q.position + Vector2(60, 8)]), col, 9.0)

## The pupil's pencil: at work, or put down because you are doing it.
func _hand() -> void:
	if _move.is_empty():
		if page.over > 0 and not page.is_done():
			var y := size.y - 12.0
			draw_line(Vector2(300, y), Vector2(372, y + 1), INK, 11.0)
			draw_line(Vector2(303, y), Vector2(369, y + 1), Color("f0bd4a"), 6.0)
		return
	var p := Vector2(52, size.y * 0.5 + 34)
	match str(_move[0]):
		"line":
			p = Vector2(_x(page.lines[_move[1]]), bar().end.y - 18)
		"count":
			p = _cell(_move[1]).get_center() + Vector2(0, 12)
		"draw":
			p = Vector2(_x(float(_move[1]) + 1.0), bar().position.y + bar().size.y * minf(1.0, _at) * 0.8)
		"shade", "rub":
			var r := _cell(_move[1])
			p = Vector2(lerpf(r.position.x + 6, r.end.x - 6, minf(1.0, _at)), r.position.y + (0.5 + 0.3 * sin(_t * 26.0)) * r.size.y)
	draw_line(p, p + Vector2(34, 30), INK, 12.0)
	draw_line(p + Vector2(2, 2), p + Vector2(33, 29), Color("f0bd4a"), 7.0)
	draw_circle(p + Vector2(36, 32), 15.0, INK)
	draw_circle(p + Vector2(36, 32), 12.0, skin)

func _num(f: Font, t: String, at: Vector2, px: int, c: Color) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(f, at + Vector2(-w.x * 0.5, px * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
