extends Control
## A bar in equal parts to shade by hand: the picture on the board, or the worksheet on a desk.
## Drag across a part, tap it, or press Enter for the next one. Any parts will do.
signal touched
signal part_done(n: int)
signal finished
const UiKit = preload("res://scripts/UiKit.gd")
const COLS := 12
var a := 1
var b := 2
var paper := false                     # a worksheet on a desk instead of the board
var kr := false
var open := true                       # can be drawn on now
var note := ""                         # shown over the bar while it cannot
var done: Array = []
var pace := 0.3                         # seconds a pupil takes for theirs
var turns := false                     # one part at a time: you, then them
var _hit: Array = []                   # per part: which strips of it have chalk
var _auto := {}
var _theirs := {}                      # parts the student shaded
var _next := -1                         # tapped while they were still at theirs: yours once they are done
var _down := false
var _from := Vector2.ZERO
var _moved := 0.0
var _heard := 0.0
var _pen := Vector2(-1, -1)

func setup(top: int, parts: int, on_paper: bool, korean: bool) -> void:
	paper = on_paper
	kr = korean
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	show(); new_figure(top, parts)

func new_figure(top: int, parts: int) -> void:
	a = top
	b = parts
	done = []
	_auto = {}
	_theirs = {}
	_hit = []
	for i in b:
		_hit.append({})
	queue_redraw()

func bar() -> Rect2:
	return Rect2(92, 14, size.x - 108, size.y - 28)

func _cell(i: int) -> Rect2:
	var r := bar()
	var w := r.size.x / b
	return Rect2(r.position.x + w * i, r.position.y, w, r.size.y)

func _at(p: Vector2) -> int:
	return clampi(int((p.x - bar().position.x) / (bar().size.x / b)), 0, b - 1) if bar().grow(10).has_point(p) else -1

func is_done() -> bool:
	return done.size() >= a

## The part a key press, or the student, shades next.
func next_part() -> int:
	for i in b:
		if not i in done and not _auto.has(i):
			return i
	return -1

func shade(i: int, theirs := false) -> void:
	if i < 0 or i in done or is_done() or _auto.has(i) or done.size() + _auto.size() >= a or turns and not _auto.is_empty():
		return
	if theirs:
		_theirs[i] = true
	_auto[i] = 0.0

func _process(dt: float) -> void:
	if _next >= 0 and open and _auto.is_empty():
		shade(_next if not _next in done else next_part())
		_next = -1
	for i in _auto.keys():
		_auto[i] = float(_auto[i]) + dt / ((pace if _theirs.has(i) else 0.3) if Juice.motion_ok() else 0.01)
		for c in int(COLS * minf(1.0, _auto[i])):
			_hit[i][c] = true
		if _auto[i] >= 1.0:
			_auto.erase(i)
			_finish(i)
		queue_redraw()

## Whatever is being shaded right now is done at once.
func hurry() -> void:
	for i in _auto.keys():
		_auto.erase(i)
		_finish(i)

func _finish(i: int) -> void:
	if i in done:
		return
	for c in COLS:
		_hit[i][c] = true
	done.append(i)
	Sfx.play("tock", 0.0, 0.9 + 0.08 * done.size())
	part_done.emit(done.size())
	if is_done():
		finished.emit()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			touched.emit()
			_down = open and not is_done()
			if turns and not open and not is_done():
				var i := _at(e.position)                  # a second tap on a finished part asks for nothing
				_next = -1 if i in done else i
			_from = e.position
			_pen = e.position
			_moved = 0.0
		elif _down:
			_down = false
			if _moved < 12.0:
				shade(_at(e.position))
			queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion:
		var was := _pen
		_pen = e.position
		if _down and open and not is_done():
			var before := _moved
			_moved += was.distance_to(_pen)
			if _moved >= 12.0:
				_stroke(_from if before < 12.0 else was, _pen)
		queue_redraw()
	elif e.is_action_pressed("ui_accept"):
		touched.emit()
		if open:
			shade(next_part())
		elif turns and not is_done():
			_next = next_part()
		accept_event()

func _stroke(p0: Vector2, p1: Vector2) -> void:
	touched.emit()
	var n := maxi(1, ceili(absf(p1.x - p0.x) / 2.0))        # a quick stroke must not skip strips
	for k in n:
		var p := p0.lerp(p1, float(k + 1) / n)
		var i := _at(p)
		if i < 0 or i in done or is_done():
			continue
		_hit[i][clampi(int((p.x - _cell(i).position.x) / _cell(i).size.x * COLS), 0, COLS - 1)] = true
		if _hit[i].size() >= COLS * 0.62:
			_finish(i)
	_heard -= p0.distance_to(p1)
	if _heard <= 0.0:
		_heard = 80.0
		Sfx.play("tock", -10.0, randf_range(1.7, 2.2))

func _draw() -> void:
	var ink := Color("221a2c")
	var ground := Color("fdf8ea") if paper else (Color("2f6157") if kr else Color("f4f4ee"))
	var line := Color("31437a") if paper or not kr else Color("f7f1dd")
	var chalk := Color("2b8288") if paper else (Color("fbdc82") if kr else Color("cf5550"))
	draw_rect(Rect2(Vector2.ZERO, size), ink)
	draw_rect(Rect2(2, 2, size.x - 4, size.y - 4), Color("e6d8bb") if paper else (Color("a0703f") if kr else Color("c3c8cf")))
	draw_rect(Rect2(7, 7, size.x - 14, size.y - 14), ground)
	var f := UiKit.pixel_font()
	var mid := size.y * 0.5
	_num(f, str(a), Vector2(48, mid - 20), 30, line)
	draw_rect(Rect2(30, mid - 2, 36, 4), line)
	_num(f, str(b), Vector2(48, mid + 22), 30, line)
	for i in b:
		var r := _cell(i)
		var w := r.size.x / COLS
		var col := Color("377a45") if _theirs.has(i) else chalk
		for c in _hit[i]:
			var x := r.position.x + w * int(c)
			for s in 3:                                # chalky, not solid
				draw_line(Vector2(x + w * s / 3.0 + 2, r.end.y - 5), Vector2(minf(x + w * s / 3.0 + 9, r.end.x - 3), r.position.y + 5), col, 3.0)
	draw_rect(bar(), line, false, 3.0)
	for i in range(1, b):
		draw_rect(Rect2(_cell(i).position.x - 1.5, bar().position.y, 3, bar().size.y), line)
	if has_focus():
		draw_rect(Rect2(3, 3, size.x - 6, size.y - 6), Color("f0bd4a"), false, 3.0)
	if note != "":
		var tf := get_theme_default_font()
		var ws := tf.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var at := Vector2(size.x - ws.x - 14, -9)           # on the ledge, off the drawing
		draw_rect(Rect2(at.x - 10, at.y - 15, ws.x + 20, 30), Color(ink, 0.86))
		draw_string(tf, at + Vector2(0, 5), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fdf8ea"))

func _num(f: Font, t: String, at: Vector2, px: int, c: Color) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(f, at + Vector2(-w.x * 0.5, px * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
