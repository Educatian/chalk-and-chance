extends Control
## Fraction (or tenths) pieces on a mat between you and the student: drag them out, line them up,
## cut one and see what fits. Two tracks of the same length, so 1/4 can sit right above 1/8.
## Nothing here is right or wrong: the mat only says how much is on each track, which is always
## true. Mouse, touch and keyboard. Presentation only; the scene reads nothing back but `pieces`.
signal closed
signal lined_up
signal handled(x01: float)            # a piece moved: where across the desk, 0 to 1
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const SIZE := Vector2(928, 146)
const LEFT := 16.0
const TRACK := 624.0
const LANE_H := 62.0
const LANE_Y := [7.0, 77.0]
const INK := Color("221a2c")
const SETS := {
	"fractions": {"units": 8, "sizes": [4, 2, 1], "names": ["1/2", "1/4", "1/8"], "cut": {4: 2, 2: 2}, "end": "1"},
	"decimals": {"units": 10, "sizes": [10, 2, 1], "names": ["0.5", "0.1", "0.05"], "cut": {10: 5, 2: 2}, "end": "0.5"},
}
const TINTS := [Color("ee7f68"), Color("f0bd4a"), Color("5bb8ae")]

var kind := "fractions"
var pieces: Array = []                # {n: units, lane, u: first unit, at: drawn x, pop}
var _set: Dictionary
var _unit := 78.0
var _held := {}                       # the piece in your hand
var _grab := Vector2.ZERO
var _hand := Vector2.ZERO
var _press := Vector2.ZERO
var _origin := {}
var _tilt := 0.0
var _from_stock := false
var _by_key := false
var _sel := -1
var _match := 0.0
var _matched := false
var _bits: Array = []
var _cut_btn: Button

func setup(which: String) -> void:
	kind = which
	_set = SETS[kind]
	_unit = TRACK / float(_set["units"])

func _ready() -> void:
	name = "PieceMat"
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var x0 := 714.0
	for i in 3:
		var b := _tool(str(_set["names"][i]), Vector2(x0 + i * 70.0, LANE_Y[0]))
		b.set_meta("sfx_silent", true)
		b.name = "Stock%d" % i
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, _chip(TINTS[i], st))
		b.button_down.connect(_stock_down.bind(i))
		b.pressed.connect(_stock_pressed.bind(i))
	_cut_btn = _tool("Cut", Vector2(x0, LANE_Y[1]))
	_cut_btn.pressed.connect(cut)
	_tool("Clear", Vector2(x0 + 70.0, LANE_Y[1])).pressed.connect(clear)
	var done := _tool("Done", Vector2(x0 + 140.0, LANE_Y[1]))
	UiKit.style_primary(done, UiText.fs(13))
	done.pressed.connect(func(): closed.emit())
	_refresh()

func _tool(text: String, at: Vector2) -> Button:
	var b := Hands.unlogged(Button.new())
	b.text = text
	b.clip_text = true
	UiKit.style_button(b, UiText.fs(13))
	b.position = at
	add_child(b)
	b.size = Vector2(66, LANE_H)
	return b

func _chip(c: Color, st: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c.lightened(0.12) if st == "hover" else (c.darkened(0.08) if st == "pressed" else c)
	s.border_color = Color("f5cf6b") if st == "focus" else INK
	s.set_border_width_all(4 if st == "focus" else 2)
	s.border_width_bottom = 6 if st != "pressed" else 3
	s.draw_center = st != "focus"
	return s

# --- what is on the mat ------------------------------------------------------------------------

func total(lane: int) -> int:
	var t := 0
	for p in pieces:
		if int(p["lane"]) == lane:
			t += int(p["n"])
	return t

## "2/8", "3/4", "0.45": how much the pieces on a track make together.
func amount(lane: int) -> String:
	var t := total(lane)
	if t == 0:
		return ""
	if kind == "decimals":
		return str(snappedf(t * 0.05, 0.01))
	var same := -1
	for p in pieces:
		if int(p["lane"]) == lane:
			same = int(p["n"]) if same in [-1, int(p["n"])] else 0
	var whole := int(_set["units"])
	if same > 0:
		return "%d/%d" % [t / same, whole / same]
	while t % 2 == 0 and whole % 2 == 0:
		t /= 2
		whole /= 2
	return "%d/%d" % [t, whole]

func _free(n: int, lane: int, want: float) -> int:
	var best := -1
	for u in range(0, int(_set["units"]) - n + 1):
		var ok := true
		for p in pieces:
			if int(p["lane"]) == lane and u < int(p["u"]) + int(p["n"]) and int(p["u"]) < u + n:
				ok = false
				break
		if ok and (best < 0 or absf(u - want) < absf(best - want)):
			best = u
	return best

func _flush(lane: int) -> bool:           # from the start of the track with no gaps
	var used := 0
	for p in pieces:
		if int(p["lane"]) == lane:
			used = maxi(used, int(p["u"]) + int(p["n"]))
	return used > 0 and used == total(lane)

func _changed() -> void:
	var now := total(0) == total(1) and _flush(0) and _flush(1)
	if now and not _matched:                # the ends line up
		Sfx.play("look", 1.0, 1.0)
		lined_up.emit()
		if Juice.motion_ok():
			_match = 0.0
			create_tween().tween_method(func(v: float): _match = v; queue_redraw(), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_match = 1.0
	elif not now:
		_match = 0.0
	_matched = now
	_refresh()

func _refresh() -> void:
	_cut_btn.disabled = _sel < 0 or _sel >= pieces.size() or not (_set["cut"] as Dictionary).has(int(pieces[_sel]["n"]))
	queue_redraw()

func clear() -> void:
	if pieces.is_empty():
		return
	pieces.clear()
	_sel = -1
	Sfx.play("cards", -2.0, 1.2)
	_changed()

## Cut the piece you last touched into equal parts, where it lies.
func cut() -> void:
	if _sel < 0 or _sel >= pieces.size():
		return
	var p: Dictionary = pieces[_sel]
	var parts := int((_set["cut"] as Dictionary).get(int(p["n"]), 0))
	if parts == 0:
		return
	var n := int(p["n"]) / parts
	pieces.remove_at(_sel)
	for i in parts:
		var q := {"n": n, "lane": p["lane"], "u": int(p["u"]) + i * n, "pop": 0.0, "nudge": (i - (parts - 1) * 0.5) * 12.0}
		pieces.append(q)
		_settle(q)
	_sel = pieces.size() - 1
	Sfx.play("snip")
	_dust(_rect(p).get_center(), 12)
	handled.emit((_rect(p).get_center().x) / SIZE.x)
	_changed()

func _put(n: int, lane: int, want: float) -> bool:
	var u := _free(n, lane, want)
	if u < 0:
		lane = 1 - lane
		u = _free(n, lane, want)
	if u < 0:
		return false
	var p := {"n": n, "lane": lane, "u": u, "pop": 0.0, "nudge": 0.0}
	pieces.append(p)
	_sel = pieces.size() - 1
	_settle(p)
	# The bigger the piece, the lower it lands.
	Sfx.play("tock", 2.0, {1: 1.25, 2: 1.0, 4: 0.8, 10: 0.7}.get(n, 1.0))
	_dust(Vector2(_rect(p).get_center().x, _rect(p).end.y - 4.0), 4 + n)
	handled.emit(_rect(p).get_center().x / SIZE.x)
	return true

func _settle(p: Dictionary) -> void:
	if not Juice.motion_ok():
		p["pop"] = 1.0
		p["nudge"] = 0.0
		return
	var tw := create_tween()
	tw.tween_method(func(v: float): p["pop"] = v; queue_redraw(), 0.0, 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float): p["nudge"] = v, float(p["nudge"]), 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _dust(at: Vector2, n: int) -> void:
	if not Juice.motion_ok():
		return
	for i in n:
		_bits.append({"at": at + Vector2(randf_range(-20, 20), 0), "v": Vector2(randf_range(-70, 70), randf_range(-120, -30)), "t": 0.0})

func _process(delta: float) -> void:
	if not _held.is_empty():
		_tilt = lerpf(_tilt, 0.0, minf(1.0, delta * 9.0))
		queue_redraw()
	if _bits.is_empty():
		return
	for b in _bits:
		b["t"] += delta
		b["v"].y += 320.0 * delta
		b["at"] += b["v"] * delta
	_bits = _bits.filter(func(b): return b["t"] < 0.5)
	queue_redraw()

# --- hands ----------------------------------------------------------------------------------------

func _rect(p: Dictionary) -> Rect2:
	return Rect2(LEFT + int(p["u"]) * _unit, LANE_Y[int(p["lane"])], int(p["n"]) * _unit, LANE_H)

func _piece_at(at: Vector2) -> int:
	for i in range(pieces.size() - 1, -1, -1):
		if _rect(pieces[i]).has_point(at):
			return i
	return -1

func _lift(i: int, at: Vector2) -> void:
	_origin = pieces[i].duplicate()
	_grab = at - _rect(pieces[i]).position
	_held = pieces[i]
	pieces.remove_at(i)
	_sel = -1
	_hand = at
	_press = at
	Sfx.play("lift")
	_changed()

func _stock_down(i: int) -> void:
	if not _held.is_empty() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	var n := int(_set["sizes"][i])
	_held = {"n": n, "lane": 0, "u": 0, "pop": 1.0, "nudge": 0.0}
	_origin = {}
	_grab = Vector2(n * _unit * 0.5, LANE_H * 0.5)
	_hand = get_local_mouse_position()
	_press = _hand
	_from_stock = true
	Sfx.play("lift")
	queue_redraw()

## A tap (or Enter) on a stock piece puts it at the end of the emptier track.
func _stock_pressed(i: int) -> void:
	if _from_stock:
		return                             # the mouse path finishes in _input
	_add(int(_set["sizes"][i]))

func _add(n: int) -> void:
	var lane := 0 if total(0) <= total(1) else 1
	if not _put(n, lane, 0.0):
		Sfx.play("dull", -3.0)
	_changed()

func _input(event: InputEvent) -> void:
	if not _from_stock:
		return
	if event is InputEventMouseMotion:
		_move_hand(get_local_mouse_position())
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var n := int(_held.get("n", 0))
		if _hand.distance_to(_press) < 14.0:
			_held = {}
			_add(n)
		else:
			_drop()
		(func(): _from_stock = false).call_deferred()

func _move_hand(to: Vector2) -> void:
	_tilt = clampf(_tilt + (to.x - _hand.x) * 0.004, -0.10, 0.10) if Juice.motion_ok() else 0.0
	_hand = to
	queue_redraw()

func _drop() -> void:
	if _held.is_empty():
		return
	var n := int(_held["n"])
	var corner := _hand - _grab
	var mid := corner + Vector2(n * _unit, LANE_H) * 0.5
	_held = {}
	_tilt = 0.0
	if mid.x > LEFT + TRACK + 30.0 or mid.y < -46.0:
		Sfx.play("lift", -2.0, 0.85)          # back to the pile
	elif not _put(n, 0 if mid.y < 73.0 else 1, (corner.x - LEFT) / _unit):
		if not _origin.is_empty():
			_put(n, int(_origin["lane"]), float(_origin["u"]))
	_changed()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _by_key:           # lifted by key, put down by hand
			_by_key = false
			_drop()
		elif event.pressed and _held.is_empty():
			var i := _piece_at(event.position)
			if i >= 0:
				_lift(i, event.position)
		elif not event.pressed and not _held.is_empty() and not _from_stock:
			_drop()
		accept_event()
	elif event is InputEventMouseMotion and not _held.is_empty() and not _by_key:
		_move_hand(event.position)
		accept_event()
	elif event is InputEventKey and event.pressed:
		if _key(event):
			accept_event()

func _unhandled_input(event: InputEvent) -> void:      # Esc, wherever the focus is
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _held.is_empty():
		closed.emit()
	else:
		_by_key = false
		_drop()

func _key(event: InputEvent) -> bool:
	var step := Vector2i(int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true)),
		int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true)))
	if _by_key and not _held.is_empty():
		if step != Vector2i.ZERO:
			_held["u"] = clampi(int(_held["u"]) + step.x, 0, int(_set["units"]) - int(_held["n"]))
			_held["lane"] = clampi(int(_held["lane"]) + step.y, 0, 1)
			_hand = _rect(_held).position + _grab - Vector2(0, 8)
			queue_redraw()
			return true
		if event.is_action_pressed("ui_accept"):
			_by_key = false
			_hand = _rect(_held).position + _grab
			_drop()
			return true
		return false
	if event.is_action_pressed("ui_accept") and _sel >= 0 and _sel < pieces.size():
		var r := _rect(pieces[_sel])
		_by_key = true
		_lift(_sel, r.position + r.size * 0.5)
		_hand.y -= 8.0
		return true
	if event.keycode == KEY_C:
		cut()
		return true
	if event.keycode in [KEY_DELETE] and _sel >= 0 and _sel < pieces.size():
		pieces.remove_at(_sel)
		_sel = -1
		Sfx.play("lift", -2.0, 0.85)
		_changed()
		return true
	if step == Vector2i.ZERO or pieces.is_empty():
		return false
	var order: Array = range(pieces.size())
	order.sort_custom(func(a, b): return [pieces[a]["lane"], pieces[a]["u"]] < [pieces[b]["lane"], pieces[b]["u"]])
	var k := order.find(_sel)
	if step.x > 0 and k == order.size() - 1:
		return false                           # on to the pile and the tools
	_sel = order[clampi(k + (step.x if step.x != 0 else step.y), 0, order.size() - 1)]
	_refresh()
	return true

# --- drawing --------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), INK)
	draw_rect(Rect2(2, 2, SIZE.x - 4, SIZE.y - 4), Color("2f6157"))
	draw_rect(Rect2(2, 2, SIZE.x - 4, 4), Color("3f7a6d"))
	var units := int(_set["units"])
	for l in 2:
		var y: float = LANE_Y[l]
		draw_rect(Rect2(LEFT - 4, y - 3, TRACK + 8, LANE_H + 6), Color("214a43"))
		draw_rect(Rect2(LEFT, y, TRACK, LANE_H), Color("28564d"))
		for u in range(1, units):
			var major := u % maxi(1, units / 4) == 0 if kind == "fractions" else u % 2 == 0
			for k in (8 if major else 4):
				draw_rect(Rect2(LEFT + u * _unit - 1, y + k * 8 + (2 if major else 14), 2, 4), Color(1, 1, 1, 0.20 if major else 0.12))
	var f := UiKit.pixel_font()
	if pieces.is_empty() and _held.is_empty():
		var r := Rect2(LEFT + 6, LANE_Y[0] + 6, 2 * _unit - 12, LANE_H - 12)
		draw_rect(r, Color(1, 1, 1, 0.35), false, 2.0)
		_text(f, tr("Drag here"), r.get_center(), 14, Color(1, 1, 1, 0.75))
	if not _held.is_empty():                   # where it will land
		var n := int(_held["n"])
		var corner := _hand - _grab
		var lane := 0 if corner.y + LANE_H * 0.5 < 73.0 else 1
		var u := _free(n, lane, (corner.x - LEFT) / _unit)
		if u >= 0 and corner.x + n * _unit * 0.5 < LEFT + TRACK + 30.0 and corner.y > -80.0:
			draw_rect(Rect2(LEFT + u * _unit + 2, LANE_Y[lane] + 2, n * _unit - 4, LANE_H - 4), Color(1, 1, 1, 0.55), false, 2.0)
	for i in pieces.size():
		_piece(pieces[i], _rect(pieces[i]), i == _sel, 1.0 + 0.10 * (1.0 - float(pieces[i]["pop"])))
	for l in 2:
		var a := amount(l)
		if a != "":
			_number(f, a, Vector2(676, LANE_Y[l] + LANE_H * 0.5), Color("f7f1dd"))
	if _match > 0.0:                            # both tracks end at the same place
		var x := LEFT + total(0) * _unit
		for k in int(17 * clampf(_match, 0.0, 1.0)):
			draw_rect(Rect2(x - 2, 4 + k * 8, 4, 5), Color("fff8e4"))
	for b in _bits:
		draw_rect(Rect2((b["at"] as Vector2).snapped(Vector2(2, 2)), Vector2(4, 4)), Color(1.0, 0.97, 0.88, 0.9 * (1.0 - b["t"] / 0.5)))
	if not _held.is_empty():
		var n := int(_held["n"])
		var r := Rect2(_hand - _grab - Vector2(0, 6), Vector2(n * _unit, LANE_H))
		draw_set_transform(r.get_center(), _tilt, Vector2.ONE * 1.05)
		var local := Rect2(-r.size * 0.5, r.size)
		draw_rect(Rect2(local.position + Vector2(6, 14), local.size), Color(0, 0, 0, 0.28))
		_piece(_held, local, true, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if has_focus() and _sel < 0 and _held.is_empty():
		draw_rect(Rect2(LEFT - 4, 4, TRACK + 8, SIZE.y - 8), Color("f5cf6b"), false, 3.0)

func _piece(p: Dictionary, r: Rect2, lit: bool, grow: float) -> void:
	var c: Color = TINTS[(_set["sizes"] as Array).find(int(p["n"]))]
	r.position.x += float(p.get("nudge", 0.0))
	r = r.grow_individual(-1, -2 + (grow - 1.0) * 20.0, -1, -2 + (grow - 1.0) * 20.0)
	draw_rect(r, INK)
	var q := r.grow(-3)
	draw_rect(q, c)
	draw_rect(Rect2(q.position, Vector2(q.size.x, 5)), c.lightened(0.35))
	draw_rect(Rect2(q.position.x, q.end.y - 8, q.size.x, 8), c.darkened(0.22))
	if lit:
		draw_rect(r.grow(1), Color("fff8e4"), false, 3.0)
	_number(UiKit.pixel_font(), str(_set["names"][(_set["sizes"] as Array).find(int(p["n"]))]), q.get_center() - Vector2(0, 2), INK)

## Fractions are written the way they are on the board: one number over the other.
func _number(f: Font, t: String, mid: Vector2, c: Color) -> void:
	if not t.contains("/"):
		_text(f, t, mid, 18, c)
		return
	_text(f, t.get_slice("/", 0), mid - Vector2(0, 11), 18, c)
	draw_rect(Rect2(mid.x - 9, mid.y - 1, 18, 2), c)
	_text(f, t.get_slice("/", 1), mid + Vector2(0, 12), 18, c)

func _text(f: Font, t: String, mid: Vector2, px: int, c: Color) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(f, (mid + Vector2(-w.x * 0.5, f.get_ascent(px) * 0.5 - f.get_descent(px) * 0.4)).round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
