extends Control
## The board, close up, for the two moves that write on it.
## Present: shade the bar for the next part. Any cells will do, because 3 of 4 equal parts is 3/4
## wherever they are. Repair: wipe the last figure off and show the same fraction another way, as
## a point on a number line (or as a bar, if a line is what you wiped).
## Drag, tap or use the keys, then put it up. The scene makes the ordinary move; how the drawing was
## done changes nothing.
signal closed
signal drawn(cells: Array)
signal cell_done
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const SIZE := Vector2(928, 204)
const BAR := Rect2(120, 34, 704, 136)
const TW := 352                       # the drawing surface, 2 px a texel
const TH := 68
const FULL := 0.28                    # this much chalk and the cell counts as shaded
const INK := Color("221a2c")

const ERASER := preload("res://assets/v3/ui/eraser.png")

var a := 1
var b := 2
var kr := false
var done: Array = []                  # cells shaded, in the order they were
var _img: Image
var _tex: ImageTexture
var _cover: Array = []
var _auto := {}                       # cell -> 0..1, a tap or a key shades it for you
var _pen := Vector2(-1, -1)
var _travel := 0.0
var _down := false
var _tapped := -1
var _cur := 0
var _keys := false
var stage := "bar"                    # "wipe", then "bar" or "line"
var _then := "bar"
var _mark := -1                       # where the point stands on the line, in parts
var _left := 1.0                      # how much of the old figure is still there
var _whole := 1.0
var _sweep := -1.0                    # a tap or a key wipes it for you
var _up: Button
var _how: Label                       # what still has to be done before it can go up
var _pop := {}
var _dust: Array = []
var _heard := 0.0
var _ground: Color
var _chalk: Color
var _tool_tex: Texture2D

func setup(frac: Array, korean: bool, ink: Color, old: Image = null, then := "bar") -> void:
	a = int(frac[0])
	b = int(frac[1])
	kr = korean
	_ground = Color("2f6157") if kr else Color("f4f4ee")
	_chalk = ink
	_tool_tex = load("res://assets/v3/ui/%s.png" % ("chalk" if kr else "marker"))
	_then = then
	_blank()
	if old == null:
		return
	stage = "wipe"                       # the figure that is on the board now, larger
	old.resize(old.get_width() * 2, old.get_height() * 2, Image.INTERPOLATE_NEAREST)
	_img.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i((TW - old.get_width()) / 2, (TH - old.get_height()) / 2))
	_tex.update(_img)
	_whole = 0.0
	for y in TH:
		for x in TW:
			_whole += 1.0 if _img.get_pixel(x, y).a > 0.0 else 0.0
	_whole = maxf(1.0, _whole)
	_left = _whole

func _blank() -> void:
	_img = Image.create(TW, TH, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)
	_cover = []
	for i in b:
		_cover.append(0)
	done = []
	_auto = {}
	_mark = -1

func _ready() -> void:
	name = "ChalkBar"
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for d in [["Put it up", 5.0, put_up], ["Clear", 71.0, clear], ["Close", 137.0, func(): closed.emit()]]:
		var t := Hands.unlogged(Button.new())
		t.text = d[0]
		t.clip_text = true
		UiKit.style_button(t, UiText.fs(13))
		t.position = Vector2(838, d[1])
		t.pressed.connect(d[2])
		add_child(t)
		t.size = Vector2(78, 62)
		if _up == null:
			_up = t
			UiKit.style_primary(t, 12)      # "Put it up" does not fit larger
			t.size = Vector2(78, 62)
	_how = Label.new()
	_how.position = Vector2(BAR.position.x, BAR.end.y + 4)
	_how.size = Vector2(BAR.size.x, 24)
	_how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_how.add_theme_font_size_override("font_size", UiText.fs(13))
	_how.add_theme_color_override("font_color", _chalk)
	add_child(_how)
	_ready_up()

## It can go up once what you drew is the fraction in front of you.
func _is_it() -> bool:
	return stage == "bar" and done.size() == a and _auto.is_empty() or stage == "line" and _mark == a

func _ready_up() -> void:
	if _up == null:
		return
	_how.visible = stage in ["bar", "line"]
	_how.text = tr("That's it. Put it up.") if _is_it() else (tr("Shade %d of the %d parts all the way, then put it up.") if stage == "bar" else tr("Set the point at %d/%d, then put it up.")) % [a, b]
	var was := _up.disabled
	_up.disabled = not _is_it()
	if was and not _up.disabled:
		Sfx.play("look", 0.0, 1.1)
		if _keys:
			_up.grab_focus()

func put_up() -> void:
	if not _is_it():
		return
	var out := done.duplicate()
	out.sort()
	drawn.emit(out if stage == "bar" else [a])

func clear() -> void:
	if stage == "wipe":
		return
	Sfx.play("wipe", -4.0, 1.1)
	_blank()
	_ready_up()
	grab_focus()
	queue_redraw()

# --- the cells ------------------------------------------------------------------------------------

func _x(i: int) -> int:                # left edge of a cell, in texels
	return i * TW / b

func _cell_at(at: Vector2) -> int:
	if not BAR.grow(8).has_point(at):
		return -1
	var tx := clampi(int((at.x - BAR.position.x) / 2.0), 0, TW - 1)
	for i in b:
		if tx < _x(i + 1):
			return i
	return b - 1

func _stamp(c: int, x: int, y: int) -> void:       # a rough, chalky dab that keeps to its cell
	for j in range(-4, 5):
		for i in range(-4, 5):
			if i * i + j * j > 18 or (i * 7 + j * 13 + x * 3 + y * 5) % 5 == 0:
				continue
			var px := x + i
			var py := y + j
			if px <= _x(c) + 1 or px >= _x(c + 1) - 1 or py <= 1 or py >= TH - 2:
				continue
			if _img.get_pixel(px, py).a == 0.0:
				_img.set_pixel(px, py, _chalk)
				_cover[c] += 1

func _stroke(from: Vector2, to: Vector2) -> void:
	var c := _cell_at(to)
	if c < 0 or c in done:
		return
	var n := maxi(1, int(from.distance_to(to) / 5.0))
	for k in n:
		var q := (from.lerp(to, float(k + 1) / n) - BAR.position) / 2.0
		_stamp(c, int(q.x), int(q.y))
	_tex.update(_img)
	_heard -= from.distance_to(to)
	if _heard <= 0.0:
		_heard = 90.0
		Sfx.play("tock", -9.0, randf_range(1.7, 2.2))
	if Juice.motion_ok() and randf() < 0.5:
		_dust.append({"at": to, "v": Vector2(randf_range(-20, 20), randf_range(10, 40)), "t": 0.0})
	_check(c)

func _check(c: int) -> void:
	var area := (_x(c + 1) - _x(c) - 3) * (TH - 4)
	if c in done or float(_cover[c]) < area * FULL:
		return
	done.append(c)
	_auto.erase(c)
	for y in range(3, TH - 3):              # the gaps fill in
		for x in range(_x(c) + 3, _x(c + 1) - 2):
			if (x * 5 + y * 3) % 7 != 0:
				_img.set_pixel(x, y, _chalk)
	_tex.update(_img)
	_pop[c] = 1.0
	Sfx.play("tock", 2.0, 0.9 + 0.09 * done.size())
	cell_done.emit()
	_ready_up()

func _wipe(c: int) -> void:
	_img.fill_rect(Rect2i(_x(c), 0, _x(c + 1) - _x(c), TH), Color(0, 0, 0, 0))
	_cover[c] = 0
	_auto.erase(c)
	done.erase(c)

func _toggle(c: int) -> void:              # a tap or Enter: shade it, or rub it out again
	if c < 0:
		return
	if c in done:
		_wipe(c)
		_tex.update(_img)
		Sfx.play("wipe", -5.0, 1.3)
		_ready_up()
	elif not _auto.has(c):
		if Juice.motion_ok():
			_auto[c] = 0.0
			Sfx.play("chalk_b", -4.0, 1.5)
		else:
			_cover[c] = TW * TH
			_check(c)
	queue_redraw()

# --- wiping, and the number line --------------------------------------------------------------------

func _rub(from: Vector2, to: Vector2) -> void:
	var n := maxi(1, int(from.distance_to(to) / 12.0))
	for k in n:
		var q := (from.lerp(to, float(k + 1) / n) - BAR.position) / 2.0
		for y in range(maxi(0, int(q.y) - 13), mini(TH, int(q.y) + 13)):
			for x in range(maxi(0, int(q.x) - 9), mini(TW, int(q.x) + 9)):
				if _img.get_pixel(x, y).a > 0.0:
					_img.set_pixel(x, y, Color(0, 0, 0, 0))
					_left -= 1.0
					if Juice.motion_ok() and randf() < 0.05:
						_dust.append({"at": BAR.position + Vector2(x, y) * 2.0, "v": Vector2(randf_range(-20, 20), randf_range(0, 30)), "t": 0.0})
	_tex.update(_img)
	_heard -= from.distance_to(to)
	if _heard <= 0.0:
		_heard = 170.0
		Sfx.play("wipe", -6.0, randf_range(1.1, 1.35))
	queue_redraw()
	if _left <= _whole * 0.25:
		_sweep = -1.0
		_blank()
		stage = _then
		_down = false
		cell_done.emit()
		_ready_up()

func _tick_x(i: int) -> float:
	return BAR.position.x + 22.0 + (BAR.size.x - 44.0) * i / b

func _set_mark(i: int) -> void:
	i = clampi(i, 0, b)
	if i == _mark:
		return
	_mark = i
	Sfx.play("tock", 0.0, 0.85 + 0.6 * i / b)
	_ready_up()
	queue_redraw()

func _mark_at(x: float) -> void:
	_set_mark(roundi((x - _tick_x(0)) / (_tick_x(1) - _tick_x(0))))

func _process(delta: float) -> void:
	var busy := false
	if _sweep >= 0.0:
		busy = true
		var s0 := _sweep
		_sweep = minf(1.0, _sweep + delta / 0.4)
		var at := func(t: float): return BAR.position + Vector2(BAR.size.x * (0.3 + 0.4 * t), BAR.size.y * (0.5 + 0.34 * sin(t * 30.0)))
		for k in 8:
			if stage == "wipe":
				_rub(at.call(lerpf(s0, _sweep, k / 8.0)), at.call(lerpf(s0, _sweep, (k + 1) / 8.0)))
		if _sweep >= 1.0 and stage == "wipe":
			_left = 0.0
			_rub(BAR.position, BAR.position)
	for c in _auto.keys():
		busy = true
		var t0: float = _auto[c]
		var t1 := minf(1.0, t0 + delta / 0.26)
		_auto[c] = t1
		for k in 12:
			var t := lerpf(t0, t1, (k + 1) / 12.0)
			var w := _x(c + 1) - _x(c)
			_stamp(c, _x(c) + int(w * t), int(TH * (0.5 + 0.42 * sin(t * 26.0))))
		_tex.update(_img)
		if t1 >= 1.0:
			_cover[c] = TW * TH
			_check(c)
	for c in _pop.keys():
		busy = true
		_pop[c] = maxf(0.0, _pop[c] - delta * 5.0)
		if _pop[c] == 0.0:
			_pop.erase(c)
	if not _dust.is_empty():
		busy = true
		for d in _dust:
			d["t"] += delta
			d["v"].y += 200.0 * delta
			d["at"] += d["v"] * delta
		_dust = _dust.filter(func(d): return d["t"] < 0.6)
	if busy or _down:
		queue_redraw()

# --- hands ------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_keys = false
		if event.pressed:
			_down = true
			_travel = 0.0
			_pen = event.position
			_tapped = _cell_at(event.position)
			if stage == "line" and BAR.grow(10).has_point(_pen):
				_mark_at(_pen.x)
		elif _down:
			_down = false
			if _travel < 12.0:
				_act(_tapped)
		queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion:
		var was := _pen
		_pen = event.position
		if _down:
			_travel += was.distance_to(_pen)
			if stage == "line":
				_mark_at(_pen.x)
			elif stage == "wipe":
				_rub(was, _pen)
			elif _travel >= 12.0:
				_stroke(was, _pen)
		queue_redraw()
	elif event is InputEventKey and event.pressed:
		var dx := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
		if dx != 0 and stage == "line":
			_keys = true
			_set_mark(maxi(0, _mark + dx))
			accept_event()
		elif dx != 0 and stage == "bar" and not (dx > 0 and _keys and _cur == b - 1):    # past the last cell: on to the buttons
			_cur = clampi(_cur + (dx if _keys else 0), 0, b - 1)
			_keys = true
			queue_redraw()
			accept_event()
		elif event.is_action_pressed("ui_accept"):
			_keys = true
			_act(_cur)
			accept_event()

func _act(c: int) -> void:               # a tap, or Enter
	if stage == "wipe":
		if _sweep < 0.0 and (c >= 0 or _keys):
			_sweep = 0.0
			if not Juice.motion_ok():
				_left = 0.0
				_rub(BAR.position, BAR.position)
	elif stage == "bar":
		_toggle(c)

func _unhandled_input(event: InputEvent) -> void:      # wherever the focus is
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()

# --- drawing ---------------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), INK)
	draw_rect(Rect2(3, 3, SIZE.x - 6, SIZE.y - 6), Color("a0703f") if kr else Color("c3c8cf"))
	draw_rect(Rect2(10, 10, SIZE.x - 20, SIZE.y - 20), _ground)
	var line := Color("f7f1dd") if kr else Color("31437a")
	var f := UiKit.pixel_font()
	_text(f, str(a), Vector2(66, 72), 46, line)
	draw_rect(Rect2(42, 99, 48, 5), line)
	_text(f, str(b), Vector2(66, 136), 46, line)
	if _is_it():
		draw_rect(Rect2(34, 170, 64, 5), _chalk)
	draw_texture_rect(_tex, BAR, false)
	if stage != "bar":
		if stage == "line":
			_draw_line_stage(f, line)
		elif _left == _whole and _sweep < 0.0:
			_text(f, tr("Drag to wipe it off" if InputFeel.is_touch() else "Drag to wipe it off, or press Enter"), Vector2(BAR.position.x + (90 if InputFeel.is_touch() else 150), BAR.get_center().y), 14, Color(line, 0.7))
		_draw_loose(line)
		return
	draw_rect(BAR, line, false, 4.0)
	for i in range(1, b):
		draw_rect(Rect2(BAR.position.x + _x(i) * 2 - 2, BAR.position.y, 4, BAR.size.y), line)
	for c in _pop:
		var r := _cell_rect(c).grow(8.0 * float(_pop[c]) if Juice.motion_ok() else 0.0)
		draw_rect(r, Color(_chalk, 0.8 * float(_pop[c])), false, 4.0)
	if has_focus() and _keys:
		draw_rect(_cell_rect(_cur).grow(3), Color("f5cf6b") if kr else Color("d9901e"), false, 5.0)
	if done.is_empty() and _auto.is_empty() and not _down:
		_text(f, tr("Drag"), _cell_rect(0).get_center(), 14, Color(line, 0.7))
	_draw_loose(line)

func _draw_line_stage(f: Font, line: Color) -> void:
	var y := BAR.get_center().y + 14.0
	draw_rect(Rect2(_tick_x(0) - 2, y - 3, _tick_x(b) - _tick_x(0) + 4, 6), line)
	for i in b + 1:
		var tall := 22.0 if i == 0 or i == b else 13.0
		draw_rect(Rect2(_tick_x(i) - 2, y - tall, 4, tall * 2), line)
	_text(f, "0", Vector2(_tick_x(0), y + 40), 22, line)
	_text(f, "1", Vector2(_tick_x(b), y + 40), 22, line)
	if _mark < 0:
		_text(f, tr("Drag the point along the line"), Vector2(_tick_x(0) + 150, y - 34), 14, Color(line, 0.7))
		return
	var x := _tick_x(_mark)
	draw_rect(Rect2(_tick_x(0), y - 6, x - _tick_x(0), 12), _chalk)     # how far from 0
	draw_circle(Vector2(x, y), 13.0, _ground)
	draw_circle(Vector2(x, y), 10.0, _chalk)
	if _mark > 0:                                                        # what that point is, right or not
		_text(f, str(_mark), Vector2(x, y - 62), 22, line)
		draw_rect(Rect2(x - 11, y - 49, 22, 3), line)
		_text(f, str(b), Vector2(x, y - 33), 22, line)
	if has_focus() and _keys:
		draw_arc(Vector2(x, y), 17.0, 0.0, TAU, 32, Color("f5cf6b") if kr else Color("d9901e"), 4.0)

func _draw_loose(_line: Color) -> void:
	for d in _dust:
		draw_rect(Rect2((d["at"] as Vector2).snapped(Vector2(2, 2)), Vector2(4, 4)), Color(_chalk, 0.8 * (1.0 - d["t"] / 0.6)))
	if stage != "line" and _pen.x >= 0.0 and not _keys and BAR.grow(20).has_point(_pen):
		draw_texture_rect(ERASER if stage == "wipe" else _tool_tex, Rect2(_pen + (Vector2(-6, -46) if _down else Vector2(-2, -54)), Vector2(52, 52)), false)

func _cell_rect(i: int) -> Rect2:
	return Rect2(BAR.position.x + _x(i) * 2, BAR.position.y, (_x(i + 1) - _x(i)) * 2, BAR.size.y)

func _text(f: Font, t: String, mid: Vector2, px: float, c: Color) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px))
	draw_string(f, (mid + Vector2(-w.x * 0.5, f.get_ascent(int(px)) * 0.5 - f.get_descent(int(px)) * 0.4)).round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), c)
