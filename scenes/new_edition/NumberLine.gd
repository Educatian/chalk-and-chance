extends Control
## New edition: a number line from 0 to 1 for the decimal lessons, in the place of the piece mat. Two
## markers you can drag, or step by one hundredth. It says where each marker stands, never which is right.
signal closed
signal lined_up
signal handled(x01: float)
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const PieceMat = preload("res://scenes/encounter/hands/PieceMat.gd")
const SETS := PieceMat.SETS             # so the stage can lay either tool on the desk
const SIZE := Vector2(928, 146)
const LEFT := 34.0
const LONG := 600.0
const LINE_Y := 84.0
const INK := Color("221a2c")
const TINTS := [Color("ee7f68"), Color("5bb8ae")]

var kind := "decimals"
var pieces: Array = []
var at := [0.0, 1.0]                    # the two markers, in steps of 0.01
var _held := -1
var _sel := 0

func setup(which: String) -> void:
	kind = which

func _ready() -> void:
	name = "NumberLine"
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	var back := UiKit.panel("board")
	back.size = SIZE
	back.show_behind_parent = true
	add_child(back)
	var x0 := LEFT + LONG + 40.0
	_tool("-", "One hundredth down", Vector2(x0, 42)).pressed.connect(step.bind(-1))
	_tool("+", "One hundredth up", Vector2(x0 + 72, 42)).pressed.connect(step.bind(1))
	var done := _tool("Done", "", Vector2(x0 + 152, 42))
	UiKit.style_primary(done, UiText.fs(13))
	done.size.x = 90
	done.pressed.connect(func(): closed.emit())

func _tool(text: String, tip: String, pos: Vector2) -> Button:
	var b := Hands.unlogged(Button.new())
	b.text = text
	b.tooltip_text = tip
	UiKit.style_button(b, UiText.fs(17))
	b.position = pos
	add_child(b)
	b.size = Vector2(66, 62)
	return b

func shown(i: int) -> String:
	return str(snappedf(at[i], 0.01))

func put(i: int, v: float) -> void:
	var to := clampf(snappedf(v, 0.01), 0.0, 1.0)
	_sel = i
	if is_equal_approx(to, at[i]):
		queue_redraw()
		return
	at[i] = to
	handled.emit((LEFT + LONG * to) / SIZE.x)
	if is_equal_approx(at[0], at[1]):
		Sfx.play("look")
		lined_up.emit()
	queue_redraw()

func step(by: int) -> void:
	put(_sel, at[_sel] + by * 0.01)
	Sfx.play("tick", -6.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and e.position.x < LEFT + LONG + 24.0:
			var v: float = (e.position.x - LEFT) / LONG
			_held = 0 if absf(v - at[0]) < absf(v - at[1]) else 1
			if is_equal_approx(at[0], at[1]):       # together: the lower half takes the lower marker
				_held = 0 if e.position.y < LINE_Y else 1
			grab_focus()
			put(_held, v)
		elif not e.pressed and _held >= 0:
			_held = -1
			Sfx.play("tock", -2.0)
			queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and _held >= 0:
		put(_held, (e.position.x - LEFT) / LONG)
		accept_event()
	elif e.is_action_pressed("ui_left", true):
		step(-1)
		accept_event()
	elif e.is_action_pressed("ui_right", true):
		step(1)
		accept_event()
	elif e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down"):
		_sel = 1 - _sel
		queue_redraw()
		accept_event()
	elif e.is_action_pressed("ui_cancel"):
		closed.emit()
		accept_event()

func _draw() -> void:
	var f := get_theme_default_font()
	draw_rect(Rect2(LEFT - 18, 14, LONG + 36, 118), Color("fff8e4"))
	draw_line(Vector2(LEFT, LINE_Y), Vector2(LEFT + LONG, LINE_Y), INK, 4.0)
	for i in 101:
		var x := roundf(LEFT + LONG * i / 100.0)
		var tall := 14.0 if i % 10 == 0 else (9.0 if i % 5 == 0 else 5.0)
		draw_line(Vector2(x, LINE_Y - tall), Vector2(x, LINE_Y + tall), INK if i % 5 == 0 else Color(INK, 0.45), 2.0)
		if i % 10 == 0:
			var t := str(i / 100.0) if i % 100 != 0 else str(i / 100)
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(13)).x
			draw_string(f, Vector2(x - w * 0.5, LINE_Y + 34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(13), INK)
	for i in 2:
		var x := roundf(LEFT + LONG * at[i])
		var up := i == 0
		var tip := Vector2(x, LINE_Y - 4 if up else LINE_Y + 4)
		var d := -1.0 if up else 1.0
		var c: Color = TINTS[i]
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-10, 16 * d), tip + Vector2(10, 16 * d)]), c)
		var t := shown(i)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(16)).x + 16
		var left := clampf(x - w * 0.5, LEFT - 16, LEFT + LONG + 16 - w)
		var tag := Rect2(left, tip.y + (-40.0 if up else 16.0), w, 24)
		draw_rect(tag, c)
		draw_rect(tag, Color("f5cf6b") if i == _sel and has_focus() else INK, false, 3.0 if i == _sel and has_focus() else 2.0)
		draw_string(f, tag.position + Vector2(8, 18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(16), INK)
