extends Control
## Real classroom: two agreements, then about two minutes of fractions while one pupil starts talking,
## and at the end a question nobody answers. No score, no fail, no live AI. It reads the language, text-size, motion
## and classroom-look settings and touches nothing else of the main game: no save, no events, no uploads.
const ReturnModel = preload("res://scripts/realclass/ReturnModel.gd")
const RealClassLog = preload("res://scripts/realclass/RealClassLog.gd")
const Casting = preload("res://scripts/realclass/Casting.gd")
const Lines = preload("res://scripts/realclass/Lines.gd")
const RoomView = preload("res://scenes/realclass/RoomView.gd")
const ShadeStrip = preload("res://scenes/realclass/ShadeStrip.gd")
const Review = preload("res://scenes/realclass/RealClassReview.gd")
const Opening = preload("res://scenes/realclass/Opening.gd")
const Question = preload("res://scenes/realclass/Question.gd")
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const FIGURES := [[1, 2], [1, 4], [3, 4], [1, 8], [3, 8], [2, 4], [5, 8], [1, 3], [2, 3], [1, 6], [5, 6], [4, 8]]
const LANE := 304.0                     # the wall to the right of the clock is free for speech
const TRAY := ["paper", "seat", "job", "say", "name"]

var model: RefCounted
var log_path := RealClassLog.here()
var from := "res://scenes/ui/Hub.tscn"
var playing := false
var busy := ""                          # the thing you are in the middle of
var over := false
var _page: Control
var _room: Node2D
var _board: Control
var _sheet: Control
var _tray := {}
var _clock: ColorRect
var _bubbles := {}
var _cards: Control
var _hint: Label
var _start: Control
var _opening: Control
var _signal_b: Button
var _question: Control
var _title: Label
var _fig := 0
var _turned := 0.0                      # keeps facing the board this long after the last stroke
var _said_at := {}
var _since := {}
var cast := {}                          # who talks, why, and the seed it came from
var target := ""                        # who the things on the tray are for: tapped, or stood beside
var picking := ""                       # a thing chosen before anyone was: who is it for?
var _job_done := ""                     # who has just handed everything out
var _named := {}
var _worked := {}                       # when each pupil was last seen working
var _help_off := 0.0
var _helping := ""
var _drag := ""
var _ghost: Control
var _press := Vector2.ZERO
var _desk_held := false
static var _raw := true
static var _inside := 0                  # going from lesson to lesson, the new one is in before the old one is out

## The main game's recorder notes every key, click and half-minute. While this mode is open it is
## paused with its own switches, so nothing done here is written to or sent with that stream.
func _enter_tree() -> void:
	if _inside == 0:
		_raw = Telemetry.capture_raw_input
	_inside += 1
	Telemetry.capture_raw_input = false
	Telemetry.set_process(false)

func _exit_tree() -> void:
	_inside -= 1
	if _inside > 0:
		return
	Telemetry.capture_raw_input = _raw
	Telemetry.set_process(true)

func setup(data: Dictionary) -> void:
	from = str(data.get("from", from))
	log_path = str(data.get("log_path", log_path))
	var at := RealClassLog.place(int(data.get("seed", _link_seed())), log_path)
	cast = Casting.draw(at["seed"], int(data.get("play", at["play"])))
	if str(data.get("cause", "")) in ReturnModel.CAUSES:      # tests only
		cast["reason"] = str(data["cause"])
	if str(data.get("who", "")) in Casting.pupils():
		cast["who"] = str(data["who"])
	model = ReturnModel.new().setup(cast["reason"], cast["timing"])
	_build()
	if str(data.get("question", "")) != "":             # dev and tests: straight to the end of the lesson
		_agreed(Array(str(data["question"]).split(",")))
		_room.lines_done = 6
		model.t = float(model.T["lesson"]["length"]) - 0.5

## A link can fix the order of pupils and reasons for a trial: ?class_seed=12 gives the same first play,
## the same second play and so on to everyone who opens it.
static func _link_seed() -> int:
	if not OS.has_feature("web"):
		return -1
	var q := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('class_seed') || ''", true))
	return absi(int(q)) if q.is_valid_int() else -1

## The scene stack has no size of its own, so take the window's: taps on the room land here.
func _fill() -> void:
	set_anchors_preset(PRESET_TOP_LEFT)
	size = get_viewport_rect().size

func _build() -> void:
	_fill()
	get_viewport().size_changed.connect(_fill)
	var back := ColorRect.new()
	back.color = Color("221a2c")
	back.mouse_filter = MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	_page = Control.new()
	_page.size = UiText.DESIGN
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	UiText.keep_centered(_page)
	_room = RoomView.new()
	_page.add_child(_room)
	_room.build("kr" if bool(GameState.get_setting("korean_classroom", false)) else "us", model, cast)
	var base := ColorRect.new()                         # the ledge under the board: the desk you teach from
	base.color = Color("3a2a26")
	base.position = Vector2(-400, 410)
	base.size = Vector2(1760, 600)
	base.mouse_filter = MOUSE_FILTER_STOP
	_page.add_child(base)
	var edge := ColorRect.new()
	edge.color = Color("a4683a")
	edge.position = Vector2(-400, 410)
	edge.size = Vector2(1760, 4)
	_page.add_child(edge)
	_board = ShadeStrip.new()
	_board.position = Vector2(8, 420)
	_board.size = Vector2(456, 112)
	_page.add_child(_board)
	_board.setup(FIGURES[0][0], FIGURES[0][1], false, _room._style == "kr")
	_room.strip = _board
	_board.touched.connect(_on_board)
	_board.finished.connect(_on_figure)
	_build_tray()
	_build_top()
	_build_start()

func _button(text: String, r: Rect2, cb: Callable, primary := false, on: Node = null) -> Button:
	var b := Hands.unlogged(Button.new())
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if primary:
		UiKit.style_primary(b, UiText.fs(14))
	else:
		UiKit.style_button(b, UiText.fs(14))
	b.pressed.connect(cb)
	(on if on != null else _page).add_child(b)
	b.position = r.position
	b.size = r.size
	return b

func _label(text: String, r: Rect2, px: int, c: Color, on: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(r.size.x, 0)
	l.add_theme_font_size_override("font_size", UiText.fs(px))
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	(on if on != null else _page).add_child(l)
	l.position = r.position
	l.size = r.size
	return l

func _build_tray() -> void:
	for i in TRAY.size():
		var id: String = TRAY[i]
		var b := _button("", Rect2(472 + i * 97, 420, 93, 112), _use.bind(id))
		help_on(b, id, _show_help)
		b.name = "Tray_" + id
		var pic := TextureRect.new()
		pic.texture = load("res://assets/v3/ui/rc_%s.png" % id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(pic)
		pic.position = Vector2(16, 6)
		pic.size = Vector2(60, 48)
		var l := _label(Lines.say("t_" + id if id != "say" else "t_say_any"), Rect2(3, 56, 87, 52), 13, Color("221a2c"), b)
		l.name = "Text"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("line_spacing", -4)
		b.gui_input.connect(_on_tray_input.bind(id, b))
		_tray[id] = b

## What a thing is for, when you point at it or reach it with Tab.
static func help_on(b: Button, id: String, show_: Callable) -> void:
	b.mouse_entered.connect(show_.bind(id))
	b.focus_entered.connect(show_.bind(id))
	b.mouse_exited.connect(show_.bind(""))
	b.focus_exited.connect(show_.bind(""))

func _show_help(id: String) -> void:
	if busy != "" or picking != "":
		return
	_helping = id
	_help_off = 5.0
	_tell_hint(Lines.say("d_" + id) if id != "" else "")

func _set_target(pid: String) -> void:
	if pid == target:
		return
	target = pid
	_room.chosen = pid
	(_tray["say"].get_node("Text") as Label).text = Lines.about("t_say", pid)

func _build_top() -> void:
	var p := UiKit.panel("plate")
	p.position = Vector2(110, 6)
	p.size = Vector2(204, 40)
	_page.add_child(p)
	_title = _label(Lines.say("title"), Rect2(120, 10, 186, 20), 13, Color("f2eedd"))
	var t := ColorRect.new()                             # the period running out: a bar, no countdown to beat
	t.color = Color("14201d")
	t.position = Vector2(120, 34)
	t.size = Vector2(184, 5)
	_page.add_child(t)
	_clock = ColorRect.new()
	_clock.color = Color("83b0a3")
	_clock.position = t.position
	_clock.size = Vector2(0, 5)
	_page.add_child(_clock)
	var leave_btn := _button(Lines.say("leave"), Rect2(8, 6, 92, 62), _leave)
	leave_btn.name = "Leave"
	leave_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	leave_btn.clip_text = true
	leave_btn.ready.connect(func(): leave_btn.size = Vector2(92, 62))
	_hint = _label("", Rect2(472, 388, 480, 24), 14, Color("fdf8ea"))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.10, 0.17, 0.88)
	bg.set_content_margin_all(6)
	_hint.add_theme_stylebox_override("normal", bg)
	_hint.hide()

func _build_start() -> void:
	_start = Control.new()
	_start.size = UiText.DESIGN
	_page.add_child(_start)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.12, 0.6)
	dim.position = Vector2(-400, 0)
	dim.size = Vector2(1760, 1200)
	_start.add_child(dim)
	var card := UiKit.panel("paper")
	card.position = Vector2(180, 74)
	var short := 0.0 if GameState.ui_font_delta() > 0 else 50.0      # large text needs the whole card
	card.size = Vector2(600, 372 - short)
	_start.add_child(card)
	var h := _label(Lines.say("title"), Rect2(216, 100, 530, 30), 24, Color("221a2c"), _start)
	h.add_theme_font_override("font", UiKit.pixel_font())
	var box := VBoxContainer.new()
	box.position = Vector2(216, 150)
	box.add_theme_constant_override("separation", 10)
	_start.add_child(box)
	for k in ["intro_1", "intro_2", "intro_3"]:
		_label(Lines.say(k), Rect2(0, 0, 530, 0), 14, Color("3a2a3a"), box)
	_button(Lines.say("start"), Rect2(486, 366 - short, 260, 62), _open, true, _start).name = "Start"
	_button(Lines.say("start_work"), Rect2(214, 366 - short, 260, 62), _to_work, false, _start).name = "Work"
	_page.move_child(_page.get_node("Leave"), -1)          # above the card's dimming, which would take its taps
	(_start.get_node("Start") as Button).grab_focus()

## The other lesson: the class works on its own and you walk round.
func _to_work() -> void:
	SceneRouter.change_scene("res://scenes/realclass/WorkTime.tscn", {"from": from, "log_path": log_path})

## Before the bell: two agreements to choose and practise.
func _open() -> void:
	_start.queue_free()
	_start = null
	_opening = Opening.new()
	_page.add_child(_opening)
	_page.move_child(_page.get_node("Leave"), -1)          # you can leave from here too
	_opening.build(self, _room)
	_opening.finished.connect(_agreed)

func _agreed(what: Array) -> void:
	if _opening != null:
		_opening.queue_free()
	_opening = null
	model.agree(what)
	_room.class_starts(what)
	_room.walk_to(RoomView.FRONT)
	_build_signal(what)
	_begin()

func _build_signal(what: Array) -> void:
	if "signal" in what:
		_signal_b = _button("", Rect2(800, 6, 152, 62), _raise_hand)      # wide and low: nobody's face behind it
		_signal_b.name = "Signal"
		var pic := TextureRect.new()
		pic.texture = load("res://assets/v3/ui/rc_signal.png")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		_signal_b.add_child(pic)
		pic.position = Vector2(6, 9)
		pic.size = Vector2(44, 42)
		var l := _label(Lines.say("t_signal"), Rect2(50, 20, 98, 24), 13, Color("221a2c"), _signal_b)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("line_spacing", -4)

func _raise_hand() -> void:
	if not playing or busy != "" or not model.phase in ["calm", "loud", "stopping"]:
		return
	busy = "signal"
	_turned = 0.0
	var n := clampi(roundi(8.0 * model.pull()), 2, 8)      # fewer join in when it is used a lot
	model.respond("signal")
	_room.gather(n, 0.07)
	await _wait(1.3)
	busy = ""

func _begin() -> void:
	if _start != null:
		_start.queue_free()
		_start = null
	playing = true
	RealClassLog.begun(cast, log_path)
	Sfx.play("bell", -10.0)
	_board.grab_focus()

func _leave() -> void:
	SceneRouter.change_scene(from)

# --- the lesson ------------------------------------------------------------------------------------

func _on_board() -> void:
	if not playing or busy != "" and busy != "seat":
		return
	if busy == "seat":
		_cancel()
	if not _room.at_front():
		if not _room.walking():
			_room.walk_to(RoomView.FRONT)
		return
	if not _board.is_done():
		_turned = 1.4
		_room.writing = true

func _on_figure() -> void:
	_turned = 0.5
	_room.lines_done += 1
	_room.copying = float(model.T["lesson"]["copy_time"])
	_fig += 1

func _process(dt: float) -> void:
	if _opening != null or _question != null:
		_place_bubbles()
	if _question != null:
		return
	if model == null or not playing or over:
		return
	_steer(dt)
	_turned -= dt
	if _turned <= 0.0 or not _room.at_front():
		_room.writing = false
	if _room.out != cast["who"]:
		model.tick(dt, _room.near, not _room.writing)
	elif model.phase != "answer":
		model.t += dt
	for pid in _room.seats:
		if _room.working(pid):
			_worked[pid] = model.t
	if busy == "" and _room.standing_by() != "":
		_set_target(_room.standing_by())
	if _helping != "":
		_help_off -= dt
		if _help_off <= 0.0 or busy != "":
			if _hint.text == Lines.say("d_" + _helping):
				_tell_hint("")
			_helping = ""
	var length := float(model.T["lesson"]["length"])
	_clock.size.x = 184.0 * clampf(model.t / length, 0.0, 1.0)
	# The next picture goes up once most of the class has the last one.
	if _board.is_done() and _room.copying <= 0.0 and model.phase != "watched":
		_board.new_figure(FIGURES[_fig % FIGURES.size()][0], FIGURES[_fig % FIGURES.size()][1])
	var front: bool = _room.at_front()
	_board.open = front and model.phase != "watched" and busy == ""
	var note := ""
	if _cards != null:
		pass                                     # the cards lie over the ledge
	elif not front and busy == "" and not _room.walking():
		note = Lines.say("board_away")
	elif _board.is_done() and front and not model.spreading() and model.phase != "watched":
		note = Lines.say("board_copy")
	if note != _board.note:
		_board.note = note
		_board.queue_redraw()
	var free: bool = busy == "" and model.phase in ["calm", "loud", "stopping"]
	for id in _tray:
		(_tray[id] as Button).disabled = not free or _room.out != "" and (id == "job" or target == _room.out)
	if _signal_b != null:
		_signal_b.disabled = not free
	_place_bubbles()
	if model.t >= float(model.T["lesson"]["hard_stop"]) and not free:       # finish what is half done, then go on
		if _sheet != null and _sheet.open:
			_sheet.shade(_sheet.next_part())
		elif busy == "seat":
			_cancel()
	elif model.t >= length and free and not _room.walking() and _room.out == "":
		_go_on()

## The question comes after the last picture, and the talker goes quiet with everyone else.
func _go_on() -> void:
	_stop_picking()
	_room.chosen = ""
	model.phase = "calm"
	for who in _bubbles.keys():
		_unsay(who)
	_tell_hint("")
	for b in _tray.values() + [_board] + ([_signal_b] if _signal_b != null else []):
		(b as Control).hide()
	_title.text = Lines.say("q_title")          # what they are arguing about stays in view
	_question = Question.new()
	_page.add_child(_question)
	_page.move_child(_page.get_node("Leave"), -1)
	_question.build(self, _room, model.T["question"], model.agreed, Casting.question(cast["seed"], cast["play"], cast["first"], _room.partners()))
	_question.finished.connect(_end)

func _nameable(pid: String) -> bool:
	return (pid != cast["who"] or model.can_name()) and _room.out != pid and (_job_done == pid
		or (model.t - float(_worked.get(pid, -99.0)) < 2.5 and model.t - float(_named.get(pid, -99.0)) > 8.0))

func _steer(dt: float) -> void:
	if picking != "" or busy in ["job", "talk", "sheet", "signal"] or model.phase in ["answer", "watched"]:
		return
	var v := Vector2(float(Input.is_action_pressed("ui_right")) - float(Input.is_action_pressed("ui_left")),
		float(Input.is_action_pressed("ui_down")) - float(Input.is_action_pressed("ui_up")))
	if v != Vector2.ZERO:
		if busy == "seat":
			_cancel()
		_room.steer(v, dt)

func _input(e: InputEvent) -> void:
	if is_instance_valid(_opening) and _opening._menu != null and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()        # Tab stays on the first card, so Escape is the way out
		_leave()
		return
	if not playing or over or _question != null:
		return
	if e is InputEventKey:
		for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:      # arrows walk; Tab reaches the buttons
			if e.is_action(a) and busy != "talk":
				get_viewport().set_input_as_handled()
				if picking != "" and e.pressed:         # while choosing who it is for, point at someone
					_room.pick = _room.next_to(_room.pick, a)
				return
		if e.pressed and not e.echo:
			var n: int = e.keycode - KEY_1
			if n >= 0 and n < TRAY.size() and not (_tray[TRAY[n]] as Button).disabled:
				get_viewport().set_input_as_handled()
				_use(TRAY[n])
			elif e.keycode == KEY_6 and _signal_b != null:
				get_viewport().set_input_as_handled()
				_raise_hand()
			elif picking != "" and e.is_action("ui_accept") and _room.pick != "":
				get_viewport().set_input_as_handled()
				_picked(_room.pick)
			elif picking != "" and e.is_action("ui_cancel"):
				get_viewport().set_input_as_handled()
				_stop_picking()
			elif e.is_action("ui_cancel") and busy == "seat":
				get_viewport().set_input_as_handled()
				_cancel()
	elif _desk_held and e is InputEventMouseMotion:
		_room.hold_desk(_page_at(e.position))
	elif _desk_held and e is InputEventMouseButton and not e.pressed:
		_desk_held = false
		_drop_desk(_page_at(e.position))

func _page_at(p: Vector2) -> Vector2:
	return p - _page.position

## A tap in the room: a student to walk over to, a spot for the desk, or the floor.
func _gui_input(e: InputEvent) -> void:
	if not (playing and not over and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := _page_at(e.position)
	if p.y > 410.0 or model.phase in ["answer", "watched"]:
		return
	if busy == "seat":
		var i: int = _room.spot_at(p)
		if i >= 0:
			_move_to(i)
		elif _room.over_desk(p, target):
			_desk_held = true
		else:
			_cancel()
		return
	if busy != "":
		return
	var who: String = _room.who_at(p)
	if picking != "":
		if who != "" and who != _room.out:
			_picked(who)
		else:
			_stop_picking()
	elif who != "" and who != _room.out:
		_set_target(who)
		_room.walk_to(_room.beside(who))
	else:
		var q: Vector2 = _room.to_room(p)
		_room.walk_to(RoomView.FRONT if q.x < 190.0 else Vector2(clampf(q.x, 60.0, 860.0), RoomView.FRONT_Y))

# --- what you can do about it ----------------------------------------------------------------------------

func _on_tray_input(e: InputEvent, id: String, b: Button) -> void:
	if b.disabled:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
			_drag = id
		elif _drag != "":
			var had := _ghost != null
			_drag = ""
			if had:
				var at: Vector2 = b.position + e.position
				_ghost.queue_free()
				_ghost = null
				_drop(id, at)
	elif e is InputEventMouseMotion and _drag == id:
		if _ghost == null and e.position.distance_to(_press) > 16.0:
			var g := TextureRect.new()
			g.texture = load("res://assets/v3/ui/rc_%s.png" % id)
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			g.mouse_filter = MOUSE_FILTER_IGNORE
			_page.add_child(g)
			g.size = Vector2(90, 72)
			_ghost = g
			Sfx.play("lift", -4.0)
			if id == "seat" and target != "":
				_room.show_spots(true)
		if _ghost != null:
			_ghost.position = b.position + e.position - Vector2(45, 60)

func _drop(id: String, at: Vector2) -> void:
	_room.show_spots(false)
	if at.y > 412.0:                        # put back
		Sfx.play("toss", -8.0)
		return
	var i: int = _room.spot_at(at) if id == "seat" else -1
	if i >= 0:
		busy = "seat"
		_go_beside(func(): _move_to(i))
	elif not _room.who_at(at) in ["", _room.out]:
		_stop_picking()
		_set_target(_room.who_at(at))
		_use(id)
	else:
		Sfx.play("toss", -8.0)

func _go_beside(then: Callable) -> void:
	var goal: Vector2 = _room.beside(target)
	if _room.teacher.position.distance_to(goal) > 6.0:
		_room.walk_to(goal)
		await _room.arrived
	if is_inside_tree() and not over:
		then.call()

func _use(id: String) -> void:
	if not playing or busy != "" or (_tray[id] as Button).disabled:
		return
	_helping = ""
	_stop_picking()
	if target == "":                              # nobody chosen yet
		picking = id
		_tell_hint(Lines.say("pick_who"))
		Sfx.play("cards", -8.0)
		return
	_tell_hint("")
	match id:
		"say":
			_tell()
		"name":
			if not _nameable(target):
				var none := Lines.about("name_none", target)
				_tell_hint(none)
				await _wait(2.6)
				if _hint.text == none:
					_tell_hint("")
				return
			_say("teacher", Lines.say("name_job" if _job_done == target else _praise()))
			if _job_done == target:
				_job_done = ""
			_named[target] = model.t               # the same words again straight away would mean little
			_did("name")
			_room.nod(target)
			_cheer()
		"paper":
			busy = "sheet"
			_go_beside(_first_step)
		"seat":
			busy = "seat"
			_go_beside(func():
				_room.show_spots(true)
				_tell_hint(Lines.say("seat_pick")))
		"job":
			busy = "job"
			_go_beside(_give_job)

func _praise() -> String:
	return "name_work"

func _picked(pid: String) -> void:
	var id := picking
	_stop_picking()
	_set_target(pid)
	_use(id)

func _stop_picking() -> void:
	if picking != "":
		picking = ""
		_tell_hint("")
	_room.pick = ""

## The rules hear about it only when it reached the one who is talking; for anyone else it is noted.
func _did(what: String) -> bool:
	if target == cast["who"]:
		return model.respond(what)
	model.note_other(what, target)
	return false

func _tell_hint(t: String) -> void:
	_hint.text = t
	_hint.visible = t != ""
	_hint.reset_size()                           # it ends where the tray begins, however many lines it takes
	_hint.position.y = 418.0 - _hint.get_combined_minimum_size().y

func _cancel() -> void:
	busy = ""
	if _desk_held:
		_room.drop_back()
	_desk_held = false
	_room.show_spots(false)
	_tell_hint("")

## A small lift when something is named; the same whatever the cause.
func _cheer() -> void:
	Sfx.play("look", -2.0, 1.1)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

func _tell() -> void:
	busy = "talk"
	var pid := target
	var loud: bool = pid == cast["who"] and model.phase in ["loud", "stopping"]
	_say("teacher", Lines.to("say", pid))
	if not _did("say"):
		await _wait(0.7)
		busy = ""
		if not loud:                               # the same answer from anyone who is not talking
			await _wait(0.4)
			_say(pid, Lines.say("working"), 2.0)
		return
	await _wait(1.1)
	_say(pid, Lines.say("talkback"), 60.0)
	await _wait(0.5)
	_cards = Control.new()
	_page.add_child(_cards)
	var cover := ColorRect.new()
	cover.color = Color("3a2a26")
	cover.position = Vector2(-400, 414)
	cover.size = Vector2(1760, 600)
	_cards.add_child(cover)
	var i := 0
	for k in ["short", "later", "argue"]:
		var b := _button(Lines.say(k), Rect2(8 + i * 316, 420, 312, 112), _answer.bind(k), false, _cards)
		b.name = "Say_" + k
		if i == 0:
			b.grab_focus()
		i += 1

func _answer(how: String) -> void:
	_cards.queue_free()
	_cards = null
	_unsay(cast["who"])
	_say("teacher", Lines.say(how))
	model.answer(how)
	if how == "argue":
		Sfx.play("dull", -2.0)
		await _wait(float(model.T["talk_back"]["watch"]) - 1.0)
	elif how == "short":
		await _wait(1.0)
		_room.walk_to(RoomView.FRONT)
	busy = ""

## The sheet slides across the desk: you shade the first part, and the next is theirs.
func _first_step() -> void:
	var pid := target
	var hard: bool = pid == cast["who"] and model.cause == "hard" and model.fit < 1.0
	_say("teacher", Lines.say("paper"))
	await _wait(1.3)
	_say(pid, Lines.say("stuck" if hard else "know"), 4.5)
	_sheet = ShadeStrip.new()
	_sheet.position = Vector2(8, 420)
	_sheet.size = Vector2(944, 112)
	_page.add_child(_sheet)
	_sheet.setup(2, 4, true, false)
	_tell_hint(Lines.about("paper_yours", pid))
	_sheet.grab_focus()
	Sfx.play("cards", -4.0)
	if Juice.motion_ok():
		_sheet.position.y = 540
		create_tween().tween_property(_sheet, "position:y", 420.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	while is_instance_valid(_sheet) and _sheet.done.is_empty():
		await _sheet.part_done
	_sheet.open = false
	_tell_hint("")
	await _wait(1.0 if hard else 0.3)
	_sheet.shade(_sheet.next_part(), true)
	await _wait(0.7)
	_did("paper")
	if hard:
		_say(pid, Lines.say("oh"))
		_room.seats[pid]["paper"] = maxf(1.0, float(_room.seats[pid]["paper"]))
	await _wait(0.9)
	_sheet.queue_free()
	_sheet = null
	busy = ""

func _drop_desk(p: Vector2) -> void:
	var i: int = _room.spot_at(p)
	if i >= 0:
		_move_to(i)
	else:
		_room.drop_back()
		_cancel()

func _move_to(i: int) -> void:
	busy = "moving"
	_tell_hint("")
	_say("teacher", Lines.say("seat"))
	var was: bool = _room.apart()
	_moving(i)
	if target != cast["who"] and model.cause == "friend" and not was and _room.apart():
		model.respond("seat")                      # moving the friend away does the same thing
		model.log.back()["who"] = target
	else:
		_did("seat")
	if model.cause == "friend" and was and not _room.apart():
		model.fit = 0.0                            # and moving them back together undoes it

func _moving(i: int) -> void:
	await _room.move_desk(target, _room.spots[i])
	busy = ""

func _give_job() -> void:
	var pid := target
	_say("teacher", Lines.say("job"))
	await _wait(1.0)
	_say(pid, Lines.say("sure"), 1.4)
	_did("job")
	busy = ""                                   # you can carry on teaching while the sheets go round
	_job_done = ""
	await _room.hand_out(pid)
	_job_done = pid

# --- speech -------------------------------------------------------------------------------------------------

func _say(who: String, text: String, secs := 3.0) -> void:
	_unsay(who)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.speech(10))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(p)
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", UiText.fs(14))
	l.add_theme_color_override("font_color", Color("221a2c"))
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	if l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(14)).x > 640.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # one line fits between the two rows of faces
		l.custom_minimum_size.x = 640.0
	elif who == "teacher" and _room.at_front():               # beside the board: over your own head, clear of the class
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = minf(214.0, l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(14)).x + 4.0)
		p.set_meta("corner", true)
	p.draw.connect(func():                              # a tail, so it is plain who is speaking
		var x := clampf((_room.teacher_head() if who == "teacher" else _room.head(who)).x - p.position.x, 16.0, p.size.x - 16.0)
		p.draw_colored_polygon(PackedVector2Array([Vector2(x - 8, p.size.y - 2), Vector2(x + 8, p.size.y - 2), Vector2(x, maxf(p.size.y + 6, minf(p.size.y + (76.0 if p.position.y + p.size.y > _room.back_heads() else 12.0), (_room.teacher_head() if who == "teacher" else _room.head(who)).y - p.position.y - 2.0)))]), Color("221a2c")))
	_bubbles[who] = p
	_since[who] = Time.get_ticks_msec()
	_said_at[who] = Time.get_ticks_msec() + int(secs * 1000.0)
	_place_bubbles()

func _unsay(who: String) -> void:
	if _bubbles.has(who):
		(_bubbles[who] as Control).queue_free()
		_bubbles.erase(who)

func _place_bubbles() -> void:
	for who in _bubbles.keys():
		if Time.get_ticks_msec() > int(_said_at[who]):
			_unsay(who)
			continue
		var p: PanelContainer = _bubbles[who]
		p.reset_size()
		p.queue_redraw()
		var at: Vector2 = _room.teacher_head() if who == "teacher" else _room.head(who)
		var x := at.x - p.size.x + 30.0 if who == "teacher" else at.x - 10.0
		# Two free strips: the wall over the back row, and the desks between the two rows of faces.
		# Someone standing between the rows speaks from the wall, or their words would lie across the back row's faces.
		var high: bool = at.y - 8.0 < _room.names_top() - 10.0
		var bottom: float = minf(at.y, _room.back_heads()) - 7.0 if high else _room.names_top()
		p.position = Vector2(clampf(x, LANE if high else 8.0, (794.0 if high and _signal_b != null and _question == null else 952.0) - p.size.x), maxf(3.0, bottom - p.size.y))
		if p.has_meta("corner"):
			p.position = Vector2(8.0, maxf(3.0, at.y - 10.0 - p.size.y))
	if _bubbles.size() == 2 and _bubbles.has("teacher"):      # two people talking: side by side, never on top
		var a: PanelContainer = _bubbles["teacher"]
		var who: String = _bubbles.keys().filter(func(w): return w != "teacher")[0]
		var b: PanelContainer = _bubbles[who]
		if a.get_rect().intersects(b.get_rect()):
			b.position.x = a.get_rect().end.x + 6.0
			if b.get_rect().end.x > (794.0 if b.position.y < 72.0 and _signal_b != null and _question == null else 952.0):                    # no room for both: the newer one stays
				_unsay("teacher" if int(_since["teacher"]) < int(_since[who]) else who)

# --- the end ---------------------------------------------------------------------------------------------------

func _end() -> void:
	over = true
	Sfx.play("bell", -6.0)
	for who in _bubbles.keys():
		_unsay(who)
	_tell_hint("")
	RealClassLog.add({"who": cast["who"], "cause": model.cause, "seed": cast["seed"], "play": cast["play"], "language": Lines.lang(), "length": snappedf(model.t, 0.1),
		"returns": model.returns, "agreed": model.agreed, "events": model.log, "question": {"heard": _question.quiz.ideas, "events": _question.quiz.log} if _question != null else {}}, log_path)
	await _wait(0.9)
	if _question != null:
		_question.visible = false                        # nothing half covered beside the last pages
	var r: Control = Review.new()
	add_child(r)
	r.build(model, cast["who"], _question.quiz if _question != null else null)
	r.keep(_page.get_node("Leave"))
	r.again.connect(func(): SceneRouter.change_scene("res://scenes/realclass/RealClass.tscn", {"from": from}))
	r.closed.connect(_leave)

## Debug builds only: where things are, so a script can use its hands. Never names the cause;
## it does say who is talking, so that a script can find them.
func probe() -> Dictionary:
	if _room == null:
		return {}
	var o := _page.position
	var out := {"t": snappedf(model.t, 0.1), "phase": model.phase, "busy": busy, "over": over, "opening": (_opening.stage if _opening.stage != "" else "menu") if _opening != null else ("menu" if _start == null and not playing else ""), "usable": _opening != null and _opening.ready_to_use, "agreed": model.agreed, "near": _room.near, "talks": cast["who"], "target": target, "picking": picking, "front": _room.at_front(), "open": _board.open, "done": _board.is_done()}
	var k := get_viewport().get_screen_transform()
	var q: Vector2 = _room.to_page(_room.seat_pos(cast["who"]) + Vector2(0, -100)) + o
	out["desk"] = [(k * q).x, (k * q).y]
	out["spots"] = _room.spots.map(func(s): var v: Vector2 = k * (_room.to_page(s + Vector2(0, -40)) + o); return [v.x, v.y])
	var s: Control = _sheet if _sheet != null else _board
	var r: Rect2 = s.bar()
	var a: Vector2 = k * (r.position + s.position + o)
	var b: Vector2 = k * (r.end + s.position + o)
	out["bar"] = [a.x, a.y, b.x, b.y, s.a, s.b]
	out["who"] = {}
	for pid in _room.seats:
		var v: Vector2 = k * (_room.to_page(_room.seat_pos(pid) + Vector2(0, -100)) + o)
		out["who"][pid] = [v.x, v.y]
	out["free"] = _room.free_spots().map(func(at): return _room.spots.find(at))
	if _question != null:
		var z: RefCounted = _question.quiz
		out["ask"] = {"t": snappedf(z.t, 0.1), "phase": z.phase, "busy": _question.busy, "hands": z.hands, "cards": z.cards, "ready": z.ready, "settled": z.settled,
			"open": _question._board.open, "heard": z.ideas.map(func(i): return i["who"]), "picking": _question.picking}
		out["ask"].merge({"first": z.first, "talkers": z.talkers_})
	return out
