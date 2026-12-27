extends Control
## The set a one-to-one scene plays on: a close-up of the classroom, the student behind
## their desk, light, focus and reactions. Presentation only. It is told what the rules have
## already decided (shown emotion, meters, a landed move, a win) and never feeds back.
## Reduced motion: every state still reads (light, dim, ring), nothing moves.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const V3 := "res://assets/v3/stage/"
const SEAT := Vector2(480, 256)         # where they lean from
const MID := Vector2(480, 128)          # the student's head, in design pixels

var student: Control                     # the portrait node handed over by the scene
var _cam: Node2D
var _world: Node2D
var _laid: Node2D                       # the pieces left on the desk
var _prop: Sprite2D                     # what this lesson has lying on the desk
var _kick := Vector3.ZERO                # x, y, zoom: the view nudged by a move landing
var _hold := 0.0
var _set_layer: Node2D
var _bg: Sprite2D
var _dim: Polygon2D
var _mood: Polygon2D
var _rays: Node2D
var _holder: Node2D
var _actor: Node2D                      # carries the student across the set
var _desk: Sprite2D
var _chalk: Node2D
var _t := 0.0
var _emotion := "neutral"
var _pose_tw: Tween
var _dim_tw: Tween
var _cam_tw: Tween
var _thinking := false
var _next_mote := 0.0
var _composure := 1.0
var _rng := RandomNumberGenerator.new()

static func available() -> bool:
	return ResourceLoader.exists(V3 + "close_us_window.png")

static func style() -> String:
	return "kr" if bool(GameState.get_setting("korean_classroom", false)) else "us"

## The thing from this lesson that lies on the desk (never an answer). Lessons a teacher brought in
## themselves get a notebook: their topic is not ours to guess.
static func prop_file(scenario_id: String) -> String:
	return "prop_%s.png" % str({"discussion_fractions": "fractions", "independent_fractions": "fractions",
		"group_work_fractions": "fractions", "lecture_fractions": "fractions", "culturally_responsive_intro": "fractions",
		"gym_capstone": "fractions", "custom_comparing_decimals": "decimals", "reading_main_idea": "reading",
		"science_force_motion": "forces"}.get(scenario_id, "notebook"))

## `view`: "window" or "board". `front` = the student's desk in the foreground.
func build(view: String, portrait: Control, front := true) -> void:
	name = "Stage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(960, 540)
	# The set is scenery, not interface: plain 2D nodes, free to run past the screen edge.
	_cam = _node(self, MID)
	var world := _node(_cam, -MID)
	_world = world
	_set_layer = _node(world)
	# Anything past the painted set (very tall windows) continues its wall and floor.
	_flat(_set_layer, Rect2(-600, -600, 2200, 620), Color("b9a583"))
	_flat(_set_layer, Rect2(-600, 520, 2200, 700), Color("c8a475"))
	_bg = _pic(_set_layer, "close_%s_%s.png" % [style(), view], Vector2(-160, -30))
	_mood = _flat(_set_layer, Rect2(-600, -600, 2200, 1800), Color(0.16, 0.20, 0.42, 0.0))
	_dim = _flat(_set_layer, Rect2(-600, -600, 2200, 1800), Color(0.09, 0.06, 0.20, 0.0))
	_rays = _node(world, MID)
	_rays.draw.connect(_draw_rays)
	_actor = _node(world)
	_holder = _node(_actor, SEAT)
	if portrait != null:
		student = portrait
		if student.get_parent() != null:
			student.get_parent().remove_child(student)
		_holder.add_child(student)
		student.position = Vector2(352, -14) - SEAT
		student.size = Vector2(256, 272)
		Crisp.on(student)
	if front:
		_desk = _pic(world, "desk_%s.png" % style(), Vector2(180, 206))
		_prop = _pic(_desk, prop_file(str(Game.current_scenario_id)), Vector2(172, 1))
		_prop.scale = Vector2.ONE             # it rides on the desk, which is already doubled
	_chalk = _node(world)

func set_view(view: String) -> void:
	_bg.texture = Art.tex(V3 + "close_%s_%s.png" % [style(), view])

func _node(parent: Node, at := Vector2.ZERO) -> Node2D:
	var n := Node2D.new()
	n.position = at
	parent.add_child(n)
	return n

func _flat(parent: Node, r: Rect2, col: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	p.color = col
	parent.add_child(p)
	return p

func _pic(parent: Node, file: String, pos: Vector2) -> Sprite2D:
	var t := Sprite2D.new()
	t.texture = Art.tex(V3 + file)
	t.centered = false
	t.position = pos
	t.scale = Vector2(2, 2)
	Crisp.on(t)
	parent.add_child(t)
	return t

## Slot for the wait-time ring: behind the student, in front of the set.
func add_ring(ring: Control) -> void:
	_actor.add_child(ring)
	_actor.move_child(ring, 0)
	ring.position = MID - Vector2(126, 126)
	ring.size = Vector2(252, 252)

# --- entrances ------------------------------------------------------------------

## Dolly in to the desk: set, student and desk settle at different speeds.
func enter() -> void:
	if not Juice.motion_ok():
		return
	for step in [[_set_layer, 46.0, 0.55], [_holder, 120.0, 0.5], [_desk, 190.0, 0.46]]:
		var n: Node2D = step[0]
		if n == null:
			continue
		var home := n.position.x
		n.position.x = home + float(step[1])
		create_tween().tween_property(n, "position:x", home, float(step[2])).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_cam.scale = Vector2(1.07, 1.07)
	_push(1.0, 0.6)

func _push(to: float, dur: float) -> void:
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	_cam_tw = create_tween()
	_cam_tw.tween_property(_cam, "scale", Vector2(to, to), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# --- states the scene reports -----------------------------------------------------

## The student's shown emotion changed: hold their body the way they feel.
func react(emotion: String) -> void:
	_emotion = emotion
	if not Juice.motion_ok() or _holder == null:
		return
	if _pose_tw != null and _pose_tw.is_valid():
		_pose_tw.kill()
	var pose := {"y": 0.0, "rot": 0.0, "sc": 1.0}
	match emotion:
		"excited": pose = {"y": -4.0, "rot": 0.0, "sc": 1.03}
		"proud", "warming": pose = {"y": -4.0, "rot": 0.0, "sc": 1.015}
		"engaged", "curious": pose = {"y": 0.0, "rot": 0.012, "sc": 1.035}
		"confused": pose = {"y": 0.0, "rot": -0.03, "sc": 1.0}
		"shy", "withdrawn": pose = {"y": 9.0, "rot": 0.014, "sc": 0.975}
		"anxious": pose = {"y": 4.0, "rot": 0.0, "sc": 0.985}
	_pose_tw = create_tween()
	if emotion == "excited":
		for h in [-20.0, -9.0]:
			_pose_tw.tween_property(_holder, "position:y", SEAT.y + h, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pose_tw.tween_property(_holder, "position:y", SEAT.y, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	elif emotion == "frustrated":
		for dx in [7.0, -6.0, 4.0, 0.0]:
			_pose_tw.tween_property(_holder, "position:x", SEAT.x + dx, 0.05)
	_pose_tw.tween_property(_holder, "position", SEAT + Vector2(0, float(pose["y"])), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pose_tw.parallel().tween_property(_holder, "rotation", float(pose["rot"]), 0.28).set_trans(Tween.TRANS_SINE)
	_pose_tw.parallel().tween_property(_holder, "scale", Vector2.ONE * float(pose["sc"]), 0.28).set_trans(Tween.TRANS_SINE)

## The room's temperature follows the meters already on screen: a flat class cools down.
func set_mood(engagement: float, composure: float) -> void:
	_composure = composure
	if _mood != null:
		var a := clampf((45.0 - engagement) / 45.0, 0.0, 1.0) * 0.34
		if Juice.motion_ok() and is_inside_tree():
			create_tween().tween_property(_mood, "color:a", a, 0.5)
		else:
			_mood.color.a = a

var _look_tw: Tween

func _still() -> void:
	if _look_tw != null and _look_tw.is_valid():
		_look_tw.kill()
		_actor.position = Vector2.ZERO

## Something moves on the desk: whoever is sitting there looks. The same for everyone, whatever
## they are feeling; their face does not change.
func glance(x01: float) -> void:
	if not Juice.motion_ok() or _holder == null:
		return
	_still()
	var tw := _actor.create_tween()
	_look_tw = tw
	var to := Vector2((x01 - 0.5) * 16.0, 5.0)
	tw.tween_property(_actor, "position", to, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(_actor, "position", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_SINE)

## Both tracks came out the same length: they lean in over the desk to look. It is the same for everyone.
func lean_in() -> void:
	if not Juice.motion_ok() or _holder == null:
		return
	_still()
	var tw := _actor.create_tween()
	_look_tw = tw
	tw.tween_property(_actor, "position", Vector2(0, 16), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_actor, "scale", Vector2(1.04, 1.04), 0.22)
	tw.tween_interval(0.7)
	tw.tween_property(_actor, "position", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_actor, "scale", Vector2.ONE, 0.3)

## What was laid out on the mat stays on the desk, small, where both of you can see it.
func lay_out(mat: Control) -> void:
	if _laid == null:
		_laid = Node2D.new()
		_laid.position = Vector2(536, 211)
		_laid.draw.connect(_draw_laid)
		_chalk.get_parent().add_child(_laid)
	if _prop != null:                         # your pieces take its place
		_prop.visible = mat.pieces.is_empty()
	_laid.set_meta("rows", mat.pieces.map(func(p): return [int(p["lane"]), int(p["u"]), int(p["n"])]))
	_laid.set_meta("unit", 192.0 / float(mat.SETS[mat.kind]["units"]))
	_laid.set_meta("sizes", mat.SETS[mat.kind]["sizes"])
	_laid.queue_redraw()

func _draw_laid() -> void:
	var rows: Array = _laid.get_meta("rows", [])
	if rows.is_empty():
		return
	var u := float(_laid.get_meta("unit"))
	var wide := 0.0
	for r in rows:
		wide = maxf(wide, (r[1] + r[2]) * u)
	_laid.draw_rect(Rect2(-8, -4, wide + 14, 34), Color("221a2c"))
	_laid.draw_rect(Rect2(-6, -2, wide + 10, 30), Color("2f6157"))
	for r in rows:
		var c: Color = [Color("ee7f68"), Color("f0bd4a"), Color("5bb8ae")][(_laid.get_meta("sizes") as Array).find(r[2])]
		var hop := 0.0                         # they jump with the desk, and get turned over while thinking
		if Juice.motion_ok():
			hop = -absf(_kick.z) * (180.0 + 60.0 * float(int(r[1]) % 3))
			if _thinking:
				hop -= maxf(0.0, sin(_t * 4.0 - float(r[1]) * 0.9 - r[0] * 1.6)) * 5.0
		var box := Rect2(r[1] * u, r[0] * 14.0 + roundf(hop), r[2] * u - 2.0, 12)
		_laid.draw_rect(box, c)
		_laid.draw_rect(Rect2(box.position + Vector2(0, 9), Vector2(box.size.x, 3)), c.darkened(0.25))

## Think time: the room steps back and leaves the student in the light.
func focus(on: bool) -> void:
	if on == _thinking:
		return
	_thinking = on
	_fade_dim(0.42 if on else 0.0, 0.5 if on else 0.3)
	if Juice.motion_ok():
		_push(1.035 if on else 1.0, 2.4 if on else 0.4)

func _fade_dim(a: float, dur: float) -> void:
	if _dim_tw != null and _dim_tw.is_valid():
		_dim_tw.kill()
	if not Juice.motion_ok():
		_dim.color.a = a
		return
	_dim_tw = create_tween()
	_dim_tw.tween_property(_dim, "color:a", a, dur)

const Dust = preload("res://scripts/Dust.gd")
const ClassRow = preload("res://scenes/encounter/ClassRow.gd")
const HITS := ClassRow.HITS

## The verdict the rules already gave, felt: a fitting move knocks the desk, lifts the chalk dust
## and a scrap or two, and holds for a breath; too early only taps; a miss sways and stays quiet.
func hit(kind: String) -> void:
	var how: Array = HITS.get(kind, HITS["neutral"])
	Sfx.play(how[0], how[1])
	if not Juice.motion_ok():
		return
	_kick = how[2]
	_hold = how[3]
	if int(how[4]) > 0:
		Dust.burst(_world, Vector2(480, 214), int(how[4]) * 2, int(how[5]), 170.0, 170.0, _actor)

func _move_world(delta: float) -> void:
	if _kick == Vector3.ZERO:
		return
	_hold -= delta
	if _hold <= 0.0:
		_kick = _kick.lerp(Vector3.ZERO, minf(1.0, delta * 11.0))
		if absf(_kick.x) + absf(_kick.y) < 0.1 and absf(_kick.z) < 0.0005:
			_kick = Vector3.ZERO
	_world.scale = Vector2.ONE * (1.0 + _kick.z)
	_world.position = -MID * (1.0 + _kick.z) + Vector2(_kick.x, _kick.y)

## The payoff, only on a real win: the light opens behind the student.
func open_up() -> void:
	_still()
	_fade_dim(0.5, 0.18)
	_mood.color.a = 0.0
	if not Juice.motion_ok():
		_rays.set_meta("grow", 1.0)
		_rays.queue_redraw()
		return
	if _desk != null:                 # only the desk top shows; its front would hang under the words
		_desk.region_enabled = true
		_desk.region_rect = Rect2(0, 0, _desk.texture.get_width(), 55)
	_kick = Vector3(0, 8, 0.05)
	_hold = 0.12
	Sfx.play("knock", 2.0)
	Dust.burst(_world, Vector2(480, 210), 40, 22, 190.0, 300.0, _actor)
	_push(1.10, 0.9)
	var tw := create_tween()
	tw.tween_interval(0.10)
	tw.tween_method(func(v: float):
		_rays.set_meta("grow", v)
		_rays.queue_redraw(), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 12:
		_doodle(i)

## A C or D card: the student still got there, but the light comes down to match the grade.
func settle() -> void:
	if Juice.motion_ok():
		create_tween().tween_property(_rays, "modulate:a", 0.30, 0.6)
	else:
		_rays.modulate.a = 0.30

## The report card takes the right of the screen; the student stays, on the left.
func step_aside() -> void:
	if _desk != null:
		_desk.region_enabled = false
	_fade_dim(0.5, 0.3)
	var to := -326.0
	if not Juice.motion_ok():
		_actor.position.x = to
		_rays.position.x = MID.x + to
		if _desk != null:
			_desk.position.x += to
		return
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_actor, "position:x", to, 0.45)
	tw.tween_property(_rays, "position:x", MID.x + to, 0.45)
	if _desk != null:
		tw.tween_property(_desk, "position:x", _desk.position.x + to, 0.45)
	_push(1.0, 0.45)

func _draw_rays() -> void:
	var g := float(_rays.get_meta("grow", 0.0))
	if g <= 0.0:
		return
	for i in 14:
		var a := TAU * i / 14.0 + _t * 0.12
		var w := 0.13 if i % 2 == 0 else 0.08
		var r := (560.0 if i % 2 == 0 else 430.0) * g
		var c := Color(1.0, 0.86, 0.45, 0.6) if i % 2 == 0 else Color(1.0, 0.95, 0.75, 0.42)
		_rays.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - w) * r, Vector2.from_angle(a + w) * r]),
			PackedColorArray([c, Color(c, 0.0), Color(c, 0.0)]))
	for k in 4:
		_rays.draw_circle(Vector2.ZERO, (190.0 - k * 26.0) * g, Color(1.0, 0.93, 0.68, 0.16))

# --- small air ---------------------------------------------------------------------

func _process(delta: float) -> void:
	if not Juice.motion_ok() or student == null:
		return
	_t += delta
	_move_world(delta)
	if _laid != null and (_thinking or _kick != Vector3.ZERO):
		_laid.queue_redraw()
	# breathing: slower when calm, quicker when wound up
	var rate := 2.0
	match _emotion:
		"excited", "anxious", "frustrated": rate = 3.6
		"withdrawn", "shy", "thinking": rate = 1.5
	_desk_breath(rate)
	student.position = Vector2(352, -14) - SEAT + ClassRow.fidget(_t, 3)
	if _emotion == "thinking":
		_holder.rotation = sin(_t * 0.9) * 0.012
	if _thinking:
		_next_mote -= delta
		if _next_mote <= 0.0:
			_next_mote = 0.34
			_mote(Vector2(480 + _rng.randf_range(-70, 70), 40), 38.0, 1.3)
	if float(_rays.get_meta("grow", 0.0)) > 0.0:
		_rays.queue_redraw()

func _desk_breath(rate: float) -> void:
	var k := sin(_t * rate) * 0.006
	_holder.scale.y = _holder.scale.x * (1.0 + k)

func _mote(at: Vector2, rise: float, life: float) -> void:
	var m := ColorRect.new()
	var s := 4.0 if _rng.randf() < 0.6 else 6.0
	m.size = Vector2(s, s)
	m.position = at
	m.color = Color(1.0, 0.97, 0.88, 0.85)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chalk.add_child(m)
	var tw := m.create_tween().set_parallel(true)
	tw.tween_property(m, "position", at + Vector2(_rng.randf_range(-24, 24), -rise), life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(m.queue_free)

## Chalk drawings that fly out as the idea lands: rings, bars, sparks. Shapes, no answers.
func _doodle(i: int) -> void:
	var d := Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.position = MID
	d.scale = Vector2(0.2, 0.2)
	var kind := i % 4
	var col: Color = [Color("fff8e4"), Color("fbdc82"), Color("7cc8bf"), Color("f8a78a")][i % 4]
	d.draw.connect(_draw_doodle.bind(d, kind, col))
	_chalk.add_child(d)
	var a := TAU * i / 12.0 + 0.2
	var to := MID + Vector2.from_angle(a) * Vector2(330, 170) * _rng.randf_range(0.8, 1.1)
	var tw := d.create_tween()
	tw.tween_interval(0.12 + i * 0.03)
	tw.tween_property(d, "position", to, 0.8).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(d, "scale", Vector2.ONE * 1.2, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(d, "rotation", _rng.randf_range(-0.7, 0.7), 0.8)
	tw.tween_property(d, "modulate:a", 0.0, 1.0)
	tw.tween_callback(d.queue_free)

func _draw_doodle(d: Control, kind: int, col: Color) -> void:
	if kind == 0:
		d.draw_arc(Vector2.ZERO, 15, 0, TAU, 20, col, 3.0)
		d.draw_line(Vector2(0, -15), Vector2(0, 15), col, 3.0)
		d.draw_line(Vector2(-15, 0), Vector2(15, 0), col, 3.0)
	elif kind == 1:
		for k in 5:
			var v := Vector2.from_angle(TAU * k / 5.0 - PI / 2.0)
			d.draw_line(v * 6, v * 17, col, 3.0)
	elif kind == 2:
		d.draw_rect(Rect2(-22, -7, 44, 14), col, false, 3.0)
		d.draw_line(Vector2(0, -7), Vector2(0, 7), col, 3.0)
	else:
		d.draw_polyline(PackedVector2Array([Vector2(-14, 0), Vector2(-4, 10), Vector2(15, -11)]), col, 4.0)
