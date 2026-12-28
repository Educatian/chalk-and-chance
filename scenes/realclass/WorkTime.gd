extends "res://scenes/realclass/RealClass.gd"
## The class that never stops: four minutes in which everyone works alone and you walk round. Somebody
## needs a hand, somebody else starts talking, and while you bend over one page the rest carries on.
## What you cannot see shows as a mark at the edge of the picture, and you hear it from that side.
## Same mode, same rules for the talker, same agreements; no score, no fail, nothing sent anywhere.
const InputFeel = preload("res://scripts/InputFeel.gd")
const WorkModel = preload("res://scripts/realclass/WorkModel.gd")
const WorkRoom = preload("res://scenes/realclass/WorkRoom.gd")
const PageSheet = preload("res://scenes/realclass/PageSheet.gd")
const KEYS := ["paper", "seat", "job", "name"]
const MARK := 32.0

var work: RefCounted
var helping := ""                        # whose page lies in front of you
var _praised := 0
var _keyed := 0
var _ticked := false
var _pages := 0
var _lent_n := -1
var marks: Array = []                    # what is going on out of sight: {pid, what, at, to}
var _lent := {}                          # a page you started with somebody who had not asked
var _their := -1.0                       # until the pupil shades the next part
var _shut := -1.0                        # until the finished page is taken away
var _marks: Control
var _ledge: Array = []
var _ptr := Vector2.INF
var _held := 0.0
var _signal_off := 0.0
var _moved := false
var _just_left := ""                     # do not put the same page back in front of you as you step away
var _stayed := 0.0
var _stood := 0.0
var _bare := true                        # nothing to choose from on the ledge
var _asked := ""                         # whom you turned to yourself: the ledge opens only for them, or for whoever you hear talking
var _by_key := false                     # you walk with the keys
var _told := 0
var _new_kinds := {}
var _hand_pic: Texture2D = preload("res://assets/v3/ui/rc_signal.png")

func setup(data: Dictionary) -> void:
	super(data)
	if data.has("agreed"):                          # dev and tests: straight to work
		_agreed(data["agreed"])
	else:
		_open()                                     # the first card was read before you came here

func _build() -> void:
	super()
	_marks = Control.new()
	_marks.size = UiText.DESIGN
	_marks.mouse_filter = MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_page.add_child(_marks)
	_page.move_child(_marks, _room.get_index() + 1)

func _agreed(what: Array) -> void:
	if _opening != null:
		_opening.queue_free()
	_opening = null
	for who in _bubbles.keys():
		_unsay(who)
	model.agree(what)
	var style: String = _room._style
	_page.remove_child(_room)
	_room.queue_free()
	work = WorkModel.new().setup(Casting.work(cast["seed"], cast["play"], cast["who"], model.T["work"]["slots"]), model.T["work"])
	_room = WorkRoom.new()
	_page.add_child(_room)
	_page.move_child(_room, 0)
	_room.build(style, model, cast)
	_room.work = work
	_room.class_starts(what)
	_board.hide()
	_build_signal(what)
	(_tray["say"] as Button).hide()
	for i in KEYS.size():
		var b: Button = _tray[KEYS[i]]
		b.position.x = 8 + i * 237
		b.size.x = 233
		(b.get_node("Text") as Label).custom_minimum_size.x = 221
		(b.get_node("Text") as Label).size.x = 221
		(b.get_node("Text") as Label).position.x = 6
		for c in b.get_children():
			if c is TextureRect:
				c.position.x = 86
	_ledge = _page.get_children().filter(func(c): return c is ColorRect and c.size.x > 1000.0) + KEYS.map(func(k): return _tray[k])
	_show_ledge(false)
	if Juice.motion_ok():                           # the desks have been pulled apart
		var dark := ColorRect.new()
		dark.color = Color("221a2c")
		dark.size = get_viewport_rect().size
		dark.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(dark)
		var tw := dark.create_tween()
		tw.tween_property(dark, "color:a", 0.0, 0.5)
		tw.tween_callback(dark.queue_free)
	_begin()
	_board.release_focus()
	_say("teacher", Lines.say("work_open"), 4.0)
	await _wait(4.0)
	while _bubbles.has("teacher"):                 # one thing at a time
		await _wait(0.2)
	if not over and helping == "" and not _moved:
		_tell_hint(Lines.say("work_walk" if not InputFeel.is_touch() else "work_walk_touch"))

func _show_ledge(on: bool) -> void:
	for c in _ledge:
		(c as Control).visible = on or c is ColorRect and helping != ""
	_bare = not on
	_room.ledge = on or helping != ""

# --- the four minutes ------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if not _room is WorkRoom:
		super(dt)
		return
	if not playing or over:
		return
	_room.margin = _page.position
	_room.covers = [Rect2(0, 0, 104, 76)] + ([Rect2(796, 0, 164, _signal_b.size.y + 10.0)] if _signal_b != null else [])
	_signal_off = maxf(0.0, _signal_off - dt)
	_steer(dt)
	_follow(dt)
	if _room.out != cast["who"]:
		if model.phase == "calm" and work.open() >= int(work.T["at_once"]):
			model.next_in = maxf(model.next_in, 1.0)            # two things at a time are enough
		model.tick(dt, _room.near, true)
	else:
		model.t += dt
	work.tick(dt, model.t, model.audible())
	_hear()
	_room.copying = 1.0
	_room.lines_done = 1 + int(model.t / 42.0)
	for pid in _room.seats:
		if _room.working(pid):
			_worked[pid] = model.t
	if busy == "":
		var by: String = _room.standing_by() if not _room.walking() else ""
		_set_target(by)
		_stayed = _stayed + dt if by == _just_left else 0.0
		if by != "":                                          # the review shows every stop, also at a desk that needed nothing
			if work.stood.is_empty() or work.stood[-1]["who"] != by or model.t - work.stood[-1]["to"] > 1.0:
				work.stood.append({"who": by, "t": model.t, "to": model.t})
			work.stood[-1]["to"] = model.t
		_stood = _stood + dt if by != "" and by == target and _bare else 0.0
		if _by_key and _told < 3 and _stood > 0.9 and _hint.text == "" and not work.state(by) in ["quiet", "hand"]:
			_told += 1
			_tell_hint(Lines.say("h_enter"))
		elif by == "" and _hint.text == Lines.say("h_enter"):
			_tell_hint("")
		if by != _just_left and by != "" or _stayed > 1.5 or _just_left != "" and _room.teacher.position.distance_to(_room.beside(_just_left)) > 130.0:
			_just_left = ""
		if by != "" and by != _just_left and work.waits(by):
			_help(by)
	if helping != "":
		_page_goes_on(dt)
	_clock.size.x = 170.0 * clampf(model.t / float(work.T["length"]), 0.0, 1.0)
	if target == cast["who"] and model.audible():
		_asked = target
	var show_: bool = helping == "" and target != "" and target == _asked and busy != "seat"
	if show_ and _hint.text == Lines.say("h_enter"):
		_tell_hint("")
	if _bare == show_ or _room.ledge != (show_ or helping != ""):
		_show_ledge(show_)
	for id in KEYS:
		(_tray[id] as Button).disabled = busy != "" or target == "" or _room.out != "" and (id == "job" or target == _room.out)
	if _signal_b != null:
		_signal_b.disabled = _signal_off > 0.0 or not model.phase in ["calm", "loud", "stopping"]
	if _hint.visible and _hint.text == Lines.say("work_walk" if not InputFeel.is_touch() else "work_walk_touch") and _moved and model.t > 5.0:
		_tell_hint("")
	_place_bubbles()
	_look_round()
	var left: float = float(work.T["length"]) - model.t
	if left <= -8.0:                                 # the bell does not wait for ever
		if helping != "":
			_leave_page(false)
		elif busy == "seat":
			_cancel()
	if left <= 0.0 and busy == "" and helping == "" and _room.out == "":
		_end()

func _hear() -> void:
	for n in work.news:
		if n[0] == "peer":
			_say(work.desks[n[1]]["by"], Lines.say("p_show" + ("" if work.able.size() % 2 == 0 else "_2")), 3.0)
			_room.sound(n[1], "chair", -8.0, 1.2)
		elif n[0] == "peer_done":
			_say(n[1], Lines.say("p_thanks"), 2.4)
		elif n[0] == "hand":
			_room.sound(n[1], "lift", 2.0, 1.15)
			_room.sound(n[1], "chair", -6.0, 1.3)
		else:
			_room.sound(n[1], "dull", -6.0)
	work.news.clear()

## Everything that wants you and is not in the picture.
func _look_round() -> void:
	marks = []
	var list := []
	for pid in work.hands():
		list.append([pid, "hand"])
	if model.audible():
		list.append([cast["who"], "talk"])
	var side: float = _page.position.x
	var foot: float = 540.0 + _page.position.y - (132.0 if _room.ledge else 8.0)
	for d in list:
		if _room.on_page(d[0]):
			continue
		var to: Vector2 = _room.to_page(_room.seat_pos(d[0]) + Vector2(0, -110))
		var at := Vector2(clampf(to.x, -side + MARK + 16.0, 960.0 + side - MARK - 16.0), clampf(to.y, 150.0, foot - MARK - 6.0))
		var faces: Array = _room.seats.keys().filter(func(p): return _room.on_page(p)).map(func(p): return _room.to_page(_room.seat_pos(p) + Vector2(0, -130)))
		faces += _room.seats.keys().map(func(p): return _room.to_page(_room.seat_pos(p) + Vector2(0, -45)))       # and of the names
		var best := at.y                               # up or down the edge, clear of the faces there
		var least := INF
		for y in range(int(150), int(foot - MARK - 6.0), 12):
			var c := absf(y - at.y)
			for q in faces:
				c += maxf(0.0, 92.0 - Vector2(at.x, y).distance_to(q)) * 20.0
			if c < least:
				least = c
				best = y
		at.y = best
		for m in marks:                               # one under the other
			if (m["at"] as Vector2).distance_to(at) < MARK * 2.0 + 6.0:
				at.y = m["at"].y + (MARK * 2.0 + 10.0) * (1.0 if m["at"].y < 250.0 else -1.0)
		marks.append({"pid": d[0], "what": d[1], "at": at, "to": to})
	_marks.queue_redraw()

func _draw_marks() -> void:
	var ink := Color("221a2c")
	var t: float = _room._t if _room is WorkRoom else 0.0
	for m in marks:
		var loud: bool = m["what"] == "talk"
		var k: float = 1.0 + (0.07 * sin(t * 8.0) if Juice.motion_ok() else 0.0) + (0.06 if loud and model.spreading() else 0.0)
		var at: Vector2 = m["at"]
		var a: Vector2 = (m["to"] - at).normalized() if at.distance_to(m["to"]) > 1.0 else Vector2.RIGHT
		_marks.draw_colored_polygon(PackedVector2Array([at + a * (MARK + 15.0) * k, at + a.rotated(0.55) * MARK * k, at + a.rotated(-0.55) * MARK * k]), ink)
		_marks.draw_circle(at, MARK * k, ink)
		_marks.draw_circle(at, (MARK - 3.0) * k, Color("c9a6df") if loud else Color("fbdc82"))
		var face: Texture2D = load("res://assets/v3/realclass/%s_seat.png" % m["pid"])
		_marks.draw_texture_rect_region(face, Rect2(at + Vector2(-24, -25) * k, Vector2(48, 45) * k), Rect2(4, 5, 32, 30))
		var b := at + Vector2(-a.x * 22.0 if absf(a.x) > 0.3 else 22.0, 22.0)
		_marks.draw_rect(Rect2(b - Vector2(18, 16), Vector2(36, 32)), ink)
		_marks.draw_rect(Rect2(b - Vector2(16, 14), Vector2(32, 28)), Color("fffdf4"))
		if loud:
			var last := Vector2.ZERO
			for i in 8:
				var p := b + Vector2(-12 + i * 3.4, sin(i * 2.1 + t * 10.0) * 6.0)
				if i > 0:
					_marks.draw_line(last, p, Color("7a4c91"), 3.0)
				last = p
		else:
			_marks.draw_texture_rect(_hand_pic, Rect2(b - Vector2(20, 14), Vector2(40, 32)), false)

# --- walking --------------------------------------------------------------------------------------------

func _steer(dt: float) -> void:
	if not _room is WorkRoom:
		return
	if busy in ["job", "moving"]:
		return
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if _sheet is PageSheet:                              # left and right work on the page; up and down walk off
		v.x = 0.0
		if absf(v.y) < 0.5:
			v = Vector2.ZERO
	if v != Vector2.ZERO:
		_moved = true
		_by_key = true
		if helping != "":
			_leave_page()
		elif busy == "seat":
			_cancel()
	_room.steer(v, dt)

## A finger or button held down on the floor: keep going that way.
func _follow(dt: float) -> void:
	if _ptr == Vector2.INF:
		return
	_held += dt
	if _held > 0.25 and busy == "" and helping == "":
		var to: Vector2 = _room.to_room(_ptr)
		if to.distance_to(_room.teacher.position) > 24.0:
			_room.walk_to(to)

func _input(e: InputEvent) -> void:
	if not playing or over or not _room is WorkRoom:
		super(e)
		return
	if e is InputEventKey:
		for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			if e.is_action(a):
				get_viewport().set_input_as_handled()       # arrows walk; Tab reaches the buttons
				if e.pressed and _sheet is PageSheet and a in ["ui_left", "ui_right"]:
					if _keyed < 3 and _sheet.sel < 0:
						_keyed += 1
						_tell_hint(Lines.say("h_keys"))
					_sheet.arrow(1 if a == "ui_right" else -1)
				return
		if e.pressed and not e.echo:
			var n: int = e.keycode - KEY_1
			if n >= 0 and n < KEYS.size() and not _bare and not (_tray[KEYS[n]] as Button).disabled:
				get_viewport().set_input_as_handled()
				_use(KEYS[n])
			elif e.keycode == KEY_6 and _signal_b != null:
				get_viewport().set_input_as_handled()
				_raise_hand()
			elif e.is_action("ui_accept") and _bare and busy == "" and helping == "" and target != "" and not get_viewport().gui_get_focus_owner() is Button:
				get_viewport().set_input_as_handled()        # turn to whoever you stand beside
				_asked = target
			elif e.is_action("ui_cancel") and (busy == "seat" or helping != ""):
				get_viewport().set_input_as_handled()
				if helping != "":
					_leave_page()
				else:
					_cancel()
	elif e is InputEventMouseMotion:
		if _desk_held:
			_room.hold_desk(_page_at(e.position))
		elif _ptr != Vector2.INF:
			_ptr = _page_at(e.position)
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_ptr = Vector2.INF
		if _desk_held:
			_desk_held = false
			_drop_desk(_page_at(e.position))

func _gui_input(e: InputEvent) -> void:
	if not _room is WorkRoom:
		return
	if not (playing and not over and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := _page_at(e.position)
	if busy == "seat":
		var i: int = _room.spot_at(p)
		if i >= 0:
			_move_to(i)
		elif _room.over_desk(p, target):
			_desk_held = true
		else:
			_cancel()
		return
	if busy in ["job", "moving"]:
		return
	_moved = true
	var who := ""
	for m in marks:                                     # a mark at the edge takes you there
		if (m["at"] as Vector2).distance_to(p) < MARK + 12.0:
			who = m["pid"]
	if who == "":
		who = _room.who_at(p)
	if who == _room.out:
		who = ""
	if who != "" and who == helping:
		return
	if helping != "":
		if _sheet is PageSheet and _sheet._t < 0.5:       # one press too many on the way here
			return
		_leave_page()
	_by_key = false
	_asked = who
	if who != "":
		_room.walk_to(_room.beside(who))
	else:
		_room.walk_to(_room.to_room(p))
		_ptr = p
		_held = 0.0

# --- at a desk ----------------------------------------------------------------------------------------------

## Somebody else's page in front of you: see what is the matter with it, do a bit, and they do the rest.
## Walk off whenever you like. With `asked` false it is a page you start together, a part each.
func _help(pid: String, asked := true) -> void:
	busy = "sheet"
	helping = pid
	_asked = ""
	_room.helping = pid
	_shut = -1.0
	_their = -1.0
	if _room.teacher.position.distance_to(_room.beside(pid)) > 12.0:
		_room.walk_to(_room.beside(pid))
	var d: Dictionary
	if asked:
		var back: bool = work.desks[pid]["came"] > 0
		var was: String = work.state(pid)
		d = work.come(pid, cast["who"] if model.audible() else "")
		var said: int = work.log.filter(func(e): return e["what"] == "visit").size() % 3        # never says which kind of trouble it is
		_say(pid, Lines.say("h_ticked" if d["page"].tick_before else ("h_back" if back else ("h_quiet" + ["", "_2"][said % 2] if was == "quiet" else "h_look" + ["", "_2", "_3"][said]))), 3.2)
		_sheet = PageSheet.new()
		_sheet.position = Vector2(8, 420)
		_sheet.size = Vector2(944, 112)
		_page.add_child(_sheet)
		_sheet.setup(d["page"])
		_sheet.think = float(work.T["think"])
		_sheet.skin = WorkRoom.SKIN.get(pid, _sheet.skin)
		_sheet.acted.connect(func(_w): _tell_hint(""))
		_sheet.acted.connect(func(w):
			if w in ["draw", "line"] and _sheet.note == Lines.say("h_can_blank"):
				_sheet.note = "")                # it is not empty any more
		_sheet.acted.connect(_on_page)
		_sheet.finished.connect(_page_done)
		_pages += 1
		_sheet.note = Lines.say("h_hands") if _pages <= 2 or not _ticked and _pages <= 6 else (Lines.say("h_free") if _pages <= 4 else "")
		var kind: String = d["page"].kind
		if kind in ["blank", "extra"] and not _new_kinds.has(kind):         # what a finger can do here, the first time it can
			_new_kinds[kind] = true
			_sheet.note = Lines.say("h_can_" + kind)
		_sheet.grab_focus()
		Sfx.play("cards", -6.0)
		return
	else:
		_lent_n += 1
		d = {"kind": "", "parts": [6, 8, 5][_lent_n % 3], "cells": {}, "need": 2}
		_lent = d
		_say("teacher", Lines.say("paper_work"), 2.4)
	_sheet = ShadeStrip.new()
	_sheet.position = Vector2(8, 420)
	_sheet.size = Vector2(944, 112)
	_page.add_child(_sheet)
	_sheet.setup(int(d["need"]), int(d["parts"]), true, false)
	_sheet.turns = true
	_sheet.pace = float(work.T["their_pace"])
	for c in d["cells"]:
		_sheet.done.append(int(c))
		for k in ShadeStrip.COLS:
			_sheet._hit[int(c)][k] = true
		if d["cells"][c]:
			_sheet._theirs[int(c)] = true
	_sheet.part_done.connect(_on_part)
	_sheet.touched.connect(func(): _tell_hint(""))
	_sheet.note = Lines.say("h_leave") if _lent_n < 2 else ""
	_sheet.grab_focus()
	Sfx.play("cards", -6.0)

## You did something of theirs: they say so, once.
func _on_page(what: String) -> void:
	if what == "fine_line":
		_sheet.note = Lines.say("h_fine_line")
	if what == "miss" and work.desks[helping]["page"].kind == "blank" and not work.desks[helping].has("missed"):
		work.desks[helping]["missed"] = true
		_say(helping, Lines.say("h_uneven"), 2.4)
	_ticked = _ticked or what == "tick"
	if work.desks[helping]["page"].over == 1 and what in ["line", "number", "shade", "draw", "rub"] and not work.desks[helping].has("told"):
		work.desks[helping]["told"] = true
		_say(helping, Lines.say("h_mine" + ("" if _pages % 2 == 1 else "_2")), 2.4)

func _page_done() -> void:
	var p: RefCounted = work.desks[helping]["page"]
	_shut = 1.0
	if not p.is_done():                                 # your tick: the page goes back, and they go on with it
		_shut = 0.7
		_say(helping, Lines.say("h_nod" + ("" if _pages % 2 == 1 else "_2")), 2.4)
	elif p.all_yours():
		_shut = 1.6
	else:
		_say(helping, Lines.say(("h_right" if p.ticked and p.over == 0 else "h_done_" + p.kind) + ("" if _pages % 4 < 2 or p.kind == "fine" and not p.ticked else "_2")).format({"n": p.parts, "w": p.first}), 2.4)

func _praise() -> String:
	_praised += 1
	return "name_work" if _praised % 2 == 1 else "name_work_2"

func _on_part(_n: int) -> void:
	var cell: int = _sheet.done.back()
	var theirs: bool = _sheet._theirs.has(cell)
	_lent["cells"][cell] = theirs
	if _lent["cells"].size() >= 2:
		_sheet.open = false
		_shut = 1.0
		var hard: bool = helping == cast["who"] and model.cause == "hard" and model.fit < 1.0
		target = helping
		_did("paper")
		_say(helping, Lines.say("oh" if hard else ("h_done_2" if helping == cast["who"] and model.cause == "hard" else "know")), 2.4)
		if hard:
			_room.seats[helping]["paper"] = maxf(1.0, float(_room.seats[helping]["paper"]))
	elif not theirs:
		_sheet.open = false
		_their = float(work.T["think"])
	else:
		_sheet.open = true
		_their = -1.0

func _page_goes_on(dt: float) -> void:
	if work.desks.has(helping):
		work.desks[helping]["busy"] = not _sheet._move.is_empty()
	if _their > 0.0:
		_their -= dt
		if _their <= 0.0:
			_sheet.shade(_sheet.next_part(), true)
	if _shut > 0.0:
		_shut -= dt
		if _shut <= 0.0:
			_close_page()

func _close_page() -> void:
	if _hint.text == Lines.say("h_keys"):
		_tell_hint("")
	if _lent.is_empty():
		if work.state(helping) == "with":
			if work.desks[helping]["page"].is_done():
				if work.desks[helping]["page"].all_yours():
					_say(helping, Lines.say("h_next"), 3.0)
				work.finish(helping)
			else:                                        # ticked
				work.leave(helping)
			_just_left = helping
			_stayed = -99.0                              # that is settled until you have been somewhere else
	_lent = {}
	if _sheet != null:
		_sheet.set_process(false)                       # put away: it has nothing more to say this frame
		_sheet.queue_free()
	_sheet = null
	helping = ""
	_room.helping = ""
	busy = ""

func _leave_page(say := true) -> void:
	_sheet.hurry()                                   # a part already being shaded counts
	if _lent.is_empty() and not work.desks[helping]["page"].is_done() and not work.desks[helping]["page"].ticked:
		var going: bool = work.desks[helping]["page"].ready()
		work.leave(helping, not say)
		_just_left = helping
		_stayed = 0.0
		if say:
			_unsay(helping)
			_say("teacher", Lines.say("h_yours" if going else "h_later"), 2.0)
		_shut = -1.0
		_lent = {"left": true}                         # nothing to finish
	_close_page()

func _use(id: String) -> void:
	if not playing or busy != "" or target == "" or (_tray[id] as Button).disabled:
		return
	if id == "paper":
		_tell_hint("")
		_help(target, false)
	else:
		super(id)

func _on_tray_input(_e: InputEvent, _id: String, _b: Button) -> void:
	pass                                             # you are already beside them: nothing to drag there

func _show_help(id: String) -> void:
	if _room is WorkRoom and busy == "" and _room.ledge:
		_tell_hint(Lines.say("d_" + id) if id != "" else "")

## One hand up works from anywhere, and with a page in front of you.
func _raise_hand() -> void:
	if not playing or _signal_off > 0.0 or not model.phase in ["calm", "loud", "stopping"]:
		return
	_signal_off = 1.6
	var n := clampi(roundi(8.0 * model.pull()), 2, 8)
	model.respond("signal")
	_room.gather(n, 0.07)

func _tell_hint(t: String) -> void:
	super(t)
	if _room is WorkRoom:
		_hint.position.x = 480.0 - _hint.get_combined_minimum_size().x * 0.5
		_hint.position.y = (412.0 if _room.ledge else 532.0) - _hint.get_combined_minimum_size().y

func _go_on() -> void:
	pass

# --- speech: beside the speaker, in the gap between two desks ------------------------------------------------------

func _say(who: String, text: String, secs := 3.0) -> void:
	if not _room is WorkRoom:
		super(who, text, secs)
		return
	_unsay(who)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.speech(9))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(p)
	_page.move_child(p, _marks.get_index())
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", UiText.fs(14))
	l.add_theme_color_override("font_color", Color("221a2c"))
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(196.0, l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.fs(14)).x + 4.0)
	p.add_child(l)
	p.draw.connect(func():
		var m := _mouth(who, p.get_meta("side", 1.0)) - p.position
		if Rect2(Vector2.ZERO, p.size).grow(3.0).has_point(m):
			return
		if absf(p.get_meta("side", 1.0)) > 1.5:           # from above the head
			var on := clampf(m.x, 14.0, p.size.x - 14.0)
			p.draw_colored_polygon(PackedVector2Array([Vector2(on - 8, p.size.y - 2), Vector2(on + 8, p.size.y - 2), m]), Color("221a2c"))
			return
		var y := clampf(m.y, 14.0, p.size.y - 14.0)
		var x := p.size.x - 2.0 if m.x > p.size.x * 0.5 else 2.0
		p.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 8), Vector2(x, y + 8), Vector2(m.x, m.y)]), Color("221a2c")))
	_bubbles[who] = p
	_since[who] = Time.get_ticks_msec()
	_said_at[who] = Time.get_ticks_msec() + int(secs * 1000.0)
	_place_bubbles()

func _mouth(who: String, side := 0.0) -> Vector2:
	if absf(side) > 1.5:
		return _room.to_page(_room.teacher.position + Vector2(0, -150) if who == "teacher" else _room.seat_pos(who) + Vector2(0, -172))
	if who == "teacher":
		return _room.to_page(_room.teacher.position + Vector2(34.0 * side, -92))
	return _room.to_page(_room.seat_pos(who) + Vector2(40.0 * side, -112))

## Beside the mouth (1, -1), or over the head, leaning one way (2, -2).
func _where(who: String, side: float, size_: Vector2) -> Rect2:
	var m := _mouth(who, side)
	var wide: float = _page.position.x
	if absf(side) > 1.5:
		return Rect2(Vector2(clampf(m.x + (size_.x * 0.5 - 24.0) * signf(side) - size_.x * 0.5, 4.0 - wide, 956.0 + wide - size_.x), maxf(m.y - 12.0 - size_.y, 6.0)), size_)
	var at := Vector2(m.x + 14.0 if side > 0.0 else m.x - 14.0 - size_.x, m.y - size_.y * 0.5)
	var low := 410.0
	if who == "teacher" and _room.teacher.position.y > 385.0 and not _room.ledge:      # at the front: on the open floor, under the desks
		at.y = _room.to_page(Vector2(0, 358)).y
		low = 534.0
	return Rect2(Vector2(clampf(at.x, 4.0 - wide, 956.0 + wide - size_.x), clampf(at.y, 76.0, low - size_.y)), size_)

## The side with the fewest faces and desks under it.
## `held`: the side it lies on now, 0 for none. It only crosses over when the other side is much freer.
func _roomy_side(who: String, size_: Vector2, held := 0.0) -> float:
	var cost := func(side: float) -> float:
		var r := _where(who, side, size_)
		var sum := absf(r.get_center().x - _mouth(who, side).x - side * (14.0 + size_.x * 0.5)) * 60.0       # pushed back in from the edge
		if absf(side) > 1.5:
			sum = 300.0 + 60.0 * maxf(0.0, r.end.y + 6.0 - _mouth(who, side).y)
			for c in _room.covers + [Rect2(104, 0, 206, 46)]:       # Leave, the clock and the hand signal lie up there
				sum += r.intersection(c).get_area() * 3.0
		for pid in _room.seats:
			var a: Vector2 = _room.to_page(_room.seat_pos(pid) + Vector2(-46, -178))
			var b: Vector2 = _room.to_page(_room.seat_pos(pid) + Vector2(46, -22))
			sum += r.intersection(Rect2(a, b - a)).get_area()
		for w in _bubbles:
			if w != who:
				sum += r.intersection((_bubbles[w] as Control).get_rect()).get_area() * 2.0
		if who != "teacher":
			sum += r.intersection(Rect2(_room.to_page(_room.teacher.position + Vector2(-36, -152)), Vector2(72, 152) * _room._cam.z)).get_area()
		return sum
	if held != 0.0:
		var other := _freest(cost)
		return other if cost.call(other) + 900.0 < cost.call(held) * 0.6 else held
	return _freest(cost)

func _freest(cost: Callable) -> float:
	var best := 1.0
	for side in [-1.0, 2.0, -2.0]:
		if cost.call(side) < cost.call(best):
			best = side
	return best

func _place_bubbles() -> void:
	if not _room is WorkRoom:
		super()
		return
	for who in _bubbles.keys():
		if Time.get_ticks_msec() > int(_said_at[who]):
			_unsay(who)
			continue
		if who == "teacher" and Time.get_ticks_msec() - int(_since[who]) > 1300 and _room.teacher.position.distance_to(_bubbles[who].get_meta("from", _room.teacher.position)) > 110.0:
			_unsay(who)                              # said back there, to somebody else
			continue
		var p: PanelContainer = _bubbles[who]
		if not p.has_meta("from"):
			p.set_meta("from", _room.teacher.position)
		p.reset_size()
		p.queue_redraw()
		if not p.has_meta("side") or Time.get_ticks_msec() - int(_since[who]) < 350:       # settles once the view has
			p.set_meta("side", _roomy_side(who, p.size))
			p.set_meta("turned", Time.get_ticks_msec())
		elif Time.get_ticks_msec() - int(p.get_meta("turned")) > 700:       # the speaker or the view has moved on
			var side := _roomy_side(who, p.size, p.get_meta("side"))
			if side != p.get_meta("side"):
				p.set_meta("side", side)
				p.set_meta("turned", Time.get_ticks_msec())
		p.position = _where(who, p.get_meta("side"), p.size).position

# --- the end ---------------------------------------------------------------------------------------------------

func _end() -> void:
	over = true
	marks = []
	_marks.queue_redraw()
	_ptr = Vector2.INF
	Sfx.play("bell", -6.0)
	if _signal_b != null:
		_signal_b.hide()
	for who in _bubbles.keys():
		_unsay(who)
	_tell_hint("")
	var up: Array = work.desks.keys().filter(func(p): return work.waits(p))
	RealClassLog.add({"lesson": "work", "who": cast["who"], "cause": model.cause, "seed": cast["seed"], "play": cast["play"], "language": Lines.lang(), "length": snappedf(model.t, 0.1),
		"returns": model.returns, "agreed": model.agreed, "events": model.log, "work": work.log, "waiting": up}, log_path)
	await _wait(0.9)
	var r: Control = Review.new()
	add_child(r)
	r.build_work(model, cast["who"], work, up)
	r.keep(_page.get_node("Leave"))
	r.again.connect(func(): SceneRouter.change_scene("res://scenes/realclass/WorkTime.tscn", {"from": from}))
	r.closed.connect(_leave)

func probe() -> Dictionary:
	var out := super()
	if out.is_empty() or not _room is WorkRoom:
		return out
	var k := get_viewport().get_screen_transform()
	var spot := func(v: Vector2) -> Array: var q: Vector2 = k * (v + _page.position); return [q.x, q.y]
	out["helping"] = helping
	out["ledge"] = _room.ledge
	out["me"] = [_room.teacher.position.x, _room.teacher.position.y]
	out["states"] = {}
	for pid in _room.seats:
		out["states"][pid] = work.state(pid)
	out["marks"] = marks.map(func(m): return [m["pid"], m["what"]] + spot.call(m["at"]))
	out["seat"] = {}
	for pid in _room.seats:
		out["seat"][pid] = spot.call(_room.to_page(_room.seat_pos(pid) + Vector2(0, -90)))
	out["seen"] = _room.seats.keys().filter(func(p): return _room.on_page(p))
	out["mine"] = _sheet != null and _sheet.open
	out["cells"] = _sheet.done if _sheet is ShadeStrip else []
	if _sheet is PageSheet:
		var p: RefCounted = _sheet.page
		var here := func(x: float, y: float) -> Array: return spot.call(_sheet.position + Vector2(x, y))
		out["page"] = {"kind": p.kind, "parts": p.parts, "off": p.off, "want": p.want, "ready": p.ready(), "wrote": p.wrote, "touched": p.touched.size(), "open": _sheet.open, "over": p.over, "drawn": p.drawn.keys(), "on": p.cells.keys(),
			"lines": range(p.lines.size()).map(func(i): return here.call(_sheet._x(p.lines[i]), 56.0)), "right": range(p.lines.size()).map(func(i): return here.call(_sheet._x(i + 1.0), 56.0)),
			"cells": range(p.parts).map(func(i): return here.call(_sheet._cell(i).get_center().x, 56.0) + [p.cells.has(i)]), "box": here.call(_sheet.box().get_center().x, 56.0), "number": here.call(52.0, 80.0)}
	out["noise"] = model.audible()
	out["work"] = work.log
	return out

## Whoever you stopped beside, or nobody.
func _set_target(pid: String) -> void:
	if not _room is WorkRoom:
		super(pid)
	elif pid != target:
		target = pid
		_room.chosen = pid
		if pid != "" and pid != _asked:
			_asked = ""
