extends "res://scenes/realclass/RoomView.gd"
## The same class with the desks spread out and the camera following the teacher, who walks where they
## like. The talker behaves exactly as in the lesson at the board; what is new is everyone else working
## on, and the ones who need a hand (WorkModel). It decides nothing.
const Hud := 124.0                       # the ledge at the bottom while you are at a desk
const WIDE := {"priya_quiet": Vector2(20, 345), "deshawn_offtask": Vector2(300, 345), "jordan_skeptic": Vector2(580, 345), "noah_g5_fractions": Vector2(860, 345),
	"talia_dominator": Vector2(160, 215), "marcus_volatile": Vector2(440, 215), "meilin_anxious": Vector2(720, 215), "diego_ell": Vector2(1000, 215)}
const FLOOR := Rect2(-205, 214, 1370, 212)
const ROOM := Rect2(-240, 0, 1440, 430)
const CELL := 20.0
const SPEED := 290.0

var work: RefCounted
var ledge := false                       # something lies on the ledge: keep the desk above it
var helping := ""
var covers: Array = []                   # buttons lying over the picture
var margin := Vector2.ZERO               # how much more than the design page the window shows, each side
var _vel := Vector2.ZERO
var _grid := AStarGrid2D.new()
var _voices := {}
var _murmur := 1.0
var _small: Control
var _low := 0.0

func build(style: String, rules: RefCounted, cast: Dictionary) -> void:
	layout = WIDE
	spots = [Vector2(1138, 345), Vector2(-118, 215)]
	apart_at = 340.0
	reach = 330.0
	super(style, rules, cast)
	_stand.position = Vector2(-165, 398)
	_small = preload("res://scenes/realclass/ShadeStrip.gd").new()      # what the class is working from
	_small.new_figure(4, 6)
	_small.done = [0, 1, 2, 3]
	strip = _small
	teacher.position = Vector2(160, 408)
	_row = 2
	_show_teacher(1)
	var ear := AudioListener2D.new()                # you hear it from where you stand
	teacher.add_child(ear)
	ear.make_current.call_deferred()
	_plan_floor()

func _exit_tree() -> void:
	if is_instance_valid(_small):
		_small.free()

# --- walking anywhere ------------------------------------------------------------------------------

func _blocked(p: Vector2, room := 0.0) -> bool:
	if not FLOOR.has_point(p):
		return true
	for pid in _home:
		var c: Vector2 = _home[pid]
		if Rect2(c.x - 64, c.y - 38, 128, 48).grow(room).has_point(p):
			return true
	return false

func _plan_floor() -> void:
	_grid.region = Rect2i(0, 0, int(FLOOR.size.x / CELL) + 1, int(FLOOR.size.y / CELL) + 1)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = FLOOR.position
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			_grid.set_point_solid(Vector2i(x, y), _blocked(_grid.get_point_position(Vector2i(x, y)), 5.0))

func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 10.0) + 1
	for i in range(1, n + 1):
		if _blocked(a.lerp(b, float(i) / n), 5.0):
			return false
	return true

func _free_cell(p: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var least := INF
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			var c := Vector2i(x, y)
			var d := _grid.get_point_position(c).distance_squared_to(p)
			if d < least and not _grid.is_point_solid(c):
				least = d
				best = c
	return best

func beside(pid: String) -> Vector2:
	return seat_pos(pid) + Vector2(-78, 4)

func walk_to(goal: Vector2) -> void:
	_goal = ""
	for pid in seats:
		if goal.distance_to(beside(pid)) < 1.0:
			_goal = pid
	writing = false
	_vel = Vector2.ZERO
	goal = goal.clamp(FLOOR.position + Vector2(1, 1), FLOOR.end - Vector2(1, 1))
	if _blocked(goal):
		goal = _grid.get_point_position(_free_cell(goal))
	var at := teacher.position
	if at.distance_to(goal) < 2.0:                  # pressed again on arrival: you are there
		_troute = []
		return
	if _clear(at, goal):
		_troute = [goal]
		return
	var way := Array(_grid.get_point_path(_free_cell(at), _free_cell(goal)))
	way.append(goal)
	_troute = []
	while not way.is_empty():                       # straight on for as far as the floor is free
		var i := way.size() - 1
		while i > 0 and not _clear(at, way[i]):
			i -= 1
		at = way[i]
		_troute.append(at)
		way = way.slice(i + 1)

func at_front() -> bool:
	return false

## Held keys: any direction, sliding along the desks.
func steer(dir: Vector2, dt: float) -> void:
	if dir != Vector2.ZERO:
		_troute = []
		_goal = ""
		_still = 0.0
	elif walking() or _vel == Vector2.ZERO:
		return
	_vel = _vel.lerp(dir.limit_length(1.0) * SPEED, 1.0 - exp(-14.0 * dt))
	if dir == Vector2.ZERO and _vel.length() < 12.0:
		_vel = Vector2.ZERO
		_show_teacher(1)
		return
	var p := teacher.position
	var q := p + _vel * dt
	if _blocked(q):
		q = Vector2(q.x, p.y) if not _blocked(Vector2(q.x, p.y)) else (Vector2(p.x, q.y) if not _blocked(Vector2(p.x, q.y)) else p)
	if q == p and dir != Vector2.ZERO:                # flat against a desk: round the nearer corner
		q = _round_corner(p, dir, dt)
	teacher.position = q
	_row = (2 if _vel.x > 0 else 1) if absf(_vel.x) > absf(_vel.y) else (0 if _vel.y > 0 else 3)
	var was := int(_step * 4.0)
	_step += dt
	if int(_step * 4.0) != was:
		Sfx.play("step_a" if was % 2 == 0 else "step_b", -14.0)
	_show_teacher([0, 1, 2, 1][int(_step * 8.0) % 4])

func _round_corner(p: Vector2, dir: Vector2, dt: float) -> Vector2:
	var on := (Vector2(signf(dir.x), 0) if absf(dir.x) > absf(dir.y) else Vector2(0, signf(dir.y))) * 8.0
	var along := Vector2(on.y, on.x) / 8.0
	for d in range(4, 100, 4):
		for way in [along, -along]:
			if not _blocked(p + way * d + on):
				var q: Vector2 = p + way * minf(SPEED * dt, d)
				return p if _blocked(q) else q
	return p

func move_desk(pid: String, to: Vector2) -> void:
	await super(pid, to)
	teacher.position = beside(pid)
	_plan_floor()

# --- the view that follows you ---------------------------------------------------------------------

func _camera(dt: float) -> void:
	var size_ := Vector2(960, 540) + margin * 2.0
	_low = move_toward(_low, Hud if ledge else 0.0, dt * 900.0) if Juice.motion_ok() else (Hud if ledge else 0.0)
	var tall := size_.y - _low
	var z := maxf(1.26, size_.y / ROOM.size.y)
	var at: Vector2 = teacher.position + Vector2(0, -80) + (_vel + (Vector2.ZERO if _troute.is_empty() else (_troute[0] - teacher.position).normalized() * SPEED)) * 0.25
	if _spots_on:                                 # the whole room, to choose a place in
		z = minf(size_.x / ROOM.size.x, tall / ROOM.size.y)
		at = ROOM.get_center()
	elif helping != "":
		at = seat_pos(helping) + Vector2(10, -90)
	if ledge and not _spots_on:                   # both rows' faces and the desk names stay in the picture
		z = maxf(1.2, tall / ROOM.size.y)
	var half := Vector2(size_.x, tall) * 0.5 / z
	var lo := ROOM.position + half
	var hi := ROOM.end - half
	at = Vector2(clampf(at.x, minf(lo.x, hi.x), maxf(lo.x, hi.x)), clampf(at.y, minf(lo.y, hi.y), maxf(lo.y, hi.y)))
	if not _spots_on:                             # up and down it only moves with the ledge
		at.y = 6.0 + half.y if ledge else ROOM.end.y - half.y
	var mid := Vector2(480, -margin.y + tall * 0.5)
	var to := Vector3(mid.x - at.x * z, mid.y - at.y * z, z)
	_cam = _cam.lerp(to, 1.0 if not Juice.motion_ok() or _cam.z == 1.0 and _cam.x == 0.0 else 1.0 - exp(-5.0 * dt))
	position = Vector2(_cam.x, _cam.y)
	scale = Vector2(_cam.z, _cam.z)

## Whether you can see this pupil's face now.
func on_page(pid: String) -> bool:
	var p := to_page(seat_pos(pid) + Vector2(0, -130))
	return not covers.any(func(r): return r.has_point(p)) and p.x > -margin.x + 16.0 and p.x < 960.0 + margin.x - 16.0 and p.y > -margin.y and p.y < 540.0 + margin.y - (Hud if ledge else 0.0)

# --- the class ---------------------------------------------------------------------------------------

func _pose(pid: String, dt: float) -> void:
	var st: String = work.state(pid) if work != null else ""
	if st == "" and stage == "" and pid != out and work != null and work.helpers().has(pid):       # showing the one beside them
		seats[pid]["bang"] = false
		seats[pid]["busy"] = fposmod(_t + float(seats[pid]["off"]), 2.6) < 1.1
		_put(pid, _side(pid, seat_pos(work.helpers()[pid])), 0.0)
		return
	if st == "" or stage != "" or _arm > 0.0 or pid == out or model.phase == "watched":
		super(pid, dt)
		var s: Dictionary = seats[pid]
		if pid != talker and s["busy"] and fposmod(_t * 0.7 + float(s["off"]) * 5.0, 17.0) < 0.9:       # up for a moment, thinking
			s["busy"] = false
			_put(pid, 0, 0.0)
		return
	var s: Dictionary = seats[pid]
	var beat: float = _t + float(s["off"])
	s["bang"] = false
	s["busy"] = false
	var f := 0
	var lift := 0.0
	var wait: float = work.desks[pid]["wait"]
	match st:
		"hand":
			f = 4
			if wait > 12.0:                           # still up, and looking for you
				f = 4 if fposmod(beat, 1.5) < 1.1 else 8
				lift = -absf(sin(_t * 5.0)) * 4.0
		"quiet":                                      # no pencil, eyes on the page, a look your way
			var x := fposmod(beat, 6.0)
			f = 5 if x < 3.4 else (_side(pid, teacher.position) if x < 4.8 else 0)
		"with":
			f = 5 if int(beat * 2.0) % 4 != 1 else 7
			s["busy"] = bool(work.desks[pid].get("busy", false))
			if work.desks[pid]["page"]._last_yours and work.desks[pid]["page"].over > 0 and not s["busy"]:       # you are doing it: pencil down, looking at you
				f = _side(pid, teacher.position)
		"peer":                                       # looking on with the one at the next desk, then trying it
			f = _side(pid, seat_pos(work.desks[pid]["by"])) if fposmod(beat, 3.0) < 1.8 else 5
			s["busy"] = f == 5
		"idle":                                       # and now?
			f = 6 if fposmod(beat, 2.3) < 0.14 else _side(pid, teacher.position)
		"alone":                                      # having a go
			f = 5
			s["busy"] = fposmod(beat, 2.4) < 1.5
		"down":
			f = 5 if fposmod(beat, 5.0) < 3.0 else 0
			lift = 4.0
	_put(pid, f, lift)

func _draw_top(pid: String, n: Node2D) -> void:
	super(pid, n)
	if work == null or not work.desks.has(pid):
		return
	var d: Dictionary = work.desks[pid]               # the sheet they are stuck on, as far as it got
	var ink := Color("221a2c")
	n.draw_rect(Rect2(6, 2, 23, 12), ink)
	n.draw_rect(Rect2(7, 3, 21, 10), Color("fdf8ea"))
	var p: RefCounted = d["page"]
	var w: float = 18.0 / p.parts
	var edges: Array = [0.0] + p.lines + [float(p.parts)]
	for i in p.cells:
		n.draw_rect(Rect2(8.5 + w * edges[i], 5, w * (edges[i + 1] - edges[i]), 6), Color("377a45") if p.cells[i] else Color("2b8288"))
	n.draw_rect(Rect2(8.5, 5, 18, 6), Color("31437a"), false, 0.9)
	for i in p.lines.size():
		var x: float = p.lines[i]
		if p.shown(i):
			n.draw_rect(Rect2(8.2 + w * x, 5, 0.7, 6), Color("31437a"))
	if seats[pid]["busy"] and out != pid:
		var x := 14.0 + (sin(_t * 7.0) * 4.0 if Juice.motion_ok() else 0.0)
		n.draw_line(Vector2(x, 10), Vector2(x + 5, 5), ink, 2.4)
		n.draw_line(Vector2(x, 10), Vector2(x + 5, 5), Color("f0bd4a"), 1.2)
		n.draw_rect(Rect2(x + 2, 8, 4, 4), ink)
		n.draw_rect(Rect2(x + 3, 9, 3, 3), SKIN.get(pid, Color("d9a071")))

func _friend_free() -> bool:
	return work == null or work.state(friend) == "" and not work.helpers().has(friend)

## Stopped in front of somebody: one step to the side, so you do not hide their face.
func _step_aside() -> void:
	if walking() or _vel != Vector2.ZERO or _still < 0.35 or _spots_on or out != "":
		return
	for pid in seats:
		var d := teacher.position - seat_pos(pid)
		if d.y > 0.0 and d.y < 95.0 and absf(d.x) < 62.0:
			walk_to(beside(pid))
			return

# --- what you hear --------------------------------------------------------------------------------------

func sound(pid: String, cue: String, db: float, pitch := 1.0) -> void:
	if not Sfx.enabled or not bool(GameState.get_setting("audio_enabled", true)):
		return
	var key := pid + cue
	if not _voices.has(key):
		var one := AudioStreamPlayer2D.new()          # quieter from far off, and on the side it comes from
		one.bus = "SFX"
		one.stream = Sfx._streams.get(cue)
		one.max_distance = 2600.0
		one.attenuation = 1.3
		one.position = Vector2(0, -90)
		(seats[pid]["h"] as Node2D).add_child(one)
		_voices[key] = one
	var v: AudioStreamPlayer2D = _voices[key]
	v.volume_db = db
	v.pitch_scale = pitch * randf_range(0.96, 1.04)
	v.play()

func _noise(cue: String, db: float) -> void:
	sound(talker, cue, db + 3.0)

## Pencils and paper, here and there: a class at work is never silent.
func _process(dt: float) -> void:
	super(dt)
	if stage != "" or work == null:
		return
	_step_aside()
	_murmur -= dt
	if _murmur <= 0.0:
		_murmur = randf_range(0.35, 1.1)
		var at_work := seats.keys().filter(func(p): return seats[p]["busy"])
		if not at_work.is_empty():
			var pid: String = at_work[randi() % at_work.size()]
			var what := randi() % 8
			sound(pid, "cards" if what == 0 else ("chalk_a" if what < 5 else "chalk_b"), -17.0, 1.5 if what > 0 else 1.2)
