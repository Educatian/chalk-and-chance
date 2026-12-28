extends Control
## The school on the first page. Behind five windows, small things happen that no lesson plan has in
## it: a hand, a note, a look outside, a pencil on the floor, one book for two. Clicking a window
## makes a pupil there say one line. Scenery only: nothing here is scored, saved to the game or logged.
## Art: tools/art/v3/title_front.py. World units are texels, shown x2.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const Walker = preload("res://scenes/overworld/Walker.gd")
const TitleLines = preload("res://scripts/TitleLines.gd")
const DIR := "res://assets/v3/title/"
const Z := 2.0
const SCENES := ["hand", "note", "gaze", "pencil", "share"]
const LASTS := {"hand": 5.4, "note": 6.0, "gaze": 6.4, "pencil": 6.0, "share": 6.4}
const STILL := {"hand": 1.4, "note": 1.25, "gaze": 2.0, "pencil": 1.05, "share": 3.0}   # reduced motion: the telling moment
const PUPILS := ["noah_g5_fractions", "priya_quiet", "marcus_volatile", "meilin_anxious", "sam_withdrawn",
	"talia_dominator", "deshawn_offtask", "riley_avoidant", "diego_ell", "jordan_skeptic"]
const HOLES := [Rect2(236, 78, 68, 42), Rect2(321, 74, 60, 42), Rect2(398, 78, 68, 42), Rect2(236, 138, 68, 42), Rect2(398, 138, 68, 42)]
const DESK := 9.0
const ARRIVING := ["extra_a", "extra_b", "extra_c", "extra_d"]
const DOOR := Vector2(351, 196)
const TEACHER_AT := Vector2(336, 252)
## Sky, building and what the clock says. The rooms keep their own light.
const LIGHTS := [
	{"id": "morning", "sky": Color.WHITE, "school": Color.WHITE, "clock": 8 * 60 + 5},
	{"id": "rain", "sky": Color(0.66, 0.71, 0.78), "school": Color(0.80, 0.84, 0.90), "clock": 10 * 60 + 20},
	{"id": "afternoon", "sky": Color(1.0, 0.90, 0.76), "school": Color(1.0, 0.94, 0.83), "clock": 14 * 60 + 40}]
const VISITS := "user://title_visit.txt"
static var _visit := -1
static var same_visit := false            # switching the language is not a new visit

const PRINCIPAL_AT := Vector2(300, 232)
static var _found := false                # someone has clicked a window: no more hints
var _hint: Node2D
var _hint_t := -3.2
var _hint_i := 0
var light: Dictionary
var home: Control                         # what Enter should press: the Play button
var windows: Array = []                   # {scene, lead, partner, t, ...}
var _yard: Node2D
var _people: Node2D
var _teacher: Node2D
var _principal: Node2D
var _door: Sprite2D
var _flag: Sprite2D
var _rain: Sprite2D
var _hands: Node2D
var _clouds: Array = []
var _queue: Array = []
var _next_scene := 0.9
var _next_walk := 2.2
var _walk_i := 0
var _t := 0.0
var _moving := true
var _bubble: Control
var _bubble_left := 0.0
var _speaker := {}
var _entering := Callable()

## Who has which part on visit `n`: over ten visits every pupil has each of the ten parts once, and
## never the same one twice running.
static func parts_for(n: int) -> Array:
	var out: Array = []
	for s in SCENES:
		out.append({"scene": s, "lead": "", "partner": ""})
	for i in PUPILS.size():
		var slot := (i + 3 * n) % PUPILS.size()
		out[slot / 2]["lead" if slot % 2 == 0 else "partner"] = PUPILS[i]
	return out

static func _count_visit() -> int:
	if same_visit and _visit >= 0:
		same_visit = false
		return _visit
	if OS.is_debug_build() and OS.has_feature("web"):      # ?dev_visit=3 shows that visit, for screenshots
		var asked := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('dev_visit') || ''", true))
		if asked.is_valid_int():
			_visit = int(asked)
			return _visit
	var saved := FileAccess.get_file_as_string(VISITS) if FileAccess.file_exists(VISITS) else ""
	_visit = (int(saved) + 1) % 30000 if saved.is_valid_int() else randi() % 30
	var f := FileAccess.open(VISITS, FileAccess.WRITE)
	if f != null:
		f.store_string(str(_visit))
	return _visit

func build(visit := -1) -> void:
	var n := visit if visit >= 0 else _count_visit()
	name = "SchoolFront"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moving = Juice.motion_ok()
	var vp := get_viewport_rect().size
	size = vp
	light = LIGHTS[n % LIGHTS.size()]
	_yard = Node2D.new()
	_yard.scale = Vector2(Z, Z)
	_yard.position = Vector2(floorf((vp.x - 960.0) * 0.5), 0)
	add_child(_yard)
	_pic("sky", _yard, Vector2(-320, 0)).modulate = light["sky"]
	for i in 6:
		var c := _pic("clouds", _yard, Vector2([-30, 190, 404, 520, 640, -170][i], [26, 34, 44, 20, 38, 30][i]), Rect2(i % 4 * 56, 0, 56, 24))
		c.modulate = Color(0.72, 0.75, 0.80) if light["id"] == "rain" else light["sky"]
		_clouds.append(c)
	var cast := parts_for(n)
	for i in cast.size():
		_add_room(cast[i], (i * 2 + n) % HOLES.size(), n + i)
	_door = _pic("doors", _yard, Vector2(331, 142), Rect2(0, 0, 41, 47))
	var grass := Polygon2D.new()          # taller windows: the lawn goes on
	grass.polygon = PackedVector2Array([Vector2(-600, 298), Vector2(1200, 298), Vector2(1200, 1200), Vector2(-600, 1200)])
	grass.color = Color("74b35f") * light["school"]
	_yard.add_child(grass)
	var path := Polygon2D.new()
	path.polygon = PackedVector2Array([Vector2(235, 298), Vector2(467, 298), Vector2(1241, 1200), Vector2(-539, 1200)])
	path.color = Color("ecd8ae") * light["school"]
	_yard.add_child(path)
	_pic("school", _yard, Vector2(-320, 0)).modulate = light["school"]
	_pic("pole", _yard, Vector2(296, 9)).modulate = light["school"]
	_flag = _pic("flag", _yard, Vector2(274, 14), Rect2(0, 0, 32, 24))
	_flag.modulate = light["school"]
	_hands = Node2D.new()
	_hands.position = Vector2(351, 49.5)
	_hands.draw.connect(_draw_clock)
	_yard.add_child(_hands)
	for w in windows:
		_yard.add_child(w["bird"])        # on the sill, in front of the wall
	_people = Node2D.new()
	_people.y_sort_enabled = true
	_people.modulate = light["school"]
	_yard.add_child(_people)
	_principal = Walker.new().setup("principal_reyes", [PRINCIPAL_AT])      # off everyone's way in
	_people.add_child(_principal)
	_teacher = Walker.new().setup("teacher", [TEACHER_AT], 95.0)
	_teacher.face(Vector2.UP)
	_people.add_child(_teacher)
	if light["id"] == "rain":
		_rain = _pic("rain", _yard, Vector2(-320, 0), Rect2(0, 0, 1120, 300))
		_rain.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_hint = Node2D.new()
	_hint.draw.connect(_draw_hint)
	_yard.add_child(_hint)
	for w in windows:
		_add_button(w)
	for i in windows.size():
		_queue.append((i + n) % windows.size())
	for w in windows:
		_pose(w)

func _pic(file: String, parent: Node, at: Vector2, region := Rect2()) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(DIR + file + ".png")
	s.centered = false
	s.position = at
	if region.size != Vector2.ZERO:
		s.region_enabled = true
		s.region_rect = region
	Crisp.on(s)
	parent.add_child(s)
	return s

func _add_room(part: Dictionary, at: int, n: int) -> void:
	var hole: Rect2 = HOLES[at]
	var w := {"scene": part["scene"], "lead": part["lead"], "partner": part["partner"], "hole": hole,
		"t": -1.0, "talk": 0.0, "said": n, "left": n % 2 == 0, "off": n * 0.7}
	var room := Node2D.new()
	room.position = hole.position
	_yard.add_child(room)
	_pic("rooms", room, Vector2.ZERO, Rect2(at * 68, 0, hole.size.x, hole.size.y))
	for who in ["partner", "lead"]:       # the lead is in front: a raised arm crosses the neighbour
		var s := Sprite2D.new()
		s.centered = false
		s.region_enabled = true
		Crisp.on(s)
		room.add_child(s)
		w[who + "_spr"] = s
		w[who + "_tex"] = Art.tex("res://assets/v3/cast/%s_seat.png" % w[who])
		var down := "res://assets/v3/realclass/%s_down.png" % w[who]
		w[who + "_down"] = Art.tex(down) if ResourceLoader.exists(down) else null
	var desk := Polygon2D.new()
	desk.polygon = PackedVector2Array([Vector2(0, hole.size.y - DESK), Vector2(hole.size.x, hole.size.y - DESK), hole.size, Vector2(0, hole.size.y)])
	desk.color = Color("e2c48f")
	room.add_child(desk)
	var edge := Polygon2D.new()
	edge.polygon = PackedVector2Array([Vector2(0, hole.size.y - DESK - 1), Vector2(hole.size.x, hole.size.y - DESK - 1), Vector2(hole.size.x, hole.size.y - DESK), Vector2(0, hole.size.y - DESK)])
	edge.color = Color("8a5a36")
	room.add_child(edge)
	for k in ["lead_page", "partner_page", "thing"]:
		w[k] = _pic("bits", room, Vector2.ZERO, _bit(5))
	var glint := Polygon2D.new()          # just enough shine to read as glass
	glint.polygon = PackedVector2Array([Vector2(3, 0), Vector2(11, 0), Vector2(0, 11), Vector2(0, 3)])
	glint.color = Color(1, 1, 1, 0.45)
	room.add_child(glint)
	var b := _pic("bits", self, Vector2.ZERO, _bit(3))
	remove_child(b)
	b.visible = false
	w["bird"] = b
	windows.append(w)

func _bit(i: int) -> Rect2:
	return Rect2(i * 16, 0, 16, 16)

func _add_button(w: Dictionary) -> void:
	var hole: Rect2 = w["hole"]
	var b := Hands.unlogged(Button.new())
	b.name = "Window_%s" % w["scene"]
	b.set_meta("sfx_silent", true)
	b.accessibility_name = "Classroom window"
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color("ffd34e")
		sb.set_border_width_all({"focus": 4, "hover": 3, "pressed": 4}.get(st, 0))
		b.add_theme_stylebox_override(st, sb)
	add_child(b)
	b.position = _yard.position + hole.grow(3).position * Z
	b.size = hole.grow(3).size * Z
	b.pressed.connect(_ask.bind(w))
	b.gui_input.connect(func(e: InputEvent):      # after a click or tap, Enter still means Play
		if e is InputEventMouseButton and not e.pressed and home != null:
			home.grab_focus.call_deferred())
	w["button"] = b

# --- what happens in the rooms -----------------------------------------------------

func _process(delta: float) -> void:
	if _yard == null:
		return
	_t += delta
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			_hush()
	if not _moving:
		return
	_next_scene -= delta
	if _next_scene <= 0.0:
		_next_scene = 2.9
		var w: Dictionary = windows[_queue[0]]
		_queue.append(_queue.pop_front())
		if w["t"] < 0.0:
			w["t"] = 0.0
	var tick := int(_t * 5.0) != int((_t - delta) * 5.0)
	for w in windows:
		w["talk"] = maxf(0.0, w["talk"] - delta)
		if w["t"] >= 0.0:
			w["t"] += delta
			if w["t"] > LASTS[w["scene"]] and w["talk"] <= 0.0:
				w["t"] = -1.0
				_pose(w)
		if w["t"] >= 0.0 or w["talk"] > 0.0 or tick:      # pupils at work need only a glance now and then
			_pose(w)
	for c in _clouds:
		c.position.x += delta * 1.6
		if c.position.x > 820.0:
			c.position.x = -340.0
	_flag.region_rect.position.x = (int(_t * 7.0) % 6) * 32
	if _rain != null:
		_rain.region_rect.position = Vector2(int(_t * 40.0) % 64, -(int(_t * 210.0) % 64))
	if int(_t) != int(_t - delta):
		_hands.queue_redraw()
		if not _entering.is_valid():      # the grown-ups look about too
			_teacher.face([Vector2.UP, Vector2.UP, Vector2.UP, Vector2.RIGHT, Vector2.UP, Vector2.UP, Vector2.LEFT][int(_t) % 7])
			_principal.face([Vector2.DOWN, Vector2.DOWN, Vector2.RIGHT, Vector2.RIGHT, Vector2.DOWN][int(_t) % 5])
	if not _found:                        # a brief gleam on one window after another: these can be clicked
		_hint_t += delta
		_hint.queue_redraw()
		if _hint_t > 1.3:
			_hint_t = -5.5
			_hint_i += 1
	_next_walk -= delta
	if _next_walk <= 0.0 and not _entering.is_valid():
		_next_walk = randf_range(5.5, 9.0)
		_arrive()
	var near := false
	for p in _people.get_children():
		near = near or (absf(p.position.x - DOOR.x) < 14.0 and p.position.y < 222.0)
	_door.region_rect.position.x = 41 if near else 0

## Where everyone in one window is, `t` seconds into it (below 0: both at work).
func _pose(w: Dictionary) -> void:
	var t: float = w["t"] if _moving else STILL[w["scene"]]
	var width: float = w["hole"].size.x
	var side := 1.0 if w["left"] else -1.0
	var mid := width * 0.5
	var seat := {"lead": mid - side * 16.0, "partner": mid + side * 16.0}
	var to_partner := 3 if side > 0.0 else 2
	var to_lead := 5 - to_partner
	var low := -1 if int((_t + w["off"]) / 1.7) % 2 == 0 else -2       # -1, -2: eyes on the page
	var other := -1 if int((_t + w["off"]) / 1.3) % 2 == 0 else -2
	var lead := low
	var partner := other
	var dip := 0.0
	var top: float = w["hole"].size.y - DESK
	var thing: Sprite2D = w["thing"]
	var bird: Sprite2D = w["bird"]
	thing.visible = t >= 0.0 or w["scene"] == "share"
	bird.visible = false
	w["lead_page"].visible = w["scene"] != "share"
	w["partner_page"].visible = w["scene"] != "share"
	match str(w["scene"]):
		"hand":
			thing.visible = false
			seat["lead"] += side * 3.0    # room for the arm beside the frame
			if t >= 0.0:
				lead = 9 if t < 0.25 or t > 5.1 or (t > 1.6 and t < 2.6 and int(t * 5.0) % 2 == 0) else 4
				partner = to_lead if t > 2.4 and t < 3.8 else other
		"note":
			thing.region_rect = _bit(0)
			var p := clampf((t - 0.7) / 1.1, 0.0, 1.0)
			thing.position = Vector2(lerpf(seat["lead"] + side * 5.0, seat["partner"] - side * 3.0, p) - 8.0, top - 7.0 - sin(p * PI) * 3.0)
			w["partner_page"].visible = p < 1.0
			if t >= 0.0:
				lead = to_partner if t < 3.0 or t > 4.2 else 0
				partner = other if t < 1.1 else to_lead if t < 2.0 or t > 4.2 else -1
		"gaze":
			thing.visible = false
			if t >= 0.0:
				var come := clampf(t / 0.8, 0.0, 1.0)
				var go := clampf((t - 5.4) / 0.8, 0.0, 1.0)
				bird.visible = go < 1.0
				var way := _bird_at(w, come, go, side)
				bird.position = way[0]
				bird.flip_h = way[1]
				var flying := come < 1.0 or go > 0.0
				bird.region_rect = _bit(3 + int(t * (12.0 if flying else 1.6)) % 2)
				lead = to_partner if t > 0.4 else 0
		"pencil":
			var roll := clampf((t - 0.4) / 0.9, 0.0, 1.0)
			var fall := clampf((t - 1.3) / 0.4, 0.0, 1.0)
			thing.region_rect = _bit(6 if fall > 0.0 else 2)
			thing.position = Vector2(seat["lead"] - 8.0 + side * 13.0 * roll, top - 8.0 + 26.0 * fall * fall)
			if t >= 0.0:
				lead = 8 if t < 2.0 and t > 1.0 else -1 if t < 2.6 else 0
				dip = 13.0 * smoothstep(2.0, 2.4, t) * (1.0 - smoothstep(3.6, 4.0, t))      # feeling about for it, hair still in view
				partner = to_lead if t > 1.5 and t < 4.4 else other
				if t > 3.8:
					thing.region_rect = _bit(2)
					thing.position = Vector2(seat["lead"] - 8.0, top - 8.0)
		"share":
			thing.region_rect = Rect2(112, 0, 20, 16)
			var s := smoothstep(0.7, 1.5, t) * (1.0 - smoothstep(5.7, 6.3, t))
			thing.position = Vector2(lerpf(seat["lead"], mid, s) - 10.0, top - 7.0)
			seat["lead"] += side * 2.0 * s
			seat["partner"] -= side * 2.0 * s
			partner = 0
			if t >= 0.0:
				lead = to_partner if t < 1.5 else low
				partner = to_lead if t < 1.2 or (t > 3.9 and t < 4.8) else other
	if w["talk"] > 0.0 and _moving and int(w["talk"] * 7.0) % 2 == 0:
		if _speaker.get("part", "") == "partner":
			partner = 8
		elif lead not in [4, 9]:
			lead = 8
	_show(w, "lead", lead, seat["lead"], dip)
	_show(w, "partner", partner, seat["partner"], 0.0)
	w["lead_page"].position = Vector2(seat["lead"] - 8.0, top - 6.0)
	w["partner_page"].position = Vector2(seat["partner"] - 8.0, top - 6.0)

## The bird's way to the sill and off again, and whether it looks right. It never crosses a face: to the
## lower windows it comes up from the garden, to the upper ones along the ledge between the floors.
func _bird_at(w: Dictionary, come: float, go: float, side: float) -> Array:
	var hole: Rect2 = w["hole"]
	var sill := hole.position + Vector2(hole.size.x * 0.5 - 8.0, hole.size.y - 12.0)
	if hole.position.y > 100.0:
		return [sill + Vector2(side * 26.0, 44.0) * (1.0 - come) + Vector2(-side * 30.0, 44.0) * go, side < 0.0]
	var from := -1.0 if hole.position.x < 300.0 else 1.0 if hole.position.x > 390.0 else side
	var off := maxf(1.0 - come, go)       # out the way it came
	var far := 490.0 if from > 0.0 else 204.0
	return [Vector2(lerpf(sill.x, far, off), sill.y + 11.0 * clampf(off * 6.0, 0.0, 1.0)), (from < 0.0) != (go > 0.0)]

func _show(w: Dictionary, part: String, frame: int, x: float, dip: float) -> void:
	var s: Sprite2D = w[part + "_spr"]
	var sheet: Texture2D = w[part + "_tex"]
	if frame < 0 and w[part + "_down"] != null:
		sheet = w[part + "_down"]
		frame = -1 - frame
	elif frame < 0:                       # two pupils have no such drawing: their eyes are hidden anyway
		frame = 1
	s.texture = sheet
	var y := roundf(dip)
	s.flip_h = frame in [4, 9] and x < w["hole"].size.x * 0.5      # a raised arm goes up on the open side
	var up := 3.0 if frame == 4 else 0.0
	s.region_rect = Rect2(frame * 40, 4, 40, 38.0 - y + up)
	s.position = Vector2(roundf(x) - 20.0, y - up)

## Where the middle of the school is on screen.
func middle() -> float:
	return _yard.position.x + DOOR.x * Z

## While a card lies over the school, it is dimmed and keys pass the windows by.
func quiet(on: bool) -> void:
	_hush()
	_yard.modulate = Color(0.62, 0.66, 0.74) if on else Color.WHITE
	for w in windows:
		w["button"].focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL

## A pupil at the window answers. First the one it is about, next time the neighbour.
func _ask(w: Dictionary) -> void:
	if _entering.is_valid():
		return
	_found = true
	_hint.hide()
	var part := "lead" if not w.get("answered", false) else "partner"
	w["answered"] = part == "lead"
	if part == "lead":
		w["said"] += 1
	if w["t"] < 0.0 or w["t"] > 3.0:
		w["t"] = 0.0
	_say(w, part, TitleLines.spoken(w["scene"], part, w["said"]))

func _say(w: Dictionary, part: String, words: String) -> void:
	_hush()
	Sfx.blip("type")
	w["talk"] = 1.3
	_speaker = {"part": part}
	_bubble_left = 3.6
	_bubble = Control.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble)
	var l := Label.new()
	l.name = "Words"
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = words
	l.add_theme_font_size_override("font_size", 17 + GameState.ui_font_delta())
	l.add_theme_color_override("font_color", Color("2a2030"))
	var box := UiKit.panel("speech")
	_bubble.add_child(box)
	_bubble.add_child(l)                  # measured in the tree, where it has its real font
	var need := l.get_minimum_size() + Vector2(34, 22)
	box.size = need
	l.position = Vector2(17, 11)
	var hole: Rect2 = w["hole"]
	var lower := hole.position.y > 100.0
	var tip_x: float = _yard.position.x + (hole.position.x + (w[part + "_spr"] as Sprite2D).position.x + 20.0) * Z
	var at := Vector2(clampf(tip_x - need.x * 0.5, _yard.position.x + 474.0, size.x - need.x - 8.0), hole.end.y * Z + 20.0 if lower else hole.position.y * Z - need.y - 12.0)
	_bubble.position = at
	var tail := Polygon2D.new()
	var tx := clampf(tip_x - at.x, 24.0, need.x - 24.0)
	tail.color = Color("2a2030")
	var y := 2.0 if lower else need.y - 2.0
	var d := -14.0 if lower else 14.0
	tail.polygon = PackedVector2Array([Vector2(tx - 9, y), Vector2(tx + 9, y), Vector2(tx, y + d)])
	_bubble.add_child(tail)
	_bubble.move_child(tail, 0)
	if _moving:
		_bubble.modulate.a = 0.0
		_bubble.create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.08)

## A light runs round the frame once, with a glint at the corner.
func _draw_hint() -> void:
	if _hint_t < 0.0 or _found:
		return
	var r: Rect2 = windows[_queue[_hint_i % _queue.size()]]["hole"].grow(3)
	var a := sin(clampf(_hint_t / 1.3, 0.0, 1.0) * PI)
	for b in [Rect2(r.position, Vector2(r.size.x, 2)), Rect2(r.position.x, r.end.y - 2, r.size.x, 2), Rect2(r.position + Vector2(0, 2), Vector2(2, r.size.y - 4)), Rect2(r.end.x - 2, r.position.y + 2, 2, r.size.y - 4)]:
		_hint.draw_rect(b, Color(1.0, 0.83, 0.31, a))
	var n := roundf(a * 5.0)
	var c := Vector2(r.end.x - 1.0, r.position.y + 1.0)
	_hint.draw_rect(Rect2(c - Vector2(n, 0), Vector2(n * 2.0 + 1.0, 1)), Color(1, 1, 1, a))
	_hint.draw_rect(Rect2(c - Vector2(0, n), Vector2(1, n * 2.0 + 1.0)), Color(1, 1, 1, a))
	_hint.draw_rect(Rect2(c - Vector2(1, 1), Vector2(3, 3)), Color(1, 1, 1, a))

func _hush() -> void:
	_bubble_left = 0.0
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null

func _draw_clock() -> void:
	var minutes: float = light["clock"] + floorf(_t) / 60.0
	for h in [[minutes / 720.0, 5.0, Color("b5523f"), 2.0], [minutes / 60.0, 8.0, Color("2b2332"), 1.6], [floorf(_t) / 60.0, 9.0, Color("c2453c"), 0.7]]:
		_hands.draw_line(Vector2.ZERO, Vector2.UP.rotated(h[0] * TAU) * h[1], h[2], h[3])
	_hands.draw_circle(Vector2.ZERO, 1.2, Color("2b2332"))

# --- the way in ------------------------------------------------------------------

func _arrive() -> void:
	var y := randf_range(238.0, 262.0)
	var from := Vector2(600.0, y) if _walk_i % 3 != 2 else Vector2(396.0, 332.0)
	var w: Node2D = Walker.new().setup(ARRIVING[_walk_i % ARRIVING.size()], [from, Vector2(372, y), Vector2(DOOR.x + 6.0, 208), DOOR], randf_range(36.0, 46.0))
	_walk_i += 1
	w.done.connect(_through_the_door.bind(w, Callable()))
	_people.add_child(w)

func _through_the_door(w: Node2D, then: Callable) -> void:
	var tw := w.create_tween().set_parallel(true)
	tw.tween_property(w, "modulate:a", 0.0, 0.1).set_delay(0.1)
	tw.tween_property(w, "position:y", w.position.y - 6.0, 0.2)
	tw.chain().tween_callback(func():
		w.queue_free()
		if then.is_valid():
			then.call())

func entering() -> bool:
	return _entering.is_valid()

## The teacher goes up the path and in; `then` runs once, about a second later or when skipped.
func enter(then: Callable) -> void:
	if _entering.is_valid():
		return
	if not _moving:
		then.call()
		return
	_entering = then
	_hush()
	_teacher._route = [Vector2(DOOR.x, 232), DOOR]
	_teacher.done.connect(_through_the_door.bind(_teacher, skip))

func skip() -> void:
	if not _entering.is_valid():
		return
	var then := _entering
	_entering = Callable()
	set_process(false)
	then.call()

## For off-screen checks (Main.gd publishes it in debug web builds).
func probe() -> Dictionary:
	return {"light": light["id"], "entering": entering(), "visit": _visit,
		"said": (_bubble.get_node("Words") as Label).text if _bubble != null and is_instance_valid(_bubble) else "",
		"windows": windows.map(func(w): return [w["scene"], w["lead"], w["partner"], snappedf(w["t"], 0.1), w["button"].position.x + w["button"].size.x * 0.5, w["button"].position.y + w["button"].size.y * 0.5])}
