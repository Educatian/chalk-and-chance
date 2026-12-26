extends Node2D
## The class as the teacher sees it from the front: everyone at a desk, faces up. Used by the
## lecture (two staggered rows), the capstone (one close row) and the group check-in (one table).
## Presentation only: scenes tell it who is selected and which reaction the rules already chose.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const V3 := "res://assets/v3/stage/"

var spots: Array = []            # {holder, spr, emote, home, desk}
var _light: Node2D
var _sel := -1
var _t := 0.0
var _zoom := 1.0

static func available() -> bool:
	return ResourceLoader.exists(V3 + "close_us_window.png")

static func style() -> String:
	return "kr" if bool(GameState.get_setting("korean_classroom", false)) else "us"

## `kind`: "lecture", "pod" or "table". `rect` is the band of the 960 page the class sits in.
func build(kind: String, pids: Array, rect: Rect2, view: String = "window") -> void:
	name = "ClassRow"
	_flat(Rect2(-600, -600, 2200, 620), Color("b9a583"))
	_flat(Rect2(-600, 520, 2200, 700), Color("c8a475"))
	_pic(self, "close_%s_%s.png" % [style(), view], Vector2(-160, 10), 2.0)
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
	var slot := rect.size.x / float(n) if kind != "table" else minf(210.0, rect.size.x / float(n))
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
		_pic(self, "desk_%s.png" % style(), Vector2(rect.get_center().x - 300, rect.end.y - 84), 2.0)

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
	for i in spots.size():               # quiet breathing, each in their own time
		(spots[i]["body"] as Node2D).scale.y = 1.0 + sin(_t * 1.7 + i * 1.9) * 0.006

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
