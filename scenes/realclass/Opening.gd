extends Control
## Before the bell: pick two of three agreements, then do each one by hand. What they change later
## is in ReturnModel; how much is in tuning.json. Nothing here can go wrong or be marked.
signal finished(picked: Array)
const Lines = preload("res://scripts/realclass/Lines.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const RoomView = preload("res://scenes/realclass/RoomView.gd")
const ALL := ["door", "signal", "token"]
const PIC := {"door": "rc_job", "signal": "rc_signal", "token": "talking_piece"}
const PAD := Rect2(8, 420, 944, 112)
const HOME := Vector2(480, 476)

var picked: Array = []
var stage := ""                           # which one you are doing now
var ready_to_use := false                 # the thing on the ledge can be used
var _host: Control
var _room: Node2D
var _menu: Control
var _cards := {}
var _go: Button
var _pad: Control
var _tex: Texture2D
var _item := HOME
var _held := false
var _from := Vector2.ZERO
var _note: Label
signal _used(at: Vector2)

func build(host: Control, room: Node2D) -> void:
	_host = host
	_room = room
	size = UiText.DESIGN
	mouse_filter = MOUSE_FILTER_IGNORE
	_menu = Control.new()
	_menu.size = size
	_menu.set_meta("card", true)          # the keys stay on it (FocusKeys)
	add_child(_menu)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.12, 0.80)
	dim.position = Vector2(-400, 0)
	dim.size = Vector2(1760, 1200)
	_menu.add_child(dim)
	var paper := UiKit.panel("paper")
	var tall := 338.0 if GameState.ui_font_delta() > 0 else 262.0      # large text needs the longer card
	var top := 432.0 - tall - 34.0
	paper.position = Vector2(106, top - 54.0)
	paper.size = Vector2(848, 532.0 - (top - 54.0))
	_menu.add_child(paper)
	var h: Label = _host._label(Lines.say("open_head"), Rect2(136, top - 34.0, 750, 30), 20, Color("221a2c"), _menu)
	h.add_theme_font_override("font", UiKit.pixel_font())
	for i in ALL.size():
		_card(ALL[i], Rect2(136 + i * 266, top + 6.0, 256, tall))
	_go = _host._button(Lines.say("open_go"), Rect2(692, 418, 230, 62), _start, true, _menu)
	_go.name = "Go"
	_go.disabled = true
	(_cards["door"] as Button).grab_focus()

func _card(id: String, r: Rect2) -> void:
	var b: Button = _host._button("", r, _toggle.bind(id), false, _menu)
	b.name = "Pick_" + id
	b.tooltip_text = Lines.say("a_" + id)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/v3/ui/%s.png" % ("rc_door" if id == "door" else PIC[id]))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(pic)
	pic.position = Vector2(r.size.x * 0.5 - 60, 14)
	pic.size = Vector2(120, 96)
	var t: Label = _host._label(Lines.say("a_" + id), Rect2(12, 118, r.size.x - 24, 24), 17, Color("221a2c"), b)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_host._label(Lines.say("a_%s_d" % id), Rect2(18, 152, r.size.x - 36, 150), 14, Color("3a2a3a"), b)
	var tick := Control.new()                    # a pencil ring round the ones you chose
	tick.name = "Tick"
	tick.mouse_filter = MOUSE_FILTER_IGNORE
	tick.size = r.size
	tick.draw.connect(func():
		tick.draw_rect(Rect2(5, 5, r.size.x - 10, r.size.y - 10), Color("2b8288"), false, 5.0)
		tick.draw_rect(Rect2(r.size.x - 44, 10, 34, 34), Color("2b8288"))
		tick.draw_polyline(PackedVector2Array([Vector2(r.size.x - 37, 27), Vector2(r.size.x - 30, 35), Vector2(r.size.x - 17, 18)]), Color("fdf8ea"), 5.0))
	tick.hide()
	b.add_child(tick)
	_cards[id] = b

func _toggle(id: String) -> void:
	if id in picked:
		picked.erase(id)
	else:
		if picked.size() == 2:                   # a third choice takes the place of the older one
			picked.pop_front()
		picked.append(id)
	for k in _cards:
		(_cards[k].get_node("Tick") as Control).visible = k in picked
	Sfx.play("tock", -4.0)
	_go.disabled = picked.size() < 2

func _start() -> void:
	if picked.size() < 2:
		return
	_menu.queue_free()
	_menu = null
	picked = ALL.filter(func(k): return k in picked)       # the door comes first: that is when they arrive
	mouse_filter = MOUSE_FILTER_STOP
	_pad = Control.new()
	_pad.size = size
	_pad.mouse_filter = MOUSE_FILTER_STOP
	_pad.focus_mode = FOCUS_ALL
	_pad.focus_neighbor_top = NodePath(".")
	_pad.draw.connect(_draw_pad)
	_pad.gui_input.connect(_on_pad)
	add_child(_pad)
	_note = _host._label("", Rect2(180, 384, 600, 26), 14, Color("fdf8ea"), self)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.10, 0.17, 0.88)
	bg.set_content_margin_all(5)
	_note.add_theme_stylebox_override("normal", bg)
	_pad.grab_focus()
	for k in picked:
		stage = k
		_tex = load("res://assets/v3/ui/%s.png" % PIC[k])
		_item = HOME
		_note.text = Lines.say("h_" + k)
		_note.hide()
		await call("_do_" + k)
		if not is_inside_tree():
			return
		ready_to_use = false
		_pad.queue_redraw()
	stage = ""
	_note.hide()
	finished.emit(picked)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

# --- the thing on the ledge: tap it, press Enter, or drag it into the room ----------------------------

func _on_pad(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_from = e.position
			if ready_to_use and PAD.has_point(e.position):
				_held = true
				Sfx.play("lift", -6.0)
			elif ready_to_use and stage == "token":
				_use(e.position)
		elif _held:
			_held = false
			var out: bool = e.position.y < PAD.position.y
			if out or e.position.distance_to(_from) < 14.0:
				_use(e.position if out else Vector2(-1, -1))
			else:
				_item = HOME
		_pad.queue_redraw()
	elif e is InputEventMouseMotion and _held:
		_item = e.position
		_pad.queue_redraw()
	elif e.is_action_pressed("ui_accept"):
		if ready_to_use:
			_use(Vector2(-1, -1))
		_pad.accept_event()

func _use(at: Vector2) -> void:
	if stage == "token" and at.x >= 0.0 and _room.who_at(at) == "":
		_item = HOME                              # nobody there: it comes back
		return
	ready_to_use = false
	_used.emit(at)

func _draw_pad() -> void:
	var ink := Color("221a2c")
	_pad.draw_rect(PAD, ink)
	_pad.draw_rect(PAD.grow(-2), Color("a4683a"))
	_pad.draw_rect(PAD.grow(-7), Color("7a4c30"))
	if _tex == null or stage == "":
		return
	if _pad.has_focus():
		_pad.draw_rect(PAD.grow(-4), Color("f0bd4a"), false, 3.0)
	var w := Vector2(_tex.get_width(), _tex.get_height()) * 3.4
	var at := _item if _held else HOME
	if ready_to_use or stage == "door":
		_pad.draw_texture_rect(_tex, Rect2(at - w * 0.5, w), false, Color(1, 1, 1, 1.0 if ready_to_use else 0.55))
	var n: int = {"door": 8, "signal": 2, "token": 2}[stage]
	for i in n:                                   # how many are left, as small marks
		var c := Vector2(PAD.end.x - 24.0 - (n - 1 - i) * 22.0, PAD.end.y - 20.0)
		_pad.draw_circle(c, 7.0, ink)
		_pad.draw_circle(c, 5.0, Color("fbdc82") if i < _count else Color("5a3a26"))

var _count := 0

func _next() -> Vector2:
	ready_to_use = true
	_note.show()
	_pad.queue_redraw()
	var at: Vector2 = await _used
	_item = HOME
	_pad.queue_redraw()
	return at

# --- something to start on --------------------------------------------------------------------------

func _do_door() -> void:
	_count = 0
	_room.empty_room()
	_room.walk_to(RoomView.GREET)
	await _room.arrived
	_host._say("teacher", Lines.say("d_hello"), 4.0)
	for i in _room.arrive.size():
		await _room.come_in(_room.arrive[i])
		if i in [0, 3, 6]:
			_host._say("guest", Lines.say("d_hi"), 1.3)
		await _next()
		_count = i + 1
		Sfx.play("cards", -4.0, 1.1)
		_room.take_seat()
		await _wait(0.12)
	while _room.arriving():
		await get_tree().process_frame
	_host._say("teacher", Lines.say("d_all"), 2.4)
	await _wait(1.6)

# --- one signal for everyone ------------------------------------------------------------------------

func _do_signal() -> void:
	_count = 0
	_room.stage = "chat"
	_room.walk_to(RoomView.FRONT)
	if _room.walking():
		await _room.arrived
	_host._say("teacher", Lines.say("s_rule"), 4.5)
	for i in 2:
		_room.stage = "chat"
		if i == 1:
			_host._say("teacher", Lines.say("s_again"), 2.0)
			await _wait(1.1)
		await _next()
		_room.gather(8, 0.24 if i == 0 else 0.1)
		await _wait(3.2 if i == 0 else 2.1)
		_count = i + 1
	_room.stage = "listen"
	_host._say("teacher", Lines.say("s_good"), 2.2)
	await _wait(1.6)

# --- whose turn it is to talk ------------------------------------------------------------------------

func _do_token() -> void:
	_count = 0
	_room.stage = "listen"
	_room.walk_to(RoomView.FRONT)
	if _room.walking():
		await _room.arrived
	_host._say("teacher", Lines.say("t_rule"), 4.5)
	var last := ""
	for i in 2:
		var who := ""
		while who == "" or who == last:
			var at := await _next()
			who = _room.who_at(at) if at.x >= 0.0 else _room.arrive[i]
			if who == last:
				await get_tree().process_frame
		last = who
		await _room.pass_token(who)
		_host._say(who, Lines.say("t_ans%d" % (i + 1)), 2.2)
		await _wait(2.3)
		_count = i + 1
		await _room.pass_token("")
		if i == 0:
			_host._say("teacher", Lines.say("t_next"), 2.4)
	_host._say("teacher", Lines.say("t_good"), 2.4)
	await _wait(1.7)
