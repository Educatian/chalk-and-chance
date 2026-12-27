extends Control
## The question nobody answers. You wait, let partners talk and walk round to listen, tell someone
## ahead of time, or ask who knows; then call on people, and shade the two bars to finish.
## What happens is decided in SilentModel; this is the hands and the room.
signal finished
const SilentModel = preload("res://scripts/realclass/SilentModel.gd")
const Lines = preload("res://scripts/realclass/Lines.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const RoomView = preload("res://scenes/realclass/RoomView.gd")
const QuestionBoard = preload("res://scenes/realclass/QuestionBoard.gd")
const TRAY := ["wait", "talk", "ahead", "anyone"]
const ABOUT := {"big": "big", "number": "big", "same": "same"}      # what an idea points at on the board; the rest are about the share
const FACE := Rect2(4, 2, 32, 36)         # hair to collar, for every pupil
const LEDGE := 412.0

var quiz: RefCounted
var busy := true
var picking := false                      # choosing who to tell ahead of time
var _host: Control
var _room: Node2D
var _board: Control
var _tray := {}
var _cards := {}
var _slips: Control
var _hint: Label
var _press := Vector2.ZERO
var _drag := ""
var _ghost: Control
var _shown := 0                           # hands up at the last look
var _tick := 0.0
var _help := ""
var _help_off := 0.0
var _spoke := false                       # somebody has been called on

func build(host: Control, room: Node2D, tuning: Dictionary, agreed: Array, roles: Dictionary) -> void:
	_host = host
	_room = room
	quiz = SilentModel.new().setup(tuning, agreed, roles)
	size = UiText.DESIGN
	mouse_filter = MOUSE_FILTER_STOP
	_room.quiz = quiz
	_room.stage = "ask"
	_room.writing = false
	var cover := ColorRect.new()
	cover.color = Color("3a2a26")
	cover.position = Vector2(-400, 414)
	cover.size = Vector2(1760, 600)
	add_child(cover)
	_board = QuestionBoard.new()
	_board.position = Vector2(8, 420)
	_board.size = Vector2(456, 112)
	add_child(_board)
	_board.start(_room._style == "kr")
	_board.touched.connect(_on_board)
	_board.finished.connect(_close)
	_room.strip = _board
	for i in TRAY.size():
		_tray[TRAY[i]] = _tray_button(TRAY[i], Rect2(472 + i * 121, 420, 117, 112))
	_slips = Control.new()                    # three slips on the wall: room for three people's ideas
	_slips.mouse_filter = MOUSE_FILTER_IGNORE
	_slips.position = Vector2(8, 69)
	_slips.draw.connect(_draw_slips)
	add_child(_slips)
	_hint = _host._label("", Rect2(150, 384, 660, 26), 14, Color("fdf8ea"), self)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.10, 0.17, 0.88)
	bg.set_content_margin_all(5)
	_hint.add_theme_stylebox_override("normal", bg)
	_refresh()
	_ask()

func _ask() -> void:
	await _to_front()
	_host._say("teacher", Lines.say("ask"), 5.0)
	await _wait(2.6)
	busy = false
	(_tray["wait"] as Button).grab_focus()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

func _to_front() -> void:
	if not _room.at_front():
		_room.walk_to(RoomView.FRONT)
		await _room.arrived

func _show_help(id: String) -> void:
	_help = id
	_help_off = 5.0

static func short(pid: String) -> String:
	return pid.get_slice("_", 0)

# --- the ledge ---------------------------------------------------------------------------------------

func _tray_button(id: String, r: Rect2) -> Button:
	var b: Button = _host._button("", r, _use.bind(id), false, self)
	b.name = "Ask_" + id
	_host.help_on(b, id, _show_help)
	_picture(b, load("res://assets/v3/ui/rc_%s.png" % id), Rect2(28, 6, 60, 48))
	var l: Label = _host._label(Lines.say("t_" + id), Rect2(4, 56, r.size.x - 8, 50), 13, Color("221a2c"), b)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -4)
	if id == "wait":                              # sand left before the hands get tired
		var sand := Control.new()
		sand.name = "Sand"
		sand.mouse_filter = MOUSE_FILTER_IGNORE
		sand.draw.connect(func():
			if quiz.phase == "waiting":
				sand.draw_rect(Rect2(14, 98, 89, 7), Color("221a2c"))
				sand.draw_rect(Rect2(16, 100, 85.0 * clampf(1.0 - quiz.waited / float(quiz.T["too_long"]), 0.0, 1.0), 3), Color("f0bd4a")))
		b.add_child(sand)
	b.gui_input.connect(_on_grab.bind(id, b))
	return b

func _picture(on: Control, tex: Texture2D, r: Rect2) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	on.add_child(pic)
	pic.position = r.position
	pic.size = r.size
	return pic

func _face(pid: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = load("res://assets/v3/realclass/%s_seat.png" % pid)
	a.region = FACE
	return a

## What you overheard, as cards: whose idea does everyone hear first?
func _lay_cards() -> void:
	for i in quiz.cards.size():
		var pid: String = quiz.cards[i]
		var b: Button = _host._button("", Rect2(472 + i * 162, 420, 158, 112), _call.bind(pid), false, self)
		b.name = "Card_" + short(pid)
		_picture(b, _face(pid), Rect2(8, 4, 36, 40))
		_host._label(Lines.who(pid), Rect2(54, 12, 98, 22), 14, Color("9b3540"), b)
		var l: Label = _host._label(Lines.say("heard_" + quiz.thinks[pid]), Rect2(8, 42, 144, 64), 12, Color("221a2c"), b)
		l.add_theme_constant_override("line_spacing", -3)
		b.gui_input.connect(_on_grab.bind(pid, b))
		_cards[pid] = b
		if i == 0:
			b.grab_focus()

func _on_grab(e: InputEvent, id: String, b: Button) -> void:
	if b.disabled:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
			_drag = id
		elif _drag != "":
			_drag = ""
			if _ghost != null:
				_ghost.queue_free()
				_ghost = null
				_drop(id, b.position + e.position)
	elif e is InputEventMouseMotion and _drag == id:
		if _ghost == null and e.position.distance_to(_press) > 16.0:
			_ghost = _picture(self, _face(id) if _cards.has(id) else load("res://assets/v3/ui/rc_%s.png" % id), Rect2(0, 0, 90, 72))
			Sfx.play("lift", -4.0)
		if _ghost != null:
			_ghost.position = b.position + e.position - Vector2(45, 60)

func _drop(id: String, at: Vector2) -> void:
	if _cards.has(id):
		if at.y < LEDGE or at.x < 468.0:
			_call(id)
		return
	if at.y > LEDGE:
		Sfx.play("toss", -8.0)
	elif id == "ahead":
		var who: String = _room.who_at(at)
		if who != "":
			_tell_ahead(who)
	else:
		_use(id)

func _use(id: String) -> void:
	if busy or (_tray[id] as Button).disabled or not quiz.can_act():
		return
	picking = false
	match id:
		"wait":
			Sfx.play("tock", -4.0)
			quiz.wait()
		"anyone":
			_host._say("teacher", Lines.say("anyone"), 2.0)
			quiz.anyone()
		"ahead":
			picking = true
			Sfx.play("cards", -8.0)
		"talk":
			_host._say("teacher", Lines.say("talk"), 4.0)
			quiz.talk()
			_room.pick = ""
			(_tray["talk"] as Button).release_focus()

# --- people ---------------------------------------------------------------------------------------------

func _call(pid: String) -> void:
	if busy or not quiz.can_act() or quiz.said(pid):
		return
	busy = true
	_spoke = true
	_room.pick = ""
	_host._say("teacher", Lines.say("call").format({"name": Lines.calling(pid)}), 1.2)
	await _wait(0.7)
	if quiz.call_on(pid) == "idea":
		_room.voice = pid
		_board.mark = ABOUT.get(quiz.thinks[pid], "share")
		_host._say(pid, Lines.say("idea_" + quiz.thinks[pid]), 3.6)
		Sfx.play("look", -6.0)
		if _cards.has(pid):
			(_cards[pid] as Control).queue_free()
			_cards.erase(pid)
		await _wait(3.7)
		_room.voice = ""
	else:
		_room.frozen = pid
		_host._say(pid, Lines.say("frozen"), 2.4)
		Sfx.play("dull", -10.0)
		await _wait(1.9)
		_host._say("teacher", Lines.say("come_back"), 3.0)
		await _wait(1.8)
		_room.frozen = ""
	busy = false
	if quiz.settled:
		_board.grab_focus()

func _tell_ahead(pid: String) -> void:
	if busy or quiz.said(pid) or quiz.ready.has(pid):
		return
	busy = true
	picking = false
	_room.pick = ""
	_room.walk_to(_room.beside(pid))
	await _room.arrived
	_host._say("teacher", Lines.say("ahead").format({"name": Lines.calling(pid)}), 2.8)
	await _wait(2.4)
	quiz.tell_ahead(pid)
	_room.walk_to(RoomView.FRONT)
	busy = false

## Everyone back to the front: at once with the hand signal, or once the talk has died down.
func _gather() -> void:
	busy = true
	_hush()
	await _to_front()
	quiz.end_talk()
	if "signal" in _host.model.agreed:
		_room.gather(8, 0.05)
		await _wait(float(quiz.T["back_signal"]))
	else:
		_host._say("teacher", Lines.say("eyes"), 2.0)
		await _wait(float(quiz.T["back"]))
	_lay_cards()
	busy = false

func _hush() -> void:
	for p in quiz.talkers_ + ["teacher"]:
		_host._unsay(p)

func _on_board() -> void:
	if not busy and quiz.phase == "talk":
		_gather()

func _close() -> void:
	busy = true
	quiz.show()
	_refresh()
	_host._say("teacher", Lines.say("close"), 3.6)
	await _wait(3.6)
	finished.emit()

# --- every moment ------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if quiz == null or quiz.phase == "done":
		return
	quiz.tick(dt, busy)
	if quiz.phase == "talk" and not busy:
		_room.steer(Vector2(float(Input.is_action_pressed("ui_right")) - float(Input.is_action_pressed("ui_left")),
			float(Input.is_action_pressed("ui_down")) - float(Input.is_action_pressed("ui_up"))), dt)
		for pid in quiz.talkers():
			if _room.listening_to(pid) and quiz.overhear(pid):
				_hush()
				_host._say(pid, Lines.say("heard_" + quiz.thinks[pid]), 5.0)
				Sfx.play("look", -6.0, 1.1)
		if quiz.talk_left <= 0.0:
			_gather()
	elif quiz.show_now and not busy and _board.next_part() >= 0:
		_board.shade(_board.next_part())
	if quiz.hands.size() > _shown:
		Sfx.play("lift", -4.0, 1.0 + 0.1 * quiz.hands.size())
	_shown = quiz.hands.size()
	_help_off -= dt
	_tick -= dt
	if _tick <= 0.0 and quiz.phase in ["quiet", "waiting"] and not busy and not quiz.settled:      # so quiet you can hear the clock
		_tick = 1.0
		Sfx.play("tock", -20.0, 1.9)
	_refresh()

func _refresh() -> void:
	var asking: bool = quiz.can_act()
	for id in _tray:
		var b: Button = _tray[id]
		b.visible = _cards.is_empty()
		b.disabled = busy or not asking or (id == "talk" and quiz.talked) or (id == "anyone" and quiz.hands == [quiz.first]) or (id == "wait" and quiz.phase == "waiting")
	(_tray["wait"].get_node("Sand") as Control).queue_redraw()
	for pid in _cards:
		(_cards[pid] as Button).disabled = busy
		(_cards[pid] as Button).visible = asking
	_board.open = not busy and quiz.phase != "talk" and (quiz.settled or not quiz.ideas.is_empty())
	_slips.queue_redraw()
	_board.queue_redraw()
	var h := ""
	if busy:
		pass
	elif quiz.phase == "talk":
		h = "q_listen" if not _room.close_up() else ""      # up close it would lie over the names
	elif quiz.settled:
		h = "q_shade"
	elif picking:
		h = "q_pick"
	elif not _cards.is_empty() and quiz.ideas.is_empty():
		h = "q_first"
	elif not quiz.ideas.is_empty():
		h = "q_more"
	else:
		h = "q_tap" if _spoke or not quiz.hands.is_empty() or not quiz.ready.is_empty() else "q_quiet"
	if _help != "" and _help_off > 0.0 and not busy and not picking and _cards.is_empty():
		h = "d_" + _help
	_hint.visible = h != ""
	if h != "":
		_hint.text = Lines.say(h)

func _draw_slips() -> void:
	var f := get_theme_default_font()
	for i in quiz.ENOUGH:
		var r := Rect2(0, i * 26, 118, 24)
		var full: bool = i < quiz.ideas.size()
		_slips.draw_rect(r, Color("221a2c"))
		_slips.draw_rect(r.grow(-2), Color("fdf8ea") if full else Color("cdbfa6"))
		_slips.draw_rect(Rect2(r.position.x + 6, r.position.y + 10, 6, 6), Color("cf5550"))
		if full:
			_slips.draw_string(f, r.position + Vector2(14, 17), Lines.who(quiz.ideas[i]["who"]), HORIZONTAL_ALIGNMENT_CENTER, 98, 14, Color("221a2c"))
		else:
			for k in 2:
				_slips.draw_rect(Rect2(r.position.x + 22, r.position.y + 8 + k * 7, 80 - k * 26, 3), Color("a8957a"))

# --- taps and keys --------------------------------------------------------------------------------------------

func _choose(pid: String) -> void:
	if picking:
		_tell_ahead(pid)
	else:
		_call(pid)

func _gui_input(e: InputEvent) -> void:
	if busy or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or e.position.y > LEDGE:
		return
	var who: String = _room.who_at(e.position)
	if quiz.phase == "talk":
		if who != "":
			_room.walk_to(_room.beside(who))
		else:
			var q: Vector2 = _room.to_room(e.position)
			_room.walk_to(Vector2(clampf(q.x, 134.0, 860.0), RoomView.FRONT_Y))
	elif who != "":
		_choose(who)
	else:
		picking = false

## Arrows point at a student, Enter calls on them; while partners talk, arrows walk.
func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed:
		return
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if e.is_action(a):
			get_viewport().set_input_as_handled()
			if quiz.phase in ["quiet", "waiting"] and not quiz.settled and not busy:
				_room.pick = _room.next_to(_room.pick, a)
			return
	if e.echo:
		return
	var n: int = e.keycode - KEY_1
	if n >= 0 and n < TRAY.size() and _cards.is_empty():
		get_viewport().set_input_as_handled()
		_use(TRAY[n])
	elif n >= 0 and n < _cards.size():
		get_viewport().set_input_as_handled()
		_call(_cards.keys()[n])
	elif e.is_action("ui_accept") and _room.pick != "" and not busy and quiz.can_act():
		get_viewport().set_input_as_handled()
		_choose(_room.pick)
	elif e.is_action("ui_cancel") and (picking or _room.pick != ""):
		get_viewport().set_input_as_handled()
		picking = false
		_room.pick = ""
	elif e.is_action("ui_focus_next") or e.is_action("ui_focus_prev"):
		_room.pick = ""                       # Tab goes to the things on the ledge
