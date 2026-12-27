extends "res://scenes/encounter/ClassRow.gd"
## The capstone's own stage: a storm outside, a dead projector, a chair on the floor and four
## tables that need you at once. Everything it shows is a reading the scene already has: the storm
## and the tilt follow Class Order and Composure, fidgeting follows each red bar, and a stretch of
## sky clears when the rules say a student got there. It never says which move or student is next.
const SKY := Rect2(-160, 28, 1280, 168)          # the glass, in page units
const PANES := [[-120, 180], [180, 380], [580, 780], [780, 1120]]
const SPEECH := preload("res://scripts/UiKit.gd")

signal ended

var names: Array = []
var _storm: Sprite2D
var _clear: Sprite2D
var _patches: Array = []
var _rain: Node2D
var _edge: Node2D                 # the room closing in as composure goes
var _screen: Sprite2D
var _chair: Sprite2D
var _papers: Node2D               # what has settled on the floor
var _loose: Node2D                # what is still in the air, behind everyone
var _bits: Array = []             # loose paper: {p, v, a}
var _rain_snd: AudioStreamPlayer
var _tension := 0.0
var _shown_tension := 0.0
var _composure := 1.0
var _shown_edge := 0.0
var _rest: Array = []
var _done: Array = []
var _finale: Tween
var _over := false
var _drop := 0.0                  # how far the view has moved down for the ending
var _bubbles: Control
var _bars: Control
var _tick := 0.0                  # rain and paper are redrawn 30 times a second, not every frame
var _drawn_edge := -1.0
var _papers_live := true

func build(_kind: String, pids: Array, rect: Rect2, _view: String = "") -> void:
	name = "ClassRow"
	_flat(Rect2(-600, -600, 2200, 640), Color("241f38"))
	_flat(Rect2(-600, 520, 2200, 700), Color("5f4f58"))
	_storm = _wings(_pic(self, "crisis_%s_storm.png" % style(), Vector2(-160, 10), 2.0))
	for i in 4:
		var s := _pic(self, "crisis_%s_clear.png" % style(), Vector2(PANES[i][0], SKY.position.y), 2.0)
		s.region_enabled = true
		s.region_rect = Rect2((PANES[i][0] + 160) / 2.0, (SKY.position.y - 10.0) / 2.0, (PANES[i][1] - PANES[i][0]) / 2.0, SKY.size.y / 2.0)
		s.modulate.a = 0.0
		_patches.append(s)
	_rain = Node2D.new()
	_rain.draw.connect(_draw_rain)
	add_child(_rain)
	_clear = _wings(_pic(self, "crisis_%s_clear.png" % style(), Vector2(-160, 10), 2.0))
	_clear.modulate.a = 0.0
	_screen = _pic(self, "crisis_screen_off.png", Vector2(378, 64), 2.0)
	_screen.rotation = 0.085                      # one hook has let go
	_chair = _pic(self, "crisis_chair_down.png", Vector2(424, 246), 2.0)
	_light = Node2D.new()
	_light.draw.connect(_draw_light)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add_mat
	add_child(_light)
	_zoom = 2.0
	var n := pids.size()
	spots.resize(n)
	var order: Array = range(n)
	order.sort_custom(func(a, b): return _inner(a, n) and not _inner(b, n) if _inner(a, n) != _inner(b, n) else a < b)
	for i: int in order:                          # the middle two sit further back
		var back := _inner(i, n)
		var h := Node2D.new()
		h.position = Vector2(seat_x(i, n), rect.end.y - (10.0 if back else 0.0))
		add_child(h)
		var body := Node2D.new()
		h.add_child(body)
		var spr := Sprite2D.new()
		spr.texture = portrait(str(pids[i]), "neutral")
		spr.centered = false
		var k := 1.375 if back else 1.5
		spr.scale = Vector2(k, k)
		spr.position = Vector2(-64.0 * k, -136.0 * k - 30.0)
		if i >= n / 2.0:                          # both sides face the middle
			spr.flip_h = true
		Crisp.on(spr)
		body.add_child(spr)
		_pic(h, "crisis_desk_%s_%d.png" % [style(), i % 4 if n == 4 else (0 if i < n / 2.0 else 3)], Vector2(-107 if (i % 4 if n == 4 else i) < 2 else -131, -84), 2.0)
		var emo := Sprite2D.new()
		emo.visible = false
		emo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		emo.position = Vector2(76, -172)
		h.add_child(emo)
		spots[i] = {"holder": h, "body": body, "spr": spr, "emote": emo, "x": h.position.x, "foot": h.position.y, "pid": str(pids[i])}
		_rest.append(0.0)
		_done.append(false)
	_papers = Node2D.new()
	_papers.draw.connect(_draw_papers)
	add_child(_papers)
	_loose = Node2D.new()
	_loose.draw.connect(_draw_loose)
	add_child(_loose)
	move_child(_loose, back_row().get_index())
	for i in 7:
		_bits.append({"p": Vector2(436 + (i * 47) % 92, 300 + (i * 31) % 26), "v": Vector2.ZERO, "a": i * 0.9})
	_edge = Node2D.new()
	_edge.draw.connect(_draw_edge)
	add_child(_edge)
	_rain_snd = AudioStreamPlayer.new()
	_rain_snd.stream = load("res://assets/audio/sfx/rain.wav")
	_rain_snd.bus = "SFX"
	_rain_snd.volume_db = -30.0
	add_child(_rain_snd)
	if Sfx.enabled and bool(GameState.get_setting("audio_enabled", true)):
		_rain_snd.play()

static func _inner(i: int, n: int) -> bool:
	return n == 4 and (i == 1 or i == 2)

## Where each table stands: two each side of the open floor.
static func seat_x(i: int, n: int) -> float:
	return [118.0, 322.0, 638.0, 842.0][i] if n == 4 else 20.0 + 920.0 / maxi(1, n) * (i + 0.5)

# --- state --------------------------------------------------------------------------------------

## The readings the bars already show, as the room itself.
func set_state(order01: float, composure01: float, rest: Array, done: Array) -> void:
	_composure = clampf(composure01, 0.0, 1.0)
	var worst := 0.0
	var open := 0
	for i in mini(rest.size(), spots.size()):
		_rest[i] = 0.0 if done[i] else float(rest[i])
		worst += _rest[i]
		open += 0 if done[i] else 1
		if bool(done[i]) and not bool(_done[i]):
			_clear_sky(i)
		_done[i] = bool(done[i])
	worst = worst / maxf(1.0, open)
	_tension = clampf(maxf(maxf(1.0 - order01, 1.0 - _composure), worst * 0.7), 0.0, 1.0)
	if not Juice.motion_ok():
		_shown_tension = _tension
		_shown_edge = 1.0 - _composure
		_edge.queue_redraw()
		_rain.queue_redraw()
	Music.intensity(_tension)
	_rain_snd.volume_db = lerpf(-27.0, -11.0, _tension)
	_light.queue_redraw()
	_tint()

func _tint() -> void:
	for i in spots.size():
		var to := Color(1.0, 0.97, 0.90) if _done[i] else Color(0.97, 0.97, 1.0) if i == _sel else Color(0.72, 0.72, 0.88)
		var h: Node2D = spots[i]["holder"]
		if Juice.motion_ok() and is_inside_tree():
			h.create_tween().tween_property(h, "modulate", to, 0.3)
		else:
			h.modulate = to

## You cross the room to someone.
func select(i: int) -> void:
	if i == _sel:
		return
	var from := _sel
	_sel = i
	_tint()
	_light.queue_redraw()
	if from >= 0 and i >= 0 and i < spots.size():
		Sfx.play("step_a" if i % 2 == 0 else "step_b", -2.0)
		look_at_point(Vector2(float(spots[i]["x"]), 214), 1.10, 0.28, 0.35, 0.5)

## A move is made: you lean in to them. The same for every move and every outcome.
func attend(i: int, turn: int) -> void:
	if i >= 0 and i < spots.size() and not _over:
		look_at_point(Vector2(float(spots[i]["x"]), 214), [1.22, 1.16, 1.27][turn % 3], 0.24, 0.55, 0.6)

## Class Order just dropped because someone waited too long: thunder, and paper in the air.
func boil(i: int) -> void:
	Sfx.play("rumble", 2.0)
	if not Juice.motion_ok():
		return
	var s: Dictionary = spots[i]
	for k in 5:
		_bits.append({"p": Vector2(float(s["x"]) + k * 9.0 - 30.0, float(s["foot"]) - 84.0), "v": Vector2(-120.0 + k * 40.0, -190.0 - (k * 57) % 90), "a": k * 0.8})
	while _bits.size() > 36:
		_bits.pop_front()
	var b: Node2D = s["body"]
	var tw := b.create_tween()
	tw.tween_property(b, "position:y", -12.0, 0.10)
	tw.tween_property(b, "position:y", 0.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var sky := _storm.create_tween()              # one slow glow in the clouds, never a flicker
	sky.tween_property(_storm, "modulate", Color(1.32, 1.32, 1.42), 0.22)
	sky.tween_property(_storm, "modulate", Color.WHITE, 0.9)

func _clear_sky(i: int) -> void:
	if i >= _patches.size():
		return
	if Juice.motion_ok() and is_inside_tree():
		_patches[i].create_tween().tween_property(_patches[i], "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	else:
		_patches[i].modulate.a = 1.0

func _process(delta: float) -> void:
	super._process(delta)
	if not Juice.motion_ok():
		return
	_shown_tension = lerpf(_shown_tension, 0.0 if _over else _tension, minf(1.0, delta * 1.6))
	_shown_edge = lerpf(_shown_edge, 0.0 if _over else 1.0 - _composure, minf(1.0, delta * 1.6))
	var tilt := -0.030 * maxf(0.0, _shown_tension - 0.12) / 0.88
	if absf(tilt - rotation) > 0.00005 or _over:
		rotation = tilt
		_apply_cam()
	for i in spots.size():
		var r: float = _rest[i]
		(spots[i]["body"] as Node2D).position.x = 0.0 if _over else sin(_t * (9.0 + i) + i * 2.0) * r * r * 4.5
	for b in _bits:
		if b["v"] != Vector2.ZERO:
			b["v"] += Vector2(0, 260) * delta
			b["v"].x += sin(_t * 5.0 + b["a"]) * 160.0 * delta
			b["v"].y = minf(b["v"].y, 70.0)
			b["p"] += b["v"] * delta
			b["a"] += delta * 3.0
			if b["p"].y > 318.0:
				b["v"] = Vector2.ZERO
	if absf(_shown_edge - _drawn_edge) > 0.002:
		_drawn_edge = _shown_edge
		_edge.queue_redraw()
	_tick += delta
	if _tick >= 0.03:
		_tick = 0.0
		_rain.queue_redraw()
		var live := _bits.any(func(b): return b["v"] != Vector2.ZERO) or (not _over and _rest.any(func(r): return float(r) >= 0.45))
		if live or _papers_live:                  # once more after the last one settles
			_papers.queue_redraw()
			_loose.queue_redraw()
		_papers_live = live

func _set_cam(v: Vector3) -> void:
	_cam = v
	_apply_cam()

func _apply_cam() -> void:                        # turn about the middle of the room
	var mid := Vector2(480, 208)
	var v := _kicked()
	var off := Vector2(v.x, v.y + _drop) + (mid * v.z - (mid * v.z).rotated(rotation))
	scale = Vector2(v.z, v.z)
	position = UiText.center_offset(self) + off
	if follow != null:
		follow.position = off
		follow.scale = scale
		follow.rotation = rotation

# --- the ending ---------------------------------------------------------------------------------

## Won: the sky opens, the screen comes back, the chair is picked up, and each student says again
## the line they reached. Not yet: the bell goes and the room settles. `ended` fires after it, or
## at once when any key is pressed.
func play_finale(won: bool, lines: Array) -> void:
	_over = true
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	var host: Node = get_parent()
	_bars = Control.new()
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_bars)
	var vp := get_viewport_rect().size
	for y in [-56.0, vp.y]:
		var b := ColorRect.new()
		b.color = Color("120e1a")
		b.size = Vector2(vp.x, 56)
		b.position = Vector2(0, y)
		get_viewport().size_changed.connect(func():
			if is_instance_valid(b):
				b.size.x = b.get_viewport_rect().size.x)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bars.add_child(b)
	_bubbles = Control.new()
	_bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_bubbles)
	_bubbles.position = UiText.center_offset(self)
	Music.intensity(0.0)
	_finale = create_tween().set_parallel(true)
	if not Juice.motion_ok():
		_cam = Vector3(0, 0, 1)
		_drop = 84.0
		rotation = 0.0
		_apply_cam()
		_bars.get_child(0).position.y = 0
		_bars.get_child(1).position.y = vp.y - 56.0
		_shown_edge = 0.0
		_shown_tension = 0.25
		_edge.queue_redraw()
		if won:
			_dawn(1.0)
			_right_the_room()
			for i in spots.size():
				_say(i, str(lines[i]))
		else:
			_dawn(0.45)
			_set_chair_up()
		Sfx.play("clearing" if won else "bell")
		_finale.tween_callback(_end).set_delay(3.6 if won else 1.8)
		return
	_finale.tween_method(_set_cam, _cam, Vector3(0, 0, 1), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_finale.tween_property(self, "_drop", 84.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_finale.tween_property(_bars.get_child(0), "position:y", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_finale.tween_property(_bars.get_child(1), "position:y", vp.y - 56.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_finale.tween_property(_rain_snd, "volume_db", -50.0 if won else -24.0, 1.6)
	if won:
		_finale.tween_callback(Sfx.play.bind("clearing", 2.0)).set_delay(0.35)
		_finale.tween_method(_dawn, 0.0, 1.0, 1.7).set_delay(0.3).set_trans(Tween.TRANS_SINE)
		_finale.tween_callback(_right_the_room).set_delay(1.35)
		var n := spots.size()
		for i in n:
			var at := 1.9 + 0.75 * i
			_finale.tween_callback(_say.bind(i, str(lines[i]))).set_delay(at)
		_finale.tween_callback(_end).set_delay(1.9 + 0.75 * n + 1.5)
	else:
		_finale.tween_callback(Sfx.play.bind("bell")).set_delay(0.5)
		for i in spots.size():                    # they gather their things; whoever got there stays lit
			if not _done[i]:
				_finale.tween_property(spots[i]["body"], "position:y", 8.0, 0.8).set_delay(0.9 + 0.12 * i)
		# The bell, and the storm goes over: grey light, paper on the floor, the chair back on its feet.
		_finale.tween_method(_dawn, 0.0, 0.45, 2.0).set_delay(0.8).set_trans(Tween.TRANS_SINE)
		_finale.tween_callback(func():
			for b in _bits:
				if b["v"] != Vector2.ZERO:
					b["v"] = Vector2(0, 60)).set_delay(0.5)
		_finale.tween_callback(_set_chair_up).set_delay(1.9)
		_finale.tween_property(_screen, "rotation", 0.0, 0.9).set_delay(2.3).set_trans(Tween.TRANS_SINE)
		for i in spots.size():
			_finale.tween_callback(react.bind(i, "neutral", "")).set_delay(2.0 + 0.2 * i)
		_finale.tween_callback(_end).set_delay(4.4)

func skip_finale() -> void:
	if _finale != null and _finale.is_valid():
		_end()

func _dawn(v: float) -> void:
	_clear.modulate.a = v
	_light.modulate.a = 1.0
	for s in spots:
		(s["holder"] as Node2D).modulate = Color(0.72, 0.72, 0.88).lerp(Color(1.0, 0.98, 0.92), v)

func _right_the_room() -> void:
	_screen.texture = Art.tex(V3 + "crisis_screen_on.png")
	_set_chair_up()
	_bits.clear()
	_papers.queue_redraw()
	_loose.queue_redraw()
	Sfx.play("look")
	if Juice.motion_ok():
		var tw := _screen.create_tween()
		tw.tween_property(_screen, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_screen.rotation = 0.0

func _set_chair_up() -> void:
	_chair.texture = Art.tex(V3 + "crisis_chair_up.png")
	_chair.position = Vector2(446, 232)
	Sfx.play("chair", -4.0)
	if Juice.motion_ok():
		_chair.position.y = 220.0
		_chair.create_tween().tween_property(_chair, "position:y", 232.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _say(i: int, line: String) -> void:
	react(i, "excited")
	if line == "":
		return
	Sfx.play("turn_neutral", -4.0, 0.9 + 0.08 * i)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", SPEECH.speech(10))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = line
	l.custom_minimum_size = Vector2(176, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UiText.fs(14))
	l.add_theme_color_override("font_color", Color("221a2c"))
	box.add_child(l)
	_bubbles.add_child(box)
	box.reset_size()
	box.position = Vector2(clampf(float(spots[i]["x"]) - 98.0, 6.0, 758.0), maxf(62.0, 186.0 - box.size.y))
	Juice.pop_in(box)

func _end() -> void:
	if _finale != null and _finale.is_valid():
		_finale.kill()
	_finale = null
	_drop = 0.0
	_cam = Vector3(0, 0, 1)
	_apply_cam()
	for n in [_bars, _bubbles]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	ended.emit()

# --- drawing ------------------------------------------------------------------------------------

func _draw_rain() -> void:
	var amount := _shown_tension if not _over else 0.25
	var k := 1.0 - _clear.modulate.a
	if k <= 0.02:
		return
	var pts := PackedVector2Array()
	var count := int(lerpf(46.0, 190.0, amount))
	var fall := lerpf(300.0, 620.0, amount)
	var length := lerpf(9.0, 24.0, amount)
	var shut: Array = []
	for i in mini(_patches.size(), _done.size()):
		if _done[i]:
			shut.append(PANES[i])
	var run := _t * fall
	var tall := SKY.size.y - length
	for i in count:
		var x := -150.0 + fmod(i * 97.31, 1260.0)
		var dry := false
		for pane in shut:
			dry = dry or (x > pane[0] and x < pane[1])
		if dry:
			continue
		var y := SKY.position.y + fmod(i * 53.7 + run * (0.8 + 0.4 * fmod(i * 0.37, 1.0)), tall)
		pts.append(Vector2(x, y))
		pts.append(Vector2(x - length * 0.28, y + length))
	if pts.size() > 1:
		_rain.draw_multiline(pts, Color(0.74, 0.80, 0.96, lerpf(0.34, 0.62, amount) * k), 2.0)

func _draw_loose() -> void:
	_draw_bits(_loose, true)

func _draw_papers() -> void:
	_draw_bits(_papers, false)
	_draw_chatter()

func _draw_bits(on: Node2D, flying: bool) -> void:
	for b in _bits:
		if (b["v"] != Vector2.ZERO) != flying:
			continue
		var turn := cos(float(b["a"]))
		var w := 9.0 * maxf(0.25, absf(turn)) if b["v"] != Vector2.ZERO else 9.0
		var p: Vector2 = b["p"]
		var quad := PackedVector2Array([p + Vector2(-w, -4), p + Vector2(w * 0.8, -6), p + Vector2(w, 4), p + Vector2(-w * 0.8, 6)])
		on.draw_colored_polygon(quad, Color("d9d3e6") if not _over else Color("fdf8ea"))

func _draw_chatter() -> void:
	for i in spots.size():                        # chatter over a table, as high as its red bar
		var r: float = _rest[i]
		if r < 0.45 or _over:
			continue
		var c := Color(1.0, 0.62, 0.52, (r - 0.45) * 1.5)
		var at := Vector2(float(spots[i]["x"]) + (-78 if i % 2 == 0 else 78), float(spots[i]["foot"]) - 190.0)
		for k in 3:
			var a := -PI * 0.5 + (k - 1) * 0.6
			var j := sin(_t * 10.0 + k + i) * 3.0 if Juice.motion_ok() else 0.0
			_papers.draw_line(at + Vector2.from_angle(a) * (10.0 + j), at + Vector2.from_angle(a) * (22.0 + j), c, 4.0)

func _draw_edge() -> void:
	var a := clampf(_shown_edge * 0.75, 0.0, 0.62)
	if a < 0.01:
		return
	var dark := Color(0.05, 0.03, 0.10, a)
	var none := Color(0.05, 0.03, 0.10, 0.0)
	var o := Rect2(-400, -200, 1760, 900)
	var inn := Rect2(200, 120, 560, 180)
	var q := [o.position, Vector2(o.end.x, o.position.y), o.end, Vector2(o.position.x, o.end.y)]
	var r := [inn.position, Vector2(inn.end.x, inn.position.y), inn.end, Vector2(inn.position.x, inn.end.y)]
	for k in 4:
		var m := (k + 1) % 4
		_edge.draw_polygon(PackedVector2Array([q[k], q[m], r[m], r[k]]), PackedColorArray([dark, dark, none, none]))

func _draw_light() -> void:
	for i in spots.size():
		if not (_done[i] or i == _sel):
			continue
		var x := float(spots[i]["x"])
		var y := float(spots[i]["foot"])
		var hot := Color(1.0, 0.78, 0.40, 0.42) if _done[i] else Color(0.62, 0.74, 1.0, 0.26)
		_light.draw_polygon(PackedVector2Array([Vector2(x - 46, 28), Vector2(x + 46, 28), Vector2(x + 112, y), Vector2(x - 112, y)]),
			PackedColorArray([hot, hot, Color(hot, 0.06), Color(hot, 0.06)]))
