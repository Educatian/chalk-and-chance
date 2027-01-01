extends Node2D
## The class as the teacher sees it from the front: everyone at a desk, faces up. Used by the
## lecture (two staggered rows), the capstone (one close row) and the group check-in (one table).
## Presentation only: scenes tell it who is selected and which reaction the rules already chose.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const V3 := "res://assets/v3/stage/"

var spots: Array = []            # {holder, spr, emote, home, desk}
var _light: Node2D
var _sel := -1
var _t := 0.0
var _zoom := 1.0
var follow: Control = null       # names and tap areas that must stay on the students while the view moves
var _cam_tw: Tween
var _cam := Vector3(0, 0, 1)     # offset x, y and zoom on top of the resting place
var _kick := Vector3.ZERO        # a short nudge when a move lands, on top of the view
var _hold := 0.0

static func available() -> bool:
	return ResourceLoader.exists(V3 + "close_us_window.png")

static func style() -> String:
	return "kr" if bool(GameState.get_setting("korean_classroom", false)) else "us"

## `kind`: "lecture", "pod" or "table". `rect` is the band of the 960 page the class sits in.
func build(kind: String, pids: Array, rect: Rect2, view: String = "window") -> void:
	name = "ClassRow"
	_flat(Rect2(-600, -600, 2200, 620), Color("b9a583"))
	_flat(Rect2(-600, 520, 2200, 700), Color("c8a475"))
	_wings(_pic(self, "close_%s_%s.png" % [style(), view], Vector2(-160, 10), 2.0))
	_flat(Rect2(-600, -600, 2200, 1800), Color(0.13, 0.09, 0.22, 0.20))   # the room sits back a little
	_light = Node2D.new()
	_light.draw.connect(_draw_light)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add_mat
	add_child(_light)
	if pids.is_empty():
		return
	var n := pids.size()
	_zoom = 1.0 if kind == "lecture" else 2.0
	var slot := rect.size.x / float(n) if kind != "table" else minf(210.0 if n < 4 else 190.0, rect.size.x / float(n))
	var x0 := rect.get_center().x - slot * n * 0.5
	var order: Array = range(n)
	if kind == "lecture":                    # back row first, so the front row overlaps it
		order.sort_custom(func(a, b): return (a % 2) > (b % 2) if a % 2 != b % 2 else a < b)
	spots.resize(n)
	for i: int in order:
		var back := kind == "lecture" and i % 2 == 1
		var foot := rect.end.y - (36.0 if back else 0.0)
		var h := Node2D.new()
		h.position = Vector2(x0 + slot * (i + 0.5), foot)
		add_child(h)
		var body := Node2D.new()
		h.add_child(body)
		var spr := Sprite2D.new()
		spr.texture = portrait(str(pids[i]), "neutral")
		spr.centered = false
		var k := 1.5 if kind == "pod" else _zoom       # four abreast: head and shoulders over the desk
		spr.scale = Vector2(k, k)
		spr.position = Vector2(-64, -136) * k + Vector2(0, {"lecture": -14.0, "pod": -52.0, "table": 0.0}[kind])
		Crisp.on(spr)
		body.add_child(spr)
		if kind == "lecture":
			_pic(h, "rowdesk_%s_%d.png" % [style(), i % 4], Vector2(-54, -44), 1.0)
		elif kind == "pod":
			_pic(h, "poddesk_%s_%d.png" % [style(), i % 4], Vector2(-107, -76), 2.0)
		var emo := Sprite2D.new()
		emo.visible = false
		emo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		emo.position = Vector2(44, -118) if kind == "lecture" else Vector2(76, -200)
		h.add_child(emo)
		spots[i] = {"holder": h, "body": body, "spr": spr, "emote": emo, "x": h.position.x, "foot": foot, "pid": str(pids[i])}
	if kind == "table":
		var desk := Vector2(rect.get_center().x - 300, rect.end.y - 84)
		_pic(self, "desk_%s.png" % style(), desk, 2.0)
		_pic(self, load("res://scenes/encounter/EncounterStage.gd").prop_file(str(Game.current_scenario_id)), desk + Vector2(344, 2), 2.0)

# --- the view -----------------------------------------------------------------------------------

## Lean in on a point of the 960 page, stay, and come back. A new call takes over from wherever the
## view is, so it never holds anything up. Reduced motion keeps the view still.
## `floor_y` keeps that height still, so desk fronts and their names are not pushed under the page's text.
func look_at_point(at: Vector2, zoom: float, go: float, stay: float, back: float, floor_y: float = 0.0) -> void:
	if not Juice.motion_ok() or not is_inside_tree():
		return
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	# Keep classroom leans gentle so all 8 students and board tools stay inside the viewport and clear of HUD.
	zoom = clampf(zoom, 1.0, 1.04)
	var to := at.lerp(Vector2(480, 208), 0.45) - at * zoom
	# Clamp horizontally so outer students stay visible inside the 960 design width.
	to.x = clampf(to.x, 960.0 * (1.0 - zoom), 0.0)
	# Clamp vertically so Draw/Redraw stay clear of the top HUD bar (~96px) and desks stay above the dialogue box (~328px).
	var max_y := 96.0 * (1.0 - zoom)
	var min_y := (floor_y if floor_y > 0.0 else 324.0) * (1.0 - zoom)
	to.y = clampf(to.y, min_y, max_y)
	_cam_tw = create_tween()
	_cam_tw.tween_method(_set_cam, _cam, Vector3(to.x, to.y, zoom), go).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if stay >= 0.0:
		_cam_tw.tween_interval(stay)
		_cam_tw.tween_method(_set_cam, Vector3(to.x, to.y, zoom), Vector3(0, 0, 1), back).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _set_cam(v: Vector3) -> void:
	_cam = v
	v = _kicked()
	position = UiText.center_offset(self) + Vector2(v.x, v.y)
	scale = Vector2(v.z, v.z)
	if follow != null:
		follow.position = Vector2(v.x, v.y)
		follow.scale = scale
		for c in follow.get_children():               # leaning right in on the board leaves no half names behind
			if c is Label:
				c.modulate.a = clampf((1.36 - _cam.z) / 0.1, 0.0, 1.0)

func _kicked() -> Vector3:
	var clamped_z := clampf(_cam.z + _cam.z * _kick.z, 1.0, 1.05)
	var dz := clamped_z - _cam.z
	return Vector3(_cam.x - 480.0 * dz + _kick.x, _cam.y - 208.0 * dz + _kick.y, clamped_z)

## The result the rules already gave, felt: a landed move knocks the desks and holds for a breath,
## a near miss taps, a miss only sways. The view alone moves; input and clocks never wait for it.
func hit(kind: String, who: int = -1) -> void:
	var how: Array = HITS.get(kind, HITS["neutral"])
	Sfx.play(how[0], how[1])
	if not Juice.motion_ok() or not is_inside_tree():
		return
	_kick = how[2]
	_hold = how[3]
	_set_cam(_cam)
	for i in spots.size():
		if who >= 0 and i != who:
			continue
		var n := int(how[4]) if who >= 0 else ceili(int(how[4]) / 3.0)
		if n > 0:
			Dust.burst(self, Vector2(float(spots[i]["x"]), float(spots[i]["foot"]) - 40.0 * _zoom), n, int(how[5]) if who >= 0 else int(how[5]) / 3, 44.0, 150.0, back_row())

## The first student drawn: anything placed before it is behind everybody.
func back_row() -> Node:
	var first: Node = null
	for s in spots:
		if first == null or (s["holder"] as Node).get_index() < first.get_index():
			first = s["holder"]
	return first

const Dust = preload("res://scripts/Dust.gd")
## cue, volume, nudge (x, y, zoom), seconds held, chalk, paper scraps
const HITS := {
	"right": ["knock", 1.0, Vector3(0, 6, 0.040), 0.08, 18, 4],
	"early": ["knock_soft", 0.0, Vector3(0, 3, 0.016), 0.05, 5, 0],
	"wrong": ["dull", -3.0, Vector3(7, 0, -0.006), 0.04, 0, 0],
	"neutral": ["knock_soft", -5.0, Vector3(0, 1, 0.008), 0.03, 0, 0],
}

## Everyone settles in as the lesson opens.
func enter() -> void:
	if not Juice.motion_ok():
		return
	for i in spots.size():
		var b: Node2D = spots[i]["body"]
		b.position.y = 40.0
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_property(b, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "modulate:a", 1.0, 0.16)

func select(i: int) -> void:
	if i == _sel:
		return
	_sel = i
	for k in spots.size():
		var h: Node2D = spots[k]["holder"]
		var to := Color.WHITE if k == i or i < 0 else Color(0.90, 0.88, 0.93)
		if Juice.motion_ok() and is_inside_tree():
			h.create_tween().tween_property(h, "modulate", to, 0.18)
		else:
			h.modulate = to
	_light.queue_redraw()

func react(i: int, affect: String, emote_key: String = "") -> void:
	if i < 0 or i >= spots.size():
		return
	var s: Dictionary = spots[i]
	var t := portrait(str(s["pid"]), affect)
	if t != null:
		(s["spr"] as Sprite2D).texture = t
	var b: Node2D = s["body"]
	if Juice.motion_ok() and is_inside_tree():
		var lift := {"excited": -14.0, "proud": -10.0, "confused": 0.0, "withdrawn": 5.0, "frustrated": 3.0}.get(affect, -5.0) as float
		var tw := b.create_tween()
		tw.tween_property(b, "position:y", lift, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if affect == "confused":
			tw.parallel().tween_property(b, "rotation", -0.05, 0.12)
			tw.tween_interval(0.5)
		tw.tween_property(b, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "rotation", 0.0, 0.2)
	var emo: Sprite2D = s["emote"]
	emo.visible = emote_key != ""
	if emote_key != "":
		var et: Texture2D = Art.tex("res://assets/ui/emote_%s.png" % emote_key)
		emo.visible = et != null
		if et != null:
			emo.texture = et
			emo.scale = Vector2.ONE * (36.0 / float(et.get_width()))

## Portrait for an affect, with a fallback chain (some students only have 3 affects).
static func portrait(pid: String, affect: String) -> Texture2D:
	for a in [affect, "thinking", "neutral", "excited"]:
		var t: Texture2D = Art.tex("res://assets/portraits/%s_%s.png" % [pid, a])
		if t != null:
			return t
	return null

func _process(delta: float) -> void:
	if not Juice.motion_ok():
		return
	_t += delta
	if _kick != Vector3.ZERO:
		_hold -= delta
		if _hold <= 0.0:
			_kick = _kick.lerp(Vector3.ZERO, minf(1.0, delta * 11.0))
			if absf(_kick.x) + absf(_kick.y) < 0.1 and absf(_kick.z) < 0.0005:
				_kick = Vector3.ZERO
		_set_cam(_cam)
	for i in spots.size():               # quiet breathing, each in their own time
		(spots[i]["body"] as Node2D).scale.y = 1.0 + sin(_t * 1.7 + i * 1.9) * 0.006
		(spots[i]["spr"] as Sprite2D).offset = fidget(_t, i) * 0.5

## A slow shift of weight and a small nod now and then, on its own clock: the same for every child
## and never tied to how they are doing, so it is not a sign of anything.
static func fidget(t: float, who: int) -> Vector2:
	var sway := sin(t * 0.43 + who * 2.1) + 0.6 * sin(t * 0.97 + who * 1.3)
	var beat := fposmod(t + who * 2.9, 7.3 + who % 3)
	return Vector2(roundf(sway) * 2.0, 2.0 if beat < 0.22 or (beat > 0.42 and beat < 0.6) else 0.0)

## The one you are talking to sits in the light.
func _draw_light() -> void:
	if _sel < 0 or _sel >= spots.size():
		return
	var x := float(spots[_sel]["x"])
	var w := 58.0 * (1.0 if _zoom == 1.0 else 1.9)
	var y := float(spots[_sel]["foot"])
	var hot := Color(1.0, 0.84, 0.50, 0.50)
	_light.draw_polygon(PackedVector2Array([Vector2(x - w * 0.35, -60), Vector2(x + w * 0.35, -60), Vector2(x + w, y), Vector2(x - w, y)]),
		PackedColorArray([hot, hot, Color(hot, 0.16), Color(hot, 0.16)]))

## The same wall carries on past both edges, so a wide phone never sees where it stops.
func _wings(s: Sprite2D) -> Sprite2D:
	for x in [-1.0, 1.0]:
		var w := Sprite2D.new()
		w.texture = s.texture
		w.centered = false
		w.flip_h = true
		w.position = Vector2(x * s.texture.get_width(), 0)
		Crisp.on(w)
		s.add_child(w)
	return s

func _flat(r: Rect2, col: Color) -> void:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	p.color = col
	add_child(p)

func _pic(parent: Node, file: String, pos: Vector2, k: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(V3 + file)
	s.centered = false
	s.position = pos
	s.scale = Vector2(k, k)
	Crisp.on(s)
	parent.add_child(s)
	return s
