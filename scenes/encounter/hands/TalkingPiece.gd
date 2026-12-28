extends Control
## The talking piece: whoever holds it speaks. It waits on your side of the table; slide or toss it
## to a student and it goes round from them, hand to hand, so everyone gets a turn. That is the
## ordinary Redistribute move, and it is the same move whoever you start with. Nobody is
## pointed out as the one to choose.
signal passed(who: int)
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const Dust = preload("res://scripts/Dust.gd")
const HOME := Vector2(866, 198)
const BOX := Vector2(76, 76)
const TEX := preload("res://assets/v3/ui/talking_piece.png")

var row_of: Callable                   # the class at the table, whichever is set just now
var can_pass: Callable                     # false while the table is busy or finished
var _at := HOME + BOX * 0.5            # middle of the piece on the 960 page
var _held := false
var _by_key := false
var _press := Vector2.ZERO
var _speed := Vector2.ZERO
var _spin := 0.0
var _moved_ms := 0
var _lift := 0.0
var _aim := -1
var _tw: Tween

func _ready() -> void:
	name = "TalkingPiece"
	position = HOME
	size = BOX
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_entered.connect(queue_redraw)
	focus_exited.connect(func(): put_down())

func _spots() -> Array:
	var row = row_of.call()
	return row.spots if row != null and is_instance_valid(row) else []

func _seat(i: int) -> Vector2:
	var s: Dictionary = _spots()[i]
	return Vector2(float(s["x"]), float(s["foot"]) - 62.0)

func _light(i: int) -> void:
	if i == _aim:
		return
	_aim = i
	var row = row_of.call()
	if row != null and is_instance_valid(row):
		row.select(i)

## Who it would reach from here: the nearest student, once it has left your side of the table.
func _reach(at: Vector2) -> int:
	var spots := _spots()
	if at.distance_to(HOME + BOX * 0.5) < 60.0 or at.y > 330.0:
		return -1
	var best := -1
	for i in spots.size():
		if best < 0 or absf(float(spots[i]["x"]) - at.x) < absf(float(spots[best]["x"]) - at.x):
			best = i
	return best

func pick_up() -> void:                 # by key: it hovers, arrows choose, Enter passes
	if _spots().is_empty() or not is_visible_in_tree() or not can_pass.call():
		return
	_stop()
	_at = HOME + BOX * 0.5
	_by_key = true
	_lift = 8.0
	Sfx.play("lift")
	grab_focus()
	_light(_spots().size() - 1)
	queue_redraw()

func put_down() -> void:
	if _by_key or _held:
		_by_key = false
		_held = false
		_light(-1)
		_go_home()
	queue_redraw()

func _stop() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_spin = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_stop()
		_by_key = false
		_held = true
		_press = _mouse()
		_speed = Vector2.ZERO
		_lift = 10.0
		Sfx.play("lift")
		accept_event()
		queue_redraw()
	elif event is InputEventKey and event.pressed:
		if not _by_key:
			if event.is_action_pressed("ui_accept"):
				pick_up()
				accept_event()
			return
		var dx := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
		if dx != 0:
			_light(clampi(_aim + dx, 0, _spots().size() - 1))
			Sfx.play("lift", -8.0, 1.3)
			queue_redraw()
		elif event.is_action_pressed("ui_accept"):
			_by_key = false
			_throw(_aim)
		elif event.is_action_pressed("ui_cancel"):
			put_down()
		else:
			return
		accept_event()

func _mouse() -> Vector2:               # on the 960 page
	return (get_parent() as CanvasItem).get_local_mouse_position()

func _input(event: InputEvent) -> void:
	if _by_key and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var at := _mouse()                     # in your hand after a tap: a tap on a student passes it
		if not Rect2(position, size).has_point(at) and at.y < 276.0:
			_by_key = false
			_throw(_reach(at))
			get_viewport().set_input_as_handled()
		return
	if not _held:
		return
	if event is InputEventMouseMotion:
		var to := _mouse()
		_speed = _speed.lerp(to - _at, 0.5)
		_moved_ms = Time.get_ticks_msec()
		_spin = clampf(_speed.x * 0.02, -0.4, 0.4) if Juice.motion_ok() else 0.0
		_at = to
		_light(_reach(_at))
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_held = false
		get_viewport().set_input_as_handled()
		if _mouse().distance_to(_press) < 10.0:      # only a tap: it is in your hand, now tap a student
			_by_key = true
			grab_focus()
			_at = HOME + BOX * 0.5
			queue_redraw()
			return
		var flick := _speed * 6.0 if Time.get_ticks_msec() - _moved_ms < 50 else Vector2.ZERO
		var who := _reach(_at)                # let go over a student: that one, however fast it came
		if who < 0:
			who = _reach(_at + flick)         # a flick from your side carries on the way it was going
		if who < 0:
			_light(-1)
			_go_home()
		else:
			_throw(who)

func _throw(who: int) -> void:
	if who < 0 or who >= _spots().size() or not can_pass.call():
		_light(-1)
		_go_home()
		return
	_light(who)
	Sfx.play("toss")
	if not Juice.motion_ok():
		_land(who)
		_light(-1)
		_at = HOME + BOX * 0.5
		queue_redraw()
		return
	_stop()
	_tw = create_tween()
	_hop(_at, _seat(who), 0.17, 46.0)
	_tw.tween_callback(_land.bind(who))
	var n := _spots().size()                   # then on round the table, and back to you
	var from := who
	for k in range(1, n):
		var to := (who + k) % n
		_tw.tween_interval(0.13)
		_hop(_seat(from), _seat(to), 0.17, 26.0 + 10.0 * absi(to - from))
		_tw.tween_callback(_take.bind(to, 1.0 + 0.1 * k))
		from = to
	_tw.tween_interval(0.16)
	_tw.tween_callback(func(): _light(-1))
	_hop(_seat(from), HOME + BOX * 0.5, 0.24, 40.0)
	_tw.tween_callback(func(): Sfx.play("tock", -4.0, 0.8); _spin = 0.0; _lift = 0.0; queue_redraw())

## Another move was made while it was going round: it comes straight back.
func recall() -> void:
	if _tw != null and _tw.is_valid() and _tw.is_running():
		_light(-1)
		_go_home()

func _hop(from: Vector2, to: Vector2, secs: float, high: float) -> void:
	_tw.tween_method(func(t: float):
		_at = from.lerp(to, t)
		_lift = sin(t * PI) * high
		_spin = t * TAU * signf(to.x - from.x)
		queue_redraw(), 0.0, 1.0, secs)

func _land(who: int) -> void:
	_take(who, 1.0)
	Dust.burst(get_parent(), _seat(who) + Vector2(0, 18), 10, 0, 30.0, 45.0)      # on the tabletop, never up at a chin
	passed.emit(who)

func _take(who: int, pitch: float) -> void:
	var row = row_of.call()
	if row == null or not is_instance_valid(row) or who >= row.spots.size():
		return
	Sfx.play("tock", 1.0, pitch)
	_light(who)
	row.react(who, "thinking")

func _go_home() -> void:
	_stop()
	if not Juice.motion_ok():
		_at = HOME + BOX * 0.5
		_lift = 0.0
		queue_redraw()
		return
	_tw = create_tween()
	_hop(_at, HOME + BOX * 0.5, 0.18, 14.0)
	_tw.tween_callback(func(): _spin = 0.0; _lift = 0.0; queue_redraw())

func _draw() -> void:
	var mid := _at - position
	var f := UiKit.pixel_font()
	if not _held and _at.distance_to(HOME + BOX * 0.5) < 2.0:
		var t := tr("Pass it" if not _by_key else "To whom?")
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_rect(Rect2(38 - w * 0.5 - 5, 58, w + 10, 18), Color("221a2c"))
		draw_string(f, Vector2(roundf(38 - w * 0.5), 72), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fdf8ea"))
		if _by_key:                              # in hand: an arc to the student it would go to
			var to := _seat(_aim) - position if _aim >= 0 else mid
			for k in 9:
				var q := mid.lerp(to, (k + 1) / 10.0) - Vector2(0, sin((k + 1) / 10.0 * PI) * 40.0)
				draw_rect(Rect2(q.snapped(Vector2(2, 2)) - Vector2(3, 3), Vector2(6, 6)), Color("fff8e4"))
		mid.y -= 10.0
	draw_set_transform(mid + Vector2(0, 22), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 26.0 - _lift * 0.12, Color(0.08, 0.05, 0.14, 0.30))
	draw_set_transform(mid - Vector2(0, _lift), _spin, Vector2.ONE)
	draw_texture_rect(TEX, Rect2(-28, -28, 56, 56), false)
	draw_set_transform(Vector2.ZERO)
	if has_focus():
		draw_arc(mid - Vector2(0, _lift - 1), 31.0, 0.0, TAU, 40, Color("f5cf6b"), 3.0)
