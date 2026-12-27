extends Node2D
## The room as seen from the board: the class faces us, and so does the teacher's back until they
## turn round to write. Shows what the rules (ReturnModel) already decided; it decides nothing.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const RoomStage = preload("res://scenes/overworld/RoomStage.gd")
const Lines = preload("res://scripts/realclass/Lines.gd")
const Dust = preload("res://scripts/Dust.gd")
const Casting = preload("res://scripts/realclass/Casting.gd")
const PASS := 7.2                       # one round of it: turn, send, read, laugh, and back to work
const K := 2.5                          # px per texel for people and desks
const FRONT := Vector2(134, 404)
const FRONT_Y := 404.0
const GREET := Vector2(752, 404)        # beside the door, before the bell
const DOOR := Vector2(896, 404)
const SPOTS := [Vector2(895, 376), Vector2(195, 236)]
const SEATS := {"priya_quiet": Vector2(270, 376), "deshawn_offtask": Vector2(425, 376), "jordan_skeptic": Vector2(580, 376), "noah_g5_fractions": Vector2(735, 376),
	"talia_dominator": Vector2(347, 236), "marcus_volatile": Vector2(502, 236), "meilin_anxious": Vector2(657, 236), "diego_ell": Vector2(812, 236)}
const APART := 200.0                    # further than this and two desks are not next to each other
const SKIN := {"priya_quiet": Color("ce8d5a"), "deshawn_offtask": Color("da9640"), "jordan_skeptic": Color("e7bb80"), "noah_g5_fractions": Color("fac285"),
	"talia_dominator": Color("fcc18a"), "marcus_volatile": Color("f6a558"), "meilin_anxious": Color("f7cd9e"), "diego_ell": Color("f2975d")}
signal arrived

var layout: Dictionary = SEATS           # a wider room has its own places (WorkRoom)
var spots: Array = SPOTS
var apart_at := APART
var reach := 260.0                       # how far the noise pulls at others
var talker := ""                        # who talks this time, and who sits at the next desk
var friend := ""
var chosen := ""                        # the pupil the things on the tray are for
var arrive: Array = []                  # the order they come in
var seats := {}
var teacher: Node2D
var writing := false                    # the teacher is turned to the board
var copying := 0.0                      # the class is copying the picture for this much longer
var model: RefCounted
var near := false
var out := ""                           # up and handing things round
var lines_done := 0
var _tspr: Sprite2D
var _troute: Array = []
var _row := 3
var _step := 0.0
var _t := 0.0
var _cam := Vector3(0, 0, 1)
var _look := Vector2.ZERO
const ACT := 4.3                # one round of: look at you, tap, hold it up, pretend to work
var _act := 0.0
var _back := 0.0                # how long your back has been turned
var _show := 0.0                # the drawing, held up for you to see
var _hum := 0.0
var _spots_on := false
var _gaze := 1.0
var _chalk: Node2D
var _hand: Node2D
var _stand: Node2D
var strip: Control                        # the close-up, for what is on the board
var _nod := 0.0
var _nods := ""
var _home := {}                         # where each desk stands when nobody is dragging it
var _goal := ""                         # who the teacher walked over to
var _still := 0.0
var _draws := RandomNumberGenerator.new()
var _spot_layer: Node2D
var _people: Node2D
var _style := "us"
var _walker: Sprite2D
var _crumbs := 0.0
var _fade := {}
var stage := ""                         # before the bell: door, chat, listen; empty once class starts
var token := false                      # the talking piece lies on the board's ledge
var _up := {}                           # hands going up with the signal: pid -> seconds from now
var _arm := 0.0                         # the teacher's own hand is up for this much longer
var _guest: Node2D
var _coming := 0
var _doorway: Node2D
var _piece: Sprite2D
var _holder := ""
var _down_tex := {}
var _slip: Node2D                        # the note two friends pass
var _pass := 0.0                        # where they are with it, 0 to PASS
var quiz: RefCounted                      # the question nobody answers (SilentModel), once it is asked
var voice := ""                         # speaking to the whole class
var frozen := ""                        # asked with no warning
var pick := ""                          # pointed at with the arrow keys

func build(style: String, rules: RefCounted, cast: Dictionary) -> void:
	_style = style
	model = rules
	talker = cast["who"]
	friend = Casting.friend_of(talker)
	_draws = Casting.rng(cast["seed"], "room", cast["play"])
	arrive = Casting.shuffled(Casting.pupils(), _draws)
	_home = layout.duplicate()
	var bg := Sprite2D.new()
	bg.texture = Art.tex("res://assets/v3/stage/realclass_%s.png" % style)
	bg.centered = false
	bg.scale = Vector2(2, 2)
	bg.position = Vector2(-240, 0)
	Crisp.on(bg)
	add_child(bg)
	_spot_layer = Node2D.new()
	_spot_layer.draw.connect(_draw_spots)
	add_child(_spot_layer)
	_people = Node2D.new()
	_people.y_sort_enabled = true
	add_child(_people)
	for pid in layout:
		_seat(pid)
	teacher = Node2D.new()
	teacher.position = FRONT
	teacher.add_child(_shadow(66, 24))
	_hand = Node2D.new()                       # the signal: an arm straight up, from behind the head
	_hand.draw.connect(func():
		var ink := Color("221a2c")
		_hand.draw_line(Vector2(-10, -70), Vector2(-24, -160), ink, 18.0)
		_hand.draw_line(Vector2(-10, -70), Vector2(-24, -160), Color("c98a48"), 12.0)
		_hand.draw_rect(Rect2(-37, -184, 26, 27), ink)
		for i in 4:
			_hand.draw_rect(Rect2(-37 + i * 6.5, -200 + absf(i - 1.5) * 3.0, 7, 24), ink)
			_hand.draw_rect(Rect2(-35 + i * 6.0, -198 + absf(i - 1.5) * 3.0, 4, 24), Color("f0c39a"))
		_hand.draw_rect(Rect2(-35, -181, 22, 21), Color("f0c39a")))
	_hand.hide()
	teacher.add_child(_hand)
	_tspr = _sprite("cast/teacher_walk.png", Vector2(-16, -61) * K)
	_tspr.region_enabled = true
	teacher.add_child(_tspr)
	_people.add_child(teacher)
	var stand := Node2D.new()                  # the board you teach at; the strip under the room is its close-up
	stand.position = Vector2(46, 398)
	stand.draw.connect(_draw_board.bind(stand))
	_people.add_child(stand)
	_stand = stand
	_chalk = Node2D.new()                      # the arm that draws on the board beside you
	_chalk.draw.connect(func():
		var y := -92.0 + (sin(_t * 11.0) * 8.0 if Juice.motion_ok() else 0.0)
		_chalk.draw_line(Vector2(-6, -62), Vector2(-32, y), Color("221a2c"), 16.0)
		_chalk.draw_line(Vector2(-6, -62), Vector2(-32, y), Color("c98a48"), 10.0)
		_chalk.draw_rect(Rect2(-42, y - 8, 15, 14), Color("221a2c"))
		_chalk.draw_rect(Rect2(-39, y - 5, 9, 8), Color("f0c39a"))
		_chalk.draw_line(Vector2(-40, y - 2), Vector2(-48, y - 7), Color("fdf8ea") if _style == "kr" else Color("cf5550"), 5.0))
	teacher.add_child(_chalk)
	_slip = Node2D.new()
	_slip.z_index = 4
	_slip.draw.connect(func():
		_slip.draw_rect(Rect2(-13, -10, 26, 20), Color("221a2c"))
		_slip.draw_rect(Rect2(-10, -7, 20, 14), Color("fffdf4"))
		_slip.draw_line(Vector2(-10, -7), Vector2(0, 1), Color("9a93a8"), 2.0)
		_slip.draw_line(Vector2(10, -7), Vector2(0, 1), Color("9a93a8"), 2.0))
	_slip.hide()
	add_child(_slip)
	_doorway = Node2D.new()
	_doorway.position = Vector2(916, 402)
	_doorway.draw.connect(_draw_doorway)
	_doorway.hide()
	add_child(_doorway)
	move_child(_doorway, _people.get_index())
	_piece = _sprite("ui/talking_piece.png", Vector2.ZERO)
	_piece.scale = Vector2(1.6, 1.6)
	_piece.centered = true
	_piece.z_index = 5
	_piece.hide()
	add_child(_piece)
	_show_teacher(1)

func _shadow(w: float, h: float) -> Sprite2D:
	return RoomStage.contact_shadow(w, h)

func _sprite(file: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex("res://assets/v3/" + file)
	s.centered = false
	s.scale = Vector2(K, K)
	s.position = at
	Crisp.on(s)
	return s

func _seat(pid: String) -> void:
	var h := Node2D.new()
	h.position = layout[pid]
	_people.add_child(h)
	_down_tex[pid] = [Art.tex("res://assets/v3/realclass/%s_seat.png" % pid), Art.tex("res://assets/v3/realclass/%s_down.png" % pid)]
	var sh := _shadow(104, 34)
	sh.position = Vector2(0, -8)
	h.add_child(sh)
	var body := Node2D.new()
	h.add_child(body)
	var spr := _sprite("realclass/%s_seat.png" % pid, Vector2(-20 * K, -178))
	spr.region_enabled = true
	spr.region_rect = Rect2(0, 0, 40, 64)
	body.add_child(spr)
	var desk := _sprite("props/desk_%s_plain.png" % _style, Vector2(-18 * K, -80))
	h.add_child(desk)
	var top := Node2D.new()             # what lies on the desk, and what is in the air over it
	top.scale = Vector2(K, K)
	top.position = Vector2(-18 * K, -80)
	top.draw.connect(_draw_top.bind(pid, top))
	h.add_child(top)
	var tag := Label.new()                     # a name on the front of each desk
	tag.text = Lines.who(pid)
	tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", Color("4a2f22"))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(-45, -45)
	tag.size = Vector2(90, 20)
	h.add_child(tag)
	seats[pid] = {"h": h, "body": body, "spr": spr, "top": top, "paper": 0.0, "frame": 0, "off": randf() * 5.0, "bang": false, "busy": false}

func seat_pos(pid: String) -> Vector2:
	return (seats[pid]["h"] as Node2D).position

## Where the teacher stands to be beside someone.
func beside(pid: String) -> Vector2:
	return seat_pos(pid) + Vector2(-77, 2)

# --- walking ------------------------------------------------------------------------------------

func walk_to(goal: Vector2) -> void:
	var at := teacher.position
	_goal = ""
	for pid in seats:
		if goal.distance_to(beside(pid)) < 1.0:
			_goal = pid
	_troute = []
	if absf(goal.x - at.x) > 4.0:       # out to the front of the room, along, and up the row
		if at.y < FRONT_Y - 4.0:
			_troute.append(Vector2(at.x, FRONT_Y))
		_troute.append(Vector2(goal.x, FRONT_Y))
	_troute.append(goal)
	writing = false

func walking() -> bool:
	return not _troute.is_empty()

func at_front() -> bool:
	return teacher.position.distance_to(FRONT) < 30.0 and not walking()

## Held arrow keys: along the front, and up between the desks.
func steer(dir: Vector2, dt: float) -> void:
	if dir == Vector2.ZERO:
		return
	_troute = []
	_goal = ""
	_still = 0.0
	writing = false
	var p := teacher.position
	if dir.x != 0.0 and p.y < FRONT_Y - 2.0 or dir.y > 0.0:
		p.y = minf(FRONT_Y, p.y + 230.0 * dt)
		_row = 0
	elif dir.x != 0.0:
		p.x = clampf(p.x + dir.x * 230.0 * dt, 60.0, 860.0)
		_row = 1 if dir.x < 0.0 else 2
	elif dir.y < 0.0:
		var best := 9999.0
		for pid in seats:
			var x := beside(pid).x
			if absf(x - p.x) < absf(best - p.x):
				best = x
		if absf(best - p.x) < 60.0:
			p.x = move_toward(p.x, best, 230.0 * dt)
			p.y = maxf(238.0, p.y - 230.0 * dt)
			_row = 3
	if p != teacher.position:
		_step += dt
	teacher.position = p
	_show_teacher([0, 1, 2, 1][int(_step * 8.0) % 4])

## Whoever the teacher has stopped beside: the one they walked to, or the one they are turned to.
func standing_by() -> String:
	if walking() or _still < 0.12:
		return ""
	if _goal != "" and teacher.position.distance_to(beside(_goal)) < 8.0:
		return _goal
	var best := ""
	var least := 9999.0
	for pid in seats:
		var d := seat_pos(pid) - teacher.position
		if absf(d.x) > 100.0 or absf(d.y) > 60.0 or pid == out:
			continue
		var far := absf(d.x) + (60.0 if _row == 1 and d.x > 20.0 or _row == 2 and d.x < -20.0 else 0.0)
		if far < least - 2.0:
			least = far
			best = pid
	return best

func _face_them() -> void:
	var pid := standing_by()
	if pid != "" and stage in ["", "ask"]:
		var x := seat_pos(pid).x - teacher.position.x
		_row = 3 if absf(x) < 20.0 else (2 if x > 0.0 else 1)
		_show_teacher(1)

func _show_teacher(col: int) -> void:
	_tspr.region_rect = Rect2(col * 32, _row * 64, 32, 64)

func _walk(dt: float) -> void:
	if _troute.is_empty():
		return
	var goal: Vector2 = _troute[0]
	var d := goal - teacher.position
	var go := 300.0 * dt
	if d.length() <= go:
		teacher.position = goal
		_troute.pop_front()
		if _troute.is_empty():
			_row = 2
			_show_teacher(1)
			arrived.emit()
		return
	_row = (2 if d.x > 0 else 1) if absf(d.x) > absf(d.y) else (0 if d.y > 0 else 3)
	teacher.position += d.normalized() * go
	var was := int(_step * 4.0)
	_step += dt
	if int(_step * 4.0) != was:
		Sfx.play("step_a" if was % 2 == 0 else "step_b", -12.0)
	_show_teacher([0, 1, 2, 1][int(_step * 8.0) % 4])

# --- the view -----------------------------------------------------------------------------------

func to_page(p: Vector2) -> Vector2:
	return p * _cam.z + Vector2(_cam.x, _cam.y)

func to_room(p: Vector2) -> Vector2:
	return (p - Vector2(_cam.x, _cam.y)) / _cam.z

func head(pid: String) -> Vector2:
	if pid == "guest":
		return to_page((_guest.position if is_instance_valid(_guest) else DOOR) + Vector2(0, -150))
	return to_page(seat_pos(pid) + Vector2(0, -172))

## Speech from the front of the room goes in the strip between the faces at the back and their names.
func names_top() -> float:
	return to_page(Vector2(0, 189)).y

## The top of the heads in the back row: speech on the wall sits above this.
func back_heads() -> float:
	return to_page(Vector2(0, 64)).y

func in_front_row(pid: String) -> bool:
	return seats.has(pid) and seat_pos(pid).y > 300.0

func teacher_head() -> Vector2:
	return to_page(teacher.position + Vector2(0, -150 if _arm <= 0.0 else -200))

func _camera(dt: float) -> void:
	var to := Vector3(0, 0, 1)
	if not walking() and not _spots_on and out == "":
		for pid in seats:
			if beside(pid).distance_to(teacher.position) < 26.0:
				var z := 1.22                     # closer, with both rows and all their names still in view
				to = Vector3(-z * (70.0 if seat_pos(pid).x < 250.0 else clampf(seat_pos(pid).x - 417.0, 93.0, 158.0)), -30.0, z)
	_cam = _cam.lerp(to, 1.0 if not Juice.motion_ok() else minf(1.0, dt * 6.0))
	position = Vector2(_cam.x, _cam.y)
	scale = Vector2(_cam.z, _cam.z)

func close_up() -> bool:
	return _cam.z > 1.03

func who_at(page: Vector2) -> String:
	var p := to_room(page)
	var best := ""
	for pid in seats:
		var q := seat_pos(pid)
		if Rect2(q.x - 50, q.y - 160, 100, 160).has_point(p) and (best == "" or q.y > seat_pos(best).y):
			best = pid
	return best

func over_desk(page: Vector2, pid: String) -> bool:
	var q := seat_pos(pid)
	return Rect2(q.x - 80, q.y - 180, 160, 215).has_point(to_room(page))

# --- the class ----------------------------------------------------------------------------------

func _side(pid: String, at: Vector2) -> int:       # the frame that looks that way
	var dx := at.x - seat_pos(pid).x
	return 0 if absf(dx) < 20.0 else (2 if dx < 0.0 else 3)

func _process(dt: float) -> void:
	_t += dt
	_walk(dt)
	_still += dt
	near = teacher.position.distance_to(seat_pos(talker)) < float(model.T["near"]["radius"]) and out != talker
	if at_front():
		_row = 1 if writing else 2                 # left to the board, right to the class
		_show_teacher((1 if int(_t * 5.0) % 2 == 0 else 0) if writing and Juice.motion_ok() else 1)
	elif not walking() and _still > 0.12:
		_face_them()
	_gaze = move_toward(_gaze, 1.0 if at_front() and not writing else 0.0, dt * 5.0)
	_chalk.visible = writing and at_front() and _arm <= 0.0
	_hand.visible = _arm > 0.0
	_arm = maxf(0.0, _arm - dt)
	for pid in _up:
		_up[pid] = float(_up[pid]) - dt
	_chalk.queue_redraw()
	_stand.queue_redraw()
	_nod = maxf(0.0, _nod - dt)
	_camera(dt)
	copying = maxf(0.0, copying - dt)
	_show = maxf(0.0, _show - dt * 3.0)
	_friends(dt)
	for pid in seats:
		_pose(pid, dt)
	_spot_layer.queue_redraw()

func _pose(pid: String, dt: float) -> void:
	var s: Dictionary = seats[pid]
	var beat: float = _t + float(s["off"])
	var f := 0
	var lift := 0.0
	s["bang"] = false
	s["busy"] = false
	if _up.has(pid) and float(_up[pid]) <= 0.0 and _arm > 0.0:
		f = 4
	elif stage != "":
		f = _pose_before(pid, s, beat, dt)
	elif model.phase == "watched":
		f = 0 if pid == talker else _side(pid, seat_pos(talker))
		s["bang"] = pid != talker
	elif pid == _nods and _nod > 0.0 and not (pid == talker and model.audible()):
		lift = sin(_nod * 13.0) * 5.0
	elif pid == talker and clued():
		f = _pose_d(s, dt)
		if model.audible():
			lift = -absf(sin(_t * 9.0)) * 5.0 * minf(1.0, float(model.strength))
	elif pid == friend and pair():
		f = _pose_friend(s, beat)
		if model.audible() or _pass > 4.2 and _pass < 5.4:          # laughing
			lift = -absf(sin(_t * 11.0)) * 3.0
	elif model.audible() and pid == friend and not apart() and model.cause == "hard":
		f = _side(friend, seat_pos(talker)) if fposmod(_t, 3.0) < 1.6 else 0
	elif model.spreading() and seat_pos(pid).distance_to(seat_pos(talker)) < reach:
		f = _side(pid, seat_pos(talker))
	elif copying > 0.0:
		f = [5, 7, 5, 5][int(beat * 2.0) % 4]
		s["busy"] = true
	else:
		f = 6 if fposmod(beat, 3.1) < 0.14 else 0
	if s["busy"] and (pid != talker or not clued() and model.cause != "hard"):      # that page stays blank
		_copy(s, float(lines_done), dt * 0.45)
	_put(pid, f, lift)

func _put(pid: String, f: int, lift: float) -> void:
	var s: Dictionary = seats[pid]
	s["frame"] = f
	var low := f in [5, 7]                  # eyes on the page have their own frames here
	(s["spr"] as Sprite2D).texture = _down_tex[pid][int(low)]
	(s["spr"] as Sprite2D).region_rect = Rect2((0 if f == 5 else 40) if low else f * 40, 0, 40, 64)
	(s["body"] as Node2D).position.y = lift if Juice.motion_ok() else 0.0
	(s["top"] as Node2D).queue_redraw()

## Work on a page only ever adds up.
func _copy(s: Dictionary, most: float, step: float) -> void:
	s["paper"] = maxf(float(s["paper"]), minf(most, float(s["paper"]) + step))

## For the first few seconds the talker does what everyone does: nothing gives it away beforehand.
func clued() -> bool:
	return stage == "" and (model.t >= float(model.T["first"]["clue"]) or model.phase != "calm")

## What the talker sounds like, from wherever they sit.
func _noise(cue: String, db: float) -> void:
	Sfx.play(cue, db, 1.0)

func apart() -> bool:
	return _home[talker].distance_to(_home[friend]) > apart_at

## The clue: what the talker does when not (yet) talking.
func _pose_d(s: Dictionary, dt: float) -> int:
	var c: String = model.cause
	var toward := _side(talker, seat_pos(friend))
	var settled: bool = model.fit >= 1.0 and not model.restless()
	if model.audible():
		_hum -= dt
		if _hum <= 0.0:
			_hum = 1.15
			var v := linear_to_db(clampf(float(model.strength), 0.2, 1.2))
			_noise("whisper", v + 1.0)
			if c == "attention":
				_noise("drum", v)
		if c == "attention":
			_show = 1.0
			return [to_you(), 8, to_you(), 8][int(_t * 1.8) % 4]       # to you, and then: did you see?
		if c == "hard":                           # it is the page they are fed up with
			return [5, 8, toward, toward][int(_t * 1.6) % 4]
		return toward                              # to the friend, never to the front
	var write := [5, 7, 5, 5][int(_t * 2.0) % 4] as int
	if settled:
		s["busy"] = copying > 0.0
		if s["busy"]:
			_copy(s, float(lines_done), dt * 0.45)
		return write if s["busy"] else 0
	match c:
		"hard":                               # head down over an empty page, rubbing at nothing
			_crumbs = minf(9.0, _crumbs + dt * 0.35)
			return 5 if fposmod(_t, 5.0) < 4.1 else 0
		"friend":
			if _pass < 5.4:                       # all for one classmate; you might as well not be there
				return toward
			s["busy"] = copying > 0.0
			if s["busy"]:
				_copy(s, maxf(1.0, lines_done * 0.4), dt * 0.3)
			return write if s["busy"] else 0
		"attention":
			if writing or near:                   # nobody looking: it all stops. Somebody right here: glad to work
				_act = 0.0
				if writing and _back < 1.1:       # eyes on your back first
					_back += dt
					return to_you()
				s["busy"] = true
				_copy(s, maxf(1.0, lines_done * 0.6), dt * (0.45 if near else 0.2))
				return write
			_back = 0.0
			var was := _act
			_act = fposmod(_act + dt, ACT)
			if was < 0.9 and _act >= 0.9 or was < 1.3 and _act >= 1.3:
				_noise("drum", -4.0)
			if _act < 0.9:                        # is anybody looking?
				return to_you()
			if _act < 1.7:                        # tap, tap, eyes still on you
				return to_you()
			if _act < 3.1:                        # look what I made
				_show = move_toward(_show, 1.0, dt * 6.0)
				return 8 if _act < 2.2 else to_you()
			s["busy"] = true                      # a second of pretending; the page stays at the first line
			_copy(s, 1.0, dt * 0.15)
			return 5
	return 0

## Two friends with something going on between them: the talker, when that is the reason, and the one it is for.
func pair() -> bool:
	return model.cause == "friend" and clued() and out == "" and model.phase in ["calm", "loud"] and (model.audible() or not (model.fit >= 1.0 and not model.restless()))

## Free to answer: not stuck on a page of their own.
func _friend_free() -> bool:
	return true

func _friends(dt: float) -> void:
	var on := pair()
	_pass = fposmod(_pass + dt, PASS if not model.audible() else 3.6) if on else 0.0
	for p in [talker, friend]:                    # leaning across the gap
		var other: String = friend if p == talker else talker
		var lean: bool = on and (model.audible() or _pass > 0.2 and _pass < 5.2) and (p == talker or _friend_free())
		var b: Node2D = seats[p]["body"]
		b.position.x = move_toward(b.position.x, signf(seat_pos(other).x - seat_pos(p).x) * 9.0 if lean else 0.0, dt * 60.0)
	_slip.visible = on and (not model.audible() or apart()) and not near and _friend_free() and _pass > 1.0 and _pass < 3.0
	var go := smoothstep(1.4, 2.7 if apart() else 2.1, _pass)       # right across the room, if that is where the friend is
	var a := seat_pos(talker) + Vector2(signf(seat_pos(friend).x - seat_pos(talker).x) * 46.0, -92)
	var z := seat_pos(friend) + Vector2(signf(seat_pos(talker).x - seat_pos(friend).x) * 30.0, -84)
	_slip.position = a.lerp(z, go if Juice.motion_ok() else roundf(go)) - Vector2(0, sin(go * PI) * (90.0 if apart() else 34.0))

## The friend: turns round, reads it, laughs, and gets on with the work.
func _pose_friend(s: Dictionary, beat: float) -> int:
	var back := _side(friend, seat_pos(talker))
	if model.audible() or _pass > 0.6 and _pass < 2.2 or _pass >= 4.0 and _pass < 5.4:
		return back
	if _pass >= 2.2 and _pass < 4.0:
		return 5
	s["busy"] = copying > 0.0
	return [5, 7, 5, 5][int(beat * 2.0) % 4] if s["busy"] else 0

## The talker's look at you, wherever you stand.
func to_you() -> int:
	return _side(talker, teacher.position)

func drumming() -> bool:
	return clued() and model.cause == "attention" and model.phase == "calm" and not (model.fit >= 1.0 and not model.restless()) and not writing and not near and _act >= 0.9 and _act < 1.7

# --- before the bell -----------------------------------------------------------------------------------

func _pose_before(pid: String, s: Dictionary, beat: float, dt: float) -> int:
	match stage:
		"door":                               # sat down with a card: straight to work
			if float(s["paper"]) > 0.0:
				s["busy"] = true
				return [5, 7, 5, 5][int(beat * 2.0) % 4]
		"chat":
			if _arm <= 0.0:
				var i := SEATS.keys().find(pid)
				var side := 3 if i % 2 == 0 else 2
				return [side, side, 8, side][int(beat * 2.2) % 4]
		"ask":
			return _pose_ask(pid, s, beat)
		"listen":
			if _holder == pid:
				return 8 if fposmod(_t, 0.5) < 0.3 else 0
			if _holder != "":
				return _side(pid, seat_pos(_holder))
	return 6 if fposmod(beat, 3.1) < 0.14 else 0

# --- the question nobody answers ------------------------------------------------------------------------

## Who turns to whom: next to each other along the row, and the two left over together.
func partners() -> Dictionary:
	var out := {}
	var left := []
	for y in [376.0, 236.0]:
		var row: Array = seats.keys().filter(func(p): return absf(seat_pos(p).y - y) < 70.0)
		row.sort_custom(func(a, b): return seat_pos(a).x < seat_pos(b).x)
		if row.size() % 2 == 1:
			left.append(row.pop_back())
		for i in range(0, row.size(), 2):
			out[row[i]] = row[i + 1]
			out[row[i + 1]] = row[i]
	if left.size() == 2:
		out[left[0]] = left[1]
		out[left[1]] = left[0]
	return out

func listening_to(pid: String) -> bool:
	return not walking() and [pid, partners().get(pid, pid)].any(func(p): return beside(p).distance_to(teacher.position) < 34.0)

func next_to(pid: String, way: String) -> String:
	if pid == "":                             # start from whoever is nearest
		var near_ := seats.keys()
		near_.sort_custom(func(a, b): return beside(a).distance_to(teacher.position) < beside(b).distance_to(teacher.position))
		return near_[0]
	var from := seat_pos(pid)
	var best := pid
	var least := 9999.0
	for p in seats:
		var d := seat_pos(p) - from
		var along: float = {"ui_left": -d.x, "ui_right": d.x, "ui_up": -d.y, "ui_down": d.y}[way]
		var off: float = absf(d.y) * 4.0 if way in ["ui_left", "ui_right"] else absf(d.x) * 0.5
		if along > 10.0 and along + off < least:
			least = along + off
			best = p
	return best

func _pose_ask(pid: String, s: Dictionary, beat: float) -> int:
	if voice == pid:
		return 8 if fposmod(_t, 0.5) < 0.3 else 0
	if frozen == pid:
		return 6 if fposmod(_t, 0.7) < 0.16 else 0
	if frozen != "" or voice != "":
		return _side(pid, seat_pos(frozen if frozen != "" else voice))
	if quiz.phase == "talk":
		var side := _side(pid, seat_pos(partners().get(pid, pid)))
		return [side, side, 8, side][int(beat * 2.2) % 4]
	if pid in quiz.hands:
		return 4
	if quiz.ready.has(pid):                   # thinking it over on paper, then looking up
		s["busy"] = float(quiz.ready[pid]) > 0.0
		return [5, 7, 5, 5][int(beat * 2.0) % 4] if s["busy"] else 0
	if quiz.settled or quiz.said(pid):
		return 6 if fposmod(beat, 3.1) < 0.14 else 0
	# Nobody wants to be the one who gets asked: eyes on the desk, a quick look up, a look aside.
	var turn := fposmod(beat, 5.4)
	if turn < 0.7:
		return 0
	if turn < 1.5:
		return _side(pid, seat_pos(partners().get(pid, pid)))
	return 5

func _draw_ask(pid: String, n: Node2D) -> void:
	var ink := Color("221a2c")
	var move := Juice.motion_ok()
	if pick == pid:
		n.draw_rect(Rect2(-5, 13, 40, 11), Color("f0bd4a"), false, 2.0)
	if quiz.phase == "talk" and pid in quiz.talkers():
		var side := 1.0 if _side(pid, seat_pos(partners().get(pid, pid))) == 3 else -1.0
		var c := Vector2(18 + side * 28.0, -26)
		var got: bool = pid in quiz.cards
		n.draw_rect(Rect2(c - Vector2(12, 7), Vector2(24, 14)), ink)
		n.draw_rect(Rect2(c - Vector2(11, 6), Vector2(22, 12)), Color("bfe3d6") if got else Color("fffdf4"))
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(-side * 11, 0), c + Vector2(-side * 11, 5), c + Vector2(-side * 16, 6)]), ink)
		if got:                                    # heard
			for i in 2:                            # their words, written down: a tick here would read as "right answer"
				n.draw_rect(Rect2(c + Vector2(-7, -3.5 + i * 5), Vector2(14 - i * 5, 2)), Color("2b8288"))
		else:
			for i in 3:
				var up := maxf(0.0, sin(_t * 6.0 - i)) * 2.0 if move else 0.0
				n.draw_rect(Rect2(c + Vector2(-7.5 + i * 6, -1.5 - up), Vector2(3, 3)), ink)
	if quiz.ready.has(pid) and float(quiz.ready[pid]) <= 0.0 and frozen == "" and voice == "" and quiz.can_act():
		n.draw_rect(Rect2(33, -14, 14, 17), ink)          # a page held up: something is written on it now
		n.draw_rect(Rect2(34, -13, 12, 15), Color("fffdf4"))
		for i in 3:
			n.draw_rect(Rect2(36, -10 + i * 4, 8 - i * 2, 1.6), Color("31437a"))
	if frozen == pid:
		for i in 2:
			var y := -36.0 + i * 7.0 + (fposmod(_t * 4.0, 3.0) if move else 0.0)
			n.draw_rect(Rect2(33 + i * 4, y - 1, 5, 7), ink)
			n.draw_rect(Rect2(34 + i * 4, y, 3, 5), Color("9fd3ea"))

## The class puts its hands up one after another; `n` of them join in.
func gather(n: int, step: float) -> void:
	_up = {}
	var order := Casting.shuffled(Casting.pupils(), _draws)
	for i in mini(n, order.size()):
		_up[order[i]] = 0.25 + i * step
	_arm = 0.25 + n * step + 0.9
	writing = false
	Sfx.play("lift", -2.0, 0.9)

func empty_room() -> void:
	stage = "door"
	_doorway.show()
	for pid in seats:
		(seats[pid]["spr"] as Sprite2D).visible = false

func arriving() -> bool:
	return _coming > 0

func come_in(pid: String) -> void:
	var n := Node2D.new()
	n.position = DOOR + Vector2(26, 0)
	n.set_meta("pid", pid)
	n.add_child(_shadow(66, 24))
	var w := _sprite("cast/%s_walk.png" % pid, Vector2(-16, -61) * K)
	w.name = "W"
	w.region_enabled = true
	w.region_rect = Rect2(32, 64, 32, 64)
	n.add_child(w)
	_people.add_child(n)
	_guest = n
	if Juice.motion_ok():
		n.modulate.a = 0.0
		n.create_tween().tween_property(n, "modulate:a", 1.0, 0.15)
	await _go(n, DOOR - Vector2(48, 0), 300.0)

func _go(n: Node2D, to: Vector2, speed: float) -> void:
	var from := n.position
	var d := to - from
	var row := (2 if d.x > 0 else 1) if absf(d.x) > absf(d.y) else 3
	var secs := maxf(0.05, d.length() / speed)
	var tw := n.create_tween()
	tw.tween_method(func(t: float):
		n.position = from.lerp(to, t)
		(n.get_node("W") as Sprite2D).region_rect = Rect2([0, 1, 2, 1][int(t * secs * 8.0) % 4] * 32, row * 64, 32, 64), 0.0, 1.0, secs)
	await tw.finished

## The one at the door takes the card and goes to sit down; nobody waits for them to arrive.
func take_seat() -> void:
	var n := _guest
	var pid := str(n.get_meta("pid"))
	_coming += 1
	var card := Node2D.new()
	card.draw.connect(func():
		card.draw_rect(Rect2(-12, -64, 24, 16), Color("221a2c"))
		card.draw_rect(Rect2(-10, -62, 20, 12), Color("fffdf4"))
		card.draw_rect(Rect2(-7, -59, 12, 2), Color("31437a")))
	n.add_child(card)
	var x := beside(pid).x
	await _go(n, Vector2(x, FRONT_Y - 1.0), 430.0)
	if seat_pos(pid).y < 300.0:
		await _go(n, Vector2(x, 240.0), 430.0)
	n.queue_free()
	(seats[pid]["spr"] as Sprite2D).visible = true
	seats[pid]["paper"] = 1.0
	Sfx.play("chair", -12.0, 1.2)
	_coming -= 1

## The talking piece goes to someone's desk, or back to the teacher with "".
func pass_token(pid: String) -> void:
	_holder = ""
	var to := (seat_pos(pid) + Vector2(26, -84)) if pid != "" else teacher.position + Vector2(34, -70)
	if not _piece.visible:
		_piece.position = teacher.position + Vector2(34, -70)
		_piece.show()
	Sfx.play("toss", -6.0)
	var from := _piece.position
	var tw := create_tween()
	tw.tween_method(func(t: float): _piece.position = from.lerp(to, t) - Vector2(0, sin(t * PI) * 60.0), 0.0, 1.0, 0.45 if Juice.motion_ok() else 0.01)
	await tw.finished
	Sfx.play("tock", -4.0)
	_holder = pid

func class_starts(agreed: Array) -> void:
	stage = ""
	_holder = ""
	for pid in seats:                          # the card is done: a new page for everyone
		seats[pid]["paper"] = 0.0
	_doorway.hide()
	_piece.hide()
	token = "token" in agreed

func _draw_doorway() -> void:
	var ink := Color("221a2c")
	var n := _doorway
	n.draw_rect(Rect2(-54, -206, 108, 208), ink)
	n.draw_rect(Rect2(-50, -202, 100, 204), Color("a0703f"))
	n.draw_rect(Rect2(-40, -190, 80, 192), ink)
	n.draw_rect(Rect2(-37, -187, 74, 150), Color("d9e6e2"))          # the hall outside
	n.draw_rect(Rect2(-37, -72, 74, 74), Color("b9a58a"))
	n.draw_rect(Rect2(-37, -76, 74, 5), Color("8a7660"))

## Desk top, in desk texels: the page, what is on it, the hand at work, and the noise in the air.
func _draw_top(pid: String, n: Node2D) -> void:
	var s: Dictionary = seats[pid]
	var ink := Color("221a2c")
	n.draw_rect(Rect2(8, 3, 20, 11), ink)
	n.draw_rect(Rect2(9, 4, 18, 9), Color("fffdf4"))
	for i in mini(int(ceilf(float(s["paper"]))), 6):                # a little bar for each picture they have copied
		var x := 11 + (i % 2) * 8
		var y := 5 + (i / 2) * 3
		n.draw_rect(Rect2(x, y, 6, 2), Color("31437a"))
		n.draw_rect(Rect2(x + 1, y, 2 + i % 3, 1), Color("ec7c66"))
	var skin: Color = SKIN.get(pid, Color("d9a071"))
	var move := Juice.motion_ok()
	if pid == talker and clued() and out != pid and model.cause == "hard" and not (model.fit >= 1.0 and not model.restless()) and model.phase != "watched":
		for i in int(_crumbs):                 # crumbs from an eraser with nothing to rub out
			n.draw_rect(Rect2(9 + (i * 7) % 16, 5 + (i * 5) % 7, 1.6, 1.2), Color("e0706c"))
		var x := 17.0 + (sin(_t * 9.0) * 4.0 if move and not model.audible() else 0.0)
		n.draw_rect(Rect2(x - 3, 7, 9, 6), ink)          # pink, in its blue sleeve, low on a page left empty
		n.draw_rect(Rect2(x - 2, 8, 3, 4), Color("f58f95"))
		n.draw_rect(Rect2(x + 1, 8, 4, 4), Color("4b64a4"))
		n.draw_rect(Rect2(x + 3, 10, 5, 5), ink)
		n.draw_rect(Rect2(x + 4, 11, 4, 4), skin)
	elif s["busy"] and out != pid:
		var x := 14.0 + (sin(_t * 7.0 + float(s["off"])) * 3.0 if move else 0.0)
		n.draw_line(Vector2(x, 10), Vector2(x + 5, 5), ink, 2.4)
		n.draw_line(Vector2(x, 10), Vector2(x + 5, 5), Color("f0bd4a"), 1.2)
		n.draw_rect(Rect2(x + 2, 8, 4, 4), ink)
		n.draw_rect(Rect2(x + 3, 9, 3, 3), skin)
	elif not (pid == out or pid == talker and drumming()):
		n.draw_line(Vector2(31, 5), Vector2(31, 13), ink, 2.4)
		n.draw_line(Vector2(31, 5.6), Vector2(31, 12), Color("f0bd4a"), 1.2)
	if s["bang"]:
		n.draw_rect(Rect2(15, -46, 6, 11), ink)
		n.draw_rect(Rect2(17, -45, 2, 5), Color("fdf8ea"))
		n.draw_rect(Rect2(17, -39, 2, 2), Color("fdf8ea"))
	if stage == "ask":
		_draw_ask(pid, n)
		return
	if pid == chosen and stage == "":          # the things on the tray are for this one
		n.draw_rect(Rect2(-5, 13, 40, 11), Color("f0bd4a"), false, 2.0)
	if pid == pick and stage == "":
		n.draw_rect(Rect2(-7, 11, 44, 15), Color("cf5550"), false, 2.0)
	if pid != talker or out == pid:
		return
	if drumming():                             # tap, tap, tap on the desk edge
		var up := 3.0 if move and fmod(_t, 0.3) < 0.15 else 0.0
		for i in 2:                                 # knock, knock
			var a := Vector2.from_angle(-2.5 + i * 0.8)
			n.draw_line(Vector2(0, -1) + a * 7.0, Vector2(0, -1) + a * 13.0, ink, 1.8)
		n.draw_line(Vector2(11, 0), Vector2(5, 5 - up), ink, 5.4)
		n.draw_line(Vector2(11, 0), Vector2(5, 5 - up), skin, 3.4)
		n.draw_line(Vector2(6, 6 - up), Vector2(-6, 1 + up), ink, 3.6)          # a pencil, tapped on the desk
		n.draw_line(Vector2(6, 6 - up), Vector2(-5, 1.4 + up), Color("f0bd4a"), 2.0)
		n.draw_rect(Rect2(-1, 3 - up, 8, 6), ink)
		n.draw_rect(Rect2(0, 4 - up, 6, 4), skin)
	if _show > 0.05 and model.cause == "attention" and stage == "":       # a drawing of you, held up for you
		var to := 1.0 if teacher.position.x > seat_pos(talker).x else -1.0
		var c := Vector2(18 + to * 24.0, lerpf(6.0, -20.0 + (sin(_t * 8.0) * 1.6 if move else 0.0), _show))
		n.draw_line(Vector2(18 + to * 11.0, 1), c + Vector2(0, 9), ink, 5.4)
		n.draw_line(Vector2(18 + to * 11.0, 1), c + Vector2(0, 9), skin, 3.4)
		n.draw_rect(Rect2(c - Vector2(9, 11), Vector2(18, 22)), ink)
		n.draw_rect(Rect2(c - Vector2(8, 10), Vector2(16, 20)), Color("fffdf4"))
		n.draw_circle(c + Vector2(-1, -3.4), 5.4, Color("7a4a2a"))                 # your hair, your face, your cardigan
		n.draw_rect(Rect2(c + Vector2(-4.4, -4), Vector2(6.8, 5.6)), Color("f3c9a2"))
		n.draw_rect(Rect2(c + Vector2(-3.2, -2.6), Vector2(1.3, 1.8)), ink)
		n.draw_rect(Rect2(c + Vector2(-0.1, -2.6), Vector2(1.3, 1.8)), ink)
		n.draw_rect(Rect2(c + Vector2(-2.4, 0.2), Vector2(2.8, 0.9)), Color("cf5550"))
		n.draw_rect(Rect2(c + Vector2(-6.4, 2.6), Vector2(10.8, 6.4)), Color("c98a43"))
		n.draw_rect(Rect2(c + Vector2(-2.2, 2.6), Vector2(2.4, 6.4)), Color("fdf8ea"))
		n.draw_rect(Rect2(c + Vector2(-2.6, 8.4), Vector2(5.2, 4)), ink)
		n.draw_rect(Rect2(c + Vector2(-1.6, 8.8), Vector2(3.2, 2.8)), skin)
	if model.audible():
		var g := clampf(float(model.strength), 0.62, 1.2)      # in the gap beside the mouth, not over somebody else's desk
		var side := 1.0 if _side(talker, seat_pos(friend)) == 3 else -1.0
		if model.cause == "attention":
			side = -1.0 if teacher.position.x > seat_pos(talker).x else 1.0      # the other hand is busy showing
		var w := 12.0 * g
		var h := 12.0 * g
		var c := Vector2(18 + side * (17.0 + w), -23)
		n.draw_rect(Rect2(c - Vector2(w + 1, h * 0.5 + 1), Vector2(w * 2 + 2, h + 2)), ink)
		n.draw_rect(Rect2(c - Vector2(w, h * 0.5), Vector2(w * 2, h)), Color("fffdf4"))
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(-side * w, -2), c + Vector2(-side * w, 4), c + Vector2(-side * (w + 6), 5)]), ink)
		var last := Vector2.ZERO
		for i in 9:
			var p := c + Vector2(lerpf(-w + 3, w - 3, i / 8.0), sin(i * 2.1 + (_t * 10.0 if move else 0.0)) * h * 0.26)
			if i > 0:
				n.draw_line(last, p, Color("7a4c91") if g > 0.7 else Color("8f7a9c"), 1.8 * g)
			last = p

# --- moving a desk, and a job -------------------------------------------------------------------------

func show_spots(on: bool) -> void:
	_spots_on = on
	_spot_layer.queue_redraw()

## Open floor away from the pupil at the next desk. The same rule for everyone, whoever is talking.
func free_spots() -> Array:
	if chosen == "":
		return []
	return spots.filter(func(p): return _home[chosen].distance_to(p) > 30.0 and _home[Casting.friend_of(chosen)].distance_to(p) > apart_at)

func _draw_board(n: Node2D) -> void:
	var ink := Color("221a2c")
	var face := Color("2f6157") if _style == "kr" else Color("f4f4ee")
	var line := Color("f7f1dd") if _style == "kr" else Color("31437a")
	for x in [-32.0, 26.0]:
		n.draw_rect(Rect2(x, -70, 8, 74), ink)
		n.draw_rect(Rect2(x + 2, -70, 4, 72), Color("a0703f") if _style == "kr" else Color("9aa1ab"))
	n.draw_rect(Rect2(-44, -152, 88, 92), ink)
	n.draw_rect(Rect2(-41, -149, 82, 86), Color("a0703f") if _style == "kr" else Color("c3c8cf"))
	n.draw_rect(Rect2(-36, -144, 72, 76), face)
	if token:                                  # the talking piece, on the ledge where everyone can see it
		n.draw_circle(Vector2(26, -66), 10.0, ink)
		n.draw_circle(Vector2(26, -66), 8.0, Color("f0d29a"))
		n.draw_rect(Rect2(21, -70, 10, 6), ink)
	if strip == null:
		return
	if strip.has_method("draw_small"):
		strip.draw_small(n, line)
		return
	var w: float = 60.0 / strip.b
	for i in strip.b:
		if i in strip.done:
			n.draw_rect(Rect2(-30 + w * i, -124, w, 36), Color("fbdc82") if _style == "kr" else Color("cf5550"))
	n.draw_rect(Rect2(-30, -124, 60, 36), line, false, 3.0)
	for i in range(1, int(strip.b)):
		n.draw_rect(Rect2(-31 + w * i, -124, 2, 36), line)

## A nod, when something is named. The same whatever the cause.
func nod(pid: String) -> void:
	_nod = 0.9
	_nods = pid

func working(pid: String) -> bool:
	return bool(seats[pid]["busy"]) and out != pid and float(seats[pid]["paper"]) >= 0.5

func _draw_spots() -> void:
	if _gaze > 0.01:                           # what the teacher can see: the whole room, until they turn to the board
		var from := FRONT + Vector2(0, -8)
		for w in 3:
			_spot_layer.draw_colored_polygon(PackedVector2Array([from + Vector2(-14, 0), Vector2(20 + w * 30, 200), Vector2(960 - w * 60, 200), Vector2(960 - w * 60, 330 + w * 12), from + Vector2(14, 0)]), Color(1.0, 0.93, 0.62, 0.17 * _gaze))
	if not _spots_on:
		return
	for p: Vector2 in free_spots():
		var r := Rect2(p.x - 48, p.y - 84, 96, 88)
		_spot_layer.draw_rect(r, Color(1, 0.95, 0.7, 0.45))
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			var dx := 18.0 if c.x == r.position.x else -18.0
			var dy := 18.0 if c.y == r.position.y else -18.0
			_spot_layer.draw_line(c, c + Vector2(dx, 0), Color("a06a1c"), 5.0)
			_spot_layer.draw_line(c, c + Vector2(0, dy), Color("a06a1c"), 5.0)

func spot_at(page: Vector2) -> int:
	var p := to_room(page)
	for i in spots.size():
		if Rect2(spots[i].x - 62, spots[i].y - 120, 124, 140).has_point(p) and spots[i] in free_spots():
			return i
	return -1

func hold_desk(page: Vector2) -> void:
	(seats[chosen]["h"] as Node2D).position = to_room(page) + Vector2(0, 40)

## Back to where it stood.
func drop_back() -> void:
	(seats[chosen]["h"] as Node2D).position = _home[chosen]

## Anyone who was moved there before takes the empty place, so a spot is never lost.
func move_desk(pid: String, to: Vector2) -> void:
	show_spots(false)
	var was: Vector2 = _home[pid]
	var tw := create_tween().set_parallel()
	var secs := 0.9 if Juice.motion_ok() else 0.01
	for p in seats:
		if p != pid and _home[p].distance_to(to) < 30.0:
			_home[p] = was
			tw.tween_property(seats[p]["h"], "position", was, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_home[pid] = to
	Sfx.play("chair", 0.0)
	tw.tween_property(seats[pid]["h"], "position", to, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(teacher, "position", to + Vector2(-77, 2), secs + 0.05 if Juice.motion_ok() else 0.01)
	_goal = pid
	await tw.finished
	Sfx.play("knock_soft", -2.0)
	Dust.burst(self, to + Vector2(0, -4), 8, 0, 44.0, 40.0)

## Up from the desk, a sheet for three tables at the front, and back. It takes as long from any seat.
func hand_out(pid: String) -> void:
	out = pid
	var s: Dictionary = seats[pid]
	(s["spr"] as Sprite2D).visible = false
	var n := Node2D.new()
	n.position = seat_pos(pid) + Vector2(-58, 8)
	n.add_child(_shadow(66, 24))
	_walker = _sprite("cast/%s_walk.png" % pid, Vector2(-16, -61) * K)
	_walker.region_enabled = true
	_walker.region_rect = Rect2(32, 0, 32, 64)
	n.add_child(_walker)
	var pile := Node2D.new()
	pile.draw.connect(func():
		pile.draw_rect(Rect2(-15, -66, 30, 14), Color("221a2c"))
		pile.draw_rect(Rect2(-13, -64, 26, 10), Color("fffdf4")))
	n.add_child(pile)
	_people.add_child(n)
	var home := Vector2(seat_pos(pid).x - 58, 400)
	var stops := [home] if seat_pos(pid).y < 300.0 else []
	stops += Casting.ROWS[0].filter(func(p): return p != pid and _home[p] == layout[p]).slice(0, 3).map(func(p): return Vector2(seat_pos(p).x, 400))
	stops.append(home)
	if seat_pos(pid).y < 300.0:
		stops.append(seat_pos(pid) + Vector2(-58, 8))
	var way := 0.0
	var at := n.position
	for q in stops:
		way += at.distance_to(q)
		at = q
	for q in stops:
		await _stroll(n, q, way / 4.4)
		if not is_instance_valid(n):
			return
		if q != home and q.y > 390.0:
			_walker.region_rect = Rect2(32, 3 * 64, 32, 64)
			Sfx.play("cards", -8.0, 1.2)
			await get_tree().create_timer(0.35, false).timeout
			if not is_instance_valid(n):
				return
	n.queue_free()
	(s["spr"] as Sprite2D).visible = true
	out = ""

func _stroll(n: Node2D, to: Vector2, speed: float) -> void:
	if not is_instance_valid(n):
		return
	var d := to - n.position
	var secs := maxf(0.05, d.length() / speed)
	var row := (2 if d.x > 0 else 1) if absf(d.x) > absf(d.y) else (0 if d.y > 0 else 3)
	var tw := n.create_tween()
	tw.tween_method(func(t: float):
		n.position = (to - d).lerp(to, t)
		_walker.region_rect = Rect2([0, 1, 2, 1][int(t * secs * 8.0) % 4] * 32, row * 64, 32, 64), 0.0, 1.0, secs)
	await tw.finished
