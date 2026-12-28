extends Control
## The way between lessons: a school hallway. Every mission is a classroom door, and the menus
## have a place on the wall. Walking here is navigation only: nothing is scored or logged, and
## each door opens the same briefing the mission list opened. World units are texels, shown x2.
const BadgeMoment = preload("res://scenes/ui/BadgeMoment.gd")
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const Walker = preload("res://scenes/overworld/Walker.gd")
const BrandLogo = preload("res://scripts/BrandLogo.gd")
const RoomStage = preload("res://scenes/overworld/RoomStage.gd")
const H := "res://assets/v3/hall/"
const Z := 2.0
const FLOOR := 132.0
const BAY := 104.0
const END := 160.0
const SPEED := 104.0
const WALK_Y := Vector2(141, 164)
const PEOPLE := ["extra_a", "extra_b", "extra_c", "extra_d", "talia_dominator", "diego_ell", "noah_g5_fractions", "meilin_anxious", "jordan_skeptic", "priya_quiet"]
const CHAT := {
	"mr_hollis": "My markers walked off again. If you see them, they answer to Blue.",
	"principal_reyes": "Morning! The rooms with their lights on are ready for you.",
	"extra_a": "We have gym today. I brought both shoes this time.",
	"extra_c": "I'm not late. I'm early for the next one.",
}
static var last_x := -1.0            # come back out of the door you went in

signal near_changed(station: Dictionary)
signal used(station: Dictionary)

var stations: Array = []             # {x, kind, id, radius, node}
var near: Dictionary = {}
var paused := false
var _world: Node2D
var _people: Node2D
var _player: Node2D
var _vel := Vector2.ZERO
var _cam := 0.0
var _width := 0.0
var _goal = null                     # tap-to-walk target
var _goal_station: Dictionary = {}
var _step := 0.0
var _foot := 0
var _next_passer := 1.2
var _arrow: Node2D
var _t := 0.0
var _view := Vector2(960, 540)
var _rng := RandomNumberGenerator.new()
var _signs: Array = []

static func available() -> bool:
	return ResourceLoader.exists(H + "bay_us_0.png")

static func style() -> String:
	return "kr" if bool(GameState.get_setting("korean_classroom", false)) else "us"

## `doors`: [{id, title, badge, state: next/open/cleared/locked}] in the order they line the hall.
func build(doors: Array) -> void:
	name = "Hallway"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = get_viewport_rect().size
	size = _view
	_world = Node2D.new()
	_world.scale = Vector2(Z, Z)
	add_child(_world)
	var under := Polygon2D.new()      # taller windows: the floor simply goes on
	under.polygon = PackedVector2Array([Vector2(-400, 280), Vector2(9000, 280), Vector2(9000, 900), Vector2(-400, 900)])
	under.color = Color("d9cab0") if style() == "us" else Color("d4a870")
	_world.add_child(under)
	var over := Polygon2D.new()
	over.polygon = PackedVector2Array([Vector2(-400, -20), Vector2(9000, -20), Vector2(9000, 1), Vector2(-400, 1)])
	over.color = Color("d9c8a4")
	_world.add_child(over)
	_pic("end_left_%s" % style(), Vector2(-260, 0))
	var x := END
	var plan: Array = [{"s": "import"}]
	for i in range(doors.size()):
		plan.append(doors[i])
		if i == 1:
			plan.append({"s": "trophy"})
		elif i == 3:
			plan.append({"s": "supplies"})
		elif i == 5:
			plan.append({"s": "board"})
	for need in ["trophy", "supplies", "board"]:
		if not plan.any(func(p): return p.get("s", "") == need):
			plan.append({"s": need})
	_people = Node2D.new()
	_people.y_sort_enabled = true
	var focus_x := -1.0
	for i in range(plan.size()):
		var p: Dictionary = plan[i]
		var station: String = p.get("s", "")
		_pic("bay_%s_%d" % [style(), 3 if station != "" else i % 3], Vector2(x, 0))
		if station != "":
			_add_station(station, x)
		else:
			_add_door(p, x)
			if str(p["state"]) == "next":
				focus_x = x + BAY * 0.5
		x += BAY
		if i % 5 == 4:
			_pic("bay_%s_4" % style(), Vector2(x, 0))
			_pic("bay_%s_4" % style(), Vector2(x + BAY, 0))
			if i == 4:                # the school's own name, over the lockers
				var sign_board := UiKit.panel("board")
				sign_board.scale = Vector2(0.5, 0.5)
				_world.add_child(sign_board)
				var logo := BrandLogo.new(2)
				logo.name = "BrandLogo"
				sign_board.add_child(logo)
				logo.position = Vector2(20, 13)
				sign_board.size = logo.size + Vector2(40, 26)
				sign_board.position = Vector2(x + BAY - sign_board.size.x * 0.25, 24)
				_signs.append(sign_board)
			_add_chat(["extra_a", "mr_hollis", "extra_c"][int(i / 5.0) % 3], x + 30.0 + 22.0 * (i % 3), Vector2.DOWN)
			x += BAY * 2.0
	_pic("end_right_%s" % style(), Vector2(x, 0))
	_pic("bench", Vector2(x + 34, FLOOR - 16))
	_width = x + END
	_world.add_child(_people)
	_add_chat("principal_reyes", 128.0, Vector2.DOWN)
	if focus_x < 0.0:
		focus_x = END + BAY * 1.5
	var vee: Node2D = Walker.new().setup("coach_vee", [Vector2(focus_x - 38.0, 143)])
	_people.add_child(vee)
	stations.append({"kind": "vee", "x": focus_x - 38.0, "radius": 11.0, "node": vee})
	_player = Walker.new().setup("teacher", [Vector2(last_x if last_x > 0.0 else focus_x + 4.0, 152)])
	_people.add_child(_player)
	_cam = _cam_goal()
	_place_world()
	_find_near()

func _pic(file: String, pos: Vector2, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(H + file + ".png")
	s.centered = false
	s.position = pos
	Crisp.on(s)
	(parent if parent != null else _world).add_child(s)
	return s

func _add_door(p: Dictionary, x: float) -> void:
	var state := str(p["state"])
	var d := _pic("door_%s_%s" % [style(), "locked" if state == "locked" else "closed"], Vector2(x + 24, FLOOR - 92))
	stations.append({"kind": "door", "id": p["id"], "x": x + BAY * 0.5, "radius": 34.0, "node": d, "state": state})
	if state != "locked":
		_light_pool(x + BAY * 0.5, 0.34 if state == "next" else 0.16)
	# The room's name on a plate over the door, with its badge once that is on your lanyard.
	var plate := UiKit.panel("plate")
	plate.scale = Vector2(0.5, 0.5)
	_world.add_child(plate)
	var l := Label.new()
	l.text = str(p["title"])
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # a long name takes a second line, never dots
	l.clip_text = true                                    # (or an unsized label asks for a letter per line)
	l.add_theme_constant_override("line_spacing", -3)
	l.add_theme_font_size_override("font_size", UiText.fs(13))
	l.add_theme_color_override("font_color", {"next": Color("ffd34e"), "cleared": Color("9fe3b0"), "locked": Color("c6ced3")}.get(state, Color("f2eedd")))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(l)
	l.position = Vector2(6, 1)
	l.custom_minimum_size = Vector2(184, 22)
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var lines := 1 if f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= 182.0 else 2
	l.size = Vector2(184, maxf(22.0, lines * f.get_height(fs) + 1.0))
	plate.size = Vector2(196, l.size.y + 2.0)
	plate.position = Vector2(x + 3, 35)
	_signs.append(plate)
	var badge := str(p.get("badge", ""))
	if state == "cleared" and badge != "":
		var b := Sprite2D.new()
		b.texture = Art.tex("res://assets/ui/badge_%s.png" % badge)
		if b.texture != null:
			b.scale = Vector2.ONE * (18.0 / b.texture.get_width())
			b.position = Vector2(x + 52, 70)
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_world.add_child(b)
	if state == "next":
		_arrow = Node2D.new()
		_arrow.position = Vector2(x + BAY * 0.5, 62)
		_arrow.draw.connect(func():
			_arrow.draw_colored_polygon(PackedVector2Array([Vector2(-8, -6), Vector2(8, -6), Vector2(0, 5)]), Color("221a2c"))
			_arrow.draw_colored_polygon(PackedVector2Array([Vector2(-5, -4.5), Vector2(5, -4.5), Vector2(0, 2)]), Color("ffd34e")))
		_world.add_child(_arrow)

## Names and signs hang just below the menus, however tall those come out (text size, language).
func hang_signs(y: float) -> void:
	for s: Control in _signs:
		s.position.y = (y - _world.position.y) / Z

## Warm light from a lit classroom falls across the floor.
func _light_pool(cx: float, a: float) -> void:
	var p := Polygon2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	p.polygon = PackedVector2Array([Vector2(cx - 22, FLOOR), Vector2(cx + 22, FLOOR), Vector2(cx + 40, FLOOR + 58), Vector2(cx - 40, FLOOR + 58)])
	var hot := Color(1.0, 0.80, 0.42, a)
	p.vertex_colors = PackedColorArray([hot, hot, Color(hot, 0.0), Color(hot, 0.0)])
	_world.add_child(p)

func _add_station(kind: String, x: float) -> void:
	var cx := x + BAY * 0.5
	var spec: Array = {
		"import": ["planning_table", Vector2(cx - 42, FLOOR - 52)],
		"trophy": ["trophy_case", Vector2(cx - 42, FLOOR - 94)],
		"supplies": ["supplies", Vector2(cx - 32, FLOOR - 90)],
		"board": ["noticeboard", Vector2(cx - 42, FLOOR - 98)],
	}[kind]
	var n := _pic(spec[0], spec[1])
	if kind == "board":
		_pic("bench", Vector2(cx - 32, FLOOR - 20))
	elif kind == "supplies":
		_pic("fountain", Vector2(cx - 50, FLOOR - 45))
	elif kind == "trophy":
		var i := 0
		for id in BadgeMoment.ORDER:
			var b := Sprite2D.new()
			b.texture = Art.tex("res://assets/ui/badge_%s.png" % id)
			if b.texture == null:
				continue
			b.scale = Vector2.ONE * (18.0 / b.texture.get_width())
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b.position = Vector2(cx - 24 + 24 * (i % 3), FLOOR - 94 + (27 if i < 3 else 57))
			if not GameState.has_badge(id):
				b.modulate = Color(0.32, 0.42, 0.56, 0.55)
			_world.add_child(b)
			i += 1
	stations.append({"kind": kind, "x": cx, "radius": 34.0, "node": n})

func _add_chat(sheet: String, x: float, dir: Vector2) -> void:
	var w: Node2D = Walker.new().setup(sheet, [Vector2(x, 142)])
	w.face(dir)
	_people.add_child(w)
	stations.append({"kind": "chat", "id": sheet, "x": x, "radius": 13.0, "node": w})

# --- walking ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _player == null:
		return
	var dir := Vector2.ZERO
	if not paused:
		dir = _keys()
		if dir != Vector2.ZERO:
			_goal = null
			_goal_station = {}
		elif _goal != null:
			var d: Vector2 = _goal - _player.position
			if d.length() < 3.0:
				_goal = null
				if not _goal_station.is_empty():
					var st := _goal_station
					_goal_station = {}
					_find_near()
					use(st)
			else:
				dir = d.normalized()
	var want := dir * SPEED * Vector2(1.0, 0.7)
	_vel = _vel.lerp(want, 1.0 - exp(-(16.0 if dir != Vector2.ZERO else 22.0) * delta))
	if _vel.length() > 4.0:
		var before := _player.position
		_player.position = (_player.position + _vel * delta).clamp(Vector2(26, WALK_Y.x), Vector2(_width - 26, WALK_Y.y))
		var moved := (_player.position - before).length()
		_player._row = _player.ROW[(Vector2.RIGHT if _vel.x > 0 else Vector2.LEFT) if absf(_vel.x) > absf(_vel.y) else (Vector2.DOWN if _vel.y > 0 else Vector2.UP)]
		_step += moved
		_player._frame([0, 1, 2, 1][int(_step / 11.0) % 4] if moved > 0.01 else 1)
		if int(_step / 22.0) != _foot:
			_foot = int(_step / 22.0)
			Sfx.play("step_a" if _foot % 2 == 0 else "step_b", -11.0)
		last_x = _player.position.x
		_find_near()
	elif _player._wait == 0.0:
		_player._frame(1)
	# The camera looks a little ahead of the walk and settles.
	var g := _cam_goal()
	_cam = lerpf(_cam, g, 1.0 - exp(-4.5 * delta)) if Juice.motion_ok() else g
	_place_world()
	if _arrow != null and Juice.motion_ok():
		_arrow.position.y = 62.0 + sin(_t * 4.0) * 2.0
	if Juice.motion_ok():
		_next_passer -= delta
		if _next_passer <= 0.0:
			_next_passer = _rng.randf_range(3.0, 6.5)
			_send_passer()

func _keys() -> Vector2:
	var d := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A): d.x -= 1
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D): d.x += 1
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W): d.y -= 1
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S): d.y += 1
	return d.normalized()

func _cam_goal() -> float:
	var half := _view.x / Z * 0.5
	var ahead := clampf(_vel.x * 0.28, -26.0, 26.0) if Juice.motion_ok() else 0.0
	var lo := half - maxf(0.0, half - 240.0)       # wide phones may see a little brick
	var hi := maxf(lo, _width - half + maxf(0.0, half - 240.0))
	return clampf(_player.position.x + ahead, lo, hi)

func _place_world() -> void:
	_world.position = Vector2(roundf(_view.x * 0.5 - _cam * Z), 14)       # clear of the menu tags
	for s: Control in _signs:         # a sign half off the screen says nothing: show it whole or not
		var left := _world.position.x + s.position.x * Z
		s.visible = left >= 0.0 and left + s.size.x * s.scale.x * Z <= _view.x

func _find_near() -> void:
	var best: Dictionary = {}
	var score := 1.0
	for st: Dictionary in stations:
		var k := absf(_player.position.x - float(st["x"])) / float(st["radius"])
		if k < score:
			score = k
			best = st
	if best.get("node") != near.get("node"):
		near = best
		near_changed.emit(best)

func use(st: Dictionary) -> void:
	if paused or st.is_empty():
		return
	if st["kind"] == "chat":
		_say(st["node"], tr(str(CHAT[st["id"]])))
		return
	if st["kind"] == "door" and str(st["state"]) != "locked":
		(st["node"] as Sprite2D).texture = Art.tex(H + "door_%s_open.png" % style())
		Sfx.play("open")
		used.emit(st)
		return
	used.emit(st)

## Overlay closed again: doors swing shut.
func shut_doors() -> void:
	for st: Dictionary in stations:
		if st["kind"] == "door" and str(st["state"]) != "locked":
			(st["node"] as Sprite2D).texture = Art.tex(H + "door_%s_closed.png" % style())

func _say(who: Node2D, text: String) -> void:
	Sfx.play("look", -6.0)
	var old := get_node_or_null("Say")
	if old != null:
		old.name = "SayOld"
		old.queue_free()
	var p := UiKit.panel("speech")
	p.name = "Say"
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiText.fs(14))
	l.add_theme_color_override("font_color", Color("221a2c"))
	p.add_child(l)
	add_child(p)
	l.position = Vector2(14, 10)
	l.size = Vector2(232, 20)
	l.size.y = l.get_line_count() * l.get_line_height() + 4
	p.size = Vector2(260, l.size.y + 22)
	var sx := _world.position.x + who.position.x * Z
	p.position = Vector2(clampf(sx - 130.0, 8.0, _view.x - 268.0), who.position.y * Z - 132.0 - p.size.y)
	Juice.pop_in(p)
	var tw := p.create_tween()
	tw.tween_interval(1.6 + text.length() * 0.035)
	tw.tween_property(p, "modulate:a", 0.0, 0.2)
	tw.tween_callback(p.queue_free)

func _send_passer() -> void:
	var half := _view.x / Z * 0.5 + 30.0
	var y := _rng.randf_range(168.0, 178.0) if _rng.randf() < 0.55 else _rng.randf_range(138.0, 141.0)
	var a := Vector2(maxf(20.0, _cam - half), y)
	var b := Vector2(minf(_width - 20.0, _cam + half), y)
	var route: Array = [a, b] if _rng.randf() < 0.5 else [b, a]
	var pair := _rng.randf() < 0.4
	var spd := _rng.randf_range(42.0, 66.0)
	for i in (2 if pair else 1):
		var w: Node2D = Walker.new()
		var off := Vector2(-18.0 * i, 3.0 * i)
		w.setup(PEOPLE[_rng.randi() % PEOPLE.size()], [route[0] + off, route[1] + off], spd)
		w.done.connect(w.queue_free)
		_people.add_child(w)

## Taps: a door or wall station is walked to and used; the floor is just walked to.
func tap(at: Vector2) -> void:
	if paused:
		return
	var p := (at - _world.position) / Z
	if p.y > 196.0:
		return
	_goal_station = {}
	for st: Dictionary in stations:
		var person: bool = st["kind"] in ["vee", "chat"]
		if absf(p.x - float(st["x"])) < (12.0 if person else 32.0) and p.y < (146.0 if person else 134.0) and p.y > (82.0 if person else 26.0):
			_goal_station = st
			if person:
				break
	var tx := float(_goal_station["x"]) + (0.0 if _goal_station.get("kind", "") not in ["vee", "chat"] else 20.0) if not _goal_station.is_empty() else p.x
	_goal = Vector2(clampf(tx, 28.0, _width - 28.0), clampf(p.y if _goal_station.is_empty() else 146.0, WALK_Y.x, WALK_Y.y))
