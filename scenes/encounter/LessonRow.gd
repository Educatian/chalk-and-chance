extends "res://scenes/encounter/ClassRow.gd"
## The lecture's class. Each teaching move is something you can see and hear happen: the board is
## written on, one student stands to answer, the room goes quiet, an idea is redrawn, everyone
## holds up an answer. The scene still decides every reaction and every number; nothing here
## waits, blocks input or adds a judgment. Everything runs on its own tweens, and the next move
## simply takes over from the last.
const LessonBoard = preload("res://scenes/encounter/LessonBoard.gd")
const BOARD_AT := Vector2(322, 100)
const CLOCK_AT := Vector2(592, 124)
const SKIN := {"deshawn_offtask": "b46620", "diego_ell": "e69440", "jordan_skeptic": "e39946", "marcus_volatile": "d47f28", "meilin_anxious": "eeae64",
	"noah_g5_fractions": "f9b969", "priya_quiet": "d17b2e", "riley_avoidant": "e19341", "sam_withdrawn": "efac62", "talia_dominator": "f0a85b"}
const INK := Color("221a2c")

var board: Sprite2D
var _clock: Node2D
var _hands := 0.0                 # minutes the wall clock has moved on
var _dim: Polygon2D
var _props: Array = []            # one per student: what they are holding up
var _n := {}                      # how often each move has been made, so no two look the same
var _tw: Tween
var _hushed := false

func build(kind: String, pids: Array, rect: Rect2, _view: String = "lesson") -> void:
	super.build(kind, pids, rect, "lesson")
	board = LessonBoard.new()
	board.setup(style(), str(Game.current_scenario_id).contains("fraction"))
	board.position = BOARD_AT
	add_child(board)
	move_child(board, _light.get_index())
	_clock = Node2D.new()
	_clock.position = CLOCK_AT
	_clock.draw.connect(_draw_clock)
	add_child(_clock)
	move_child(_clock, board.get_index() + 1)
	_dim = Polygon2D.new()                # think time: the room, not the students, goes quiet
	_dim.polygon = PackedVector2Array([Vector2(-600, -600), Vector2(1600, -600), Vector2(1600, 1200), Vector2(-600, 1200)])
	_dim.color = Color(0.09, 0.07, 0.20, 0.0)
	add_child(_dim)
	move_child(_dim, _light.get_index())
	for i in spots.size():
		var p := Node2D.new()
		p.visible = false
		p.set_meta("i", i)
		p.draw.connect(_draw_prop.bind(p))
		(spots[i]["holder"] as Node2D).add_child(p)
		(spots[i]["holder"] as Node2D).move_child(p, (spots[i]["body"] as Node2D).get_index() + 1)
		_props.append(p)

func _count(what: String) -> int:
	_n[what] = int(_n.get(what, 0)) + 1
	return _n[what]

## A new move starts: whatever the last one left moving is put back where it belongs.
func _begin() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if _hushed:
		_unhush()
	for i in _props.size():
		_props[i].visible = false
		_props[i].position = Vector2.ZERO
		(spots[i]["emote"] as Sprite2D).visible = false
		(spots[i]["body"] as Node2D).position.x = 0.0
		_arm_down(i)
		var spr: Sprite2D = spots[i]["spr"]
		spr.position.y = float(spots[i].get("rest_y", spr.position.y))
		spots[i]["rest_y"] = spr.position.y
	_dim.color.a = 0.0
	_tw = create_tween().set_parallel(true)
	_tw.tween_interval(0.01)

# --- the five moves -----------------------------------------------------------------------------

## Somebody looks up from their desk as you draw, a different one each time.
func watch() -> void:
	var i := (_count("watch") * 3) % spots.size()
	react(i, "thinking")

## Present: the next part goes up on the board, and pencils follow it down the rows.
func present() -> void:
	_begin()
	var k := _count("present")
	board.present()
	Sfx.play("chalk_a" if k % 2 == 1 else "chalk_b", -2.0)
	var at: Vector2 = BOARD_AT + board.focus() * 2.0
	look_at_point(at, 1.08 if k % 3 != 0 else 1.06, 0.22, 0.42, 0.45, 324.0)
	if Juice.motion_ok():
		for i in spots.size():            # heads down to copy it, from a different end each time
			var spr: Sprite2D = spots[i]["spr"]
			var d := 0.55 + 0.05 * (i if k % 2 == 1 else spots.size() - 1 - i)
			_tw.tween_property(spr, "position:y", float(spots[i]["rest_y"]) + 7.0, 0.14).set_delay(d)
			_tw.tween_property(spr, "position:y", float(spots[i]["rest_y"]), 0.24).set_delay(d + 0.34)

## Question (after _begin): the student you picked stands up, and the class turns to listen.
func ask(who: int) -> void:
	var k := _count("ask")
	if who < 0 or who >= spots.size():
		return
	Sfx.play("chair", -3.0)
	var s: Dictionary = spots[who]
	look_at_point(Vector2(float(s["x"]), float(s["foot"]) - 96.0), 1.07 if k % 2 == 1 else 1.05, 0.26, 0.95, 0.5, 324.0)
	var spr: Sprite2D = s["spr"]
	if not Juice.motion_ok():
		spr.position.y = float(s["rest_y"]) - 16.0
		_tw.tween_callback(func(): spr.position.y = float(s["rest_y"])).set_delay(1.6)
		return
	_tw.tween_property(spr, "position:y", float(s["rest_y"]) - 22.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(spr, "position:y", float(s["rest_y"]), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT).set_delay(1.55)
	for i in spots.size():
		if i != who:
			var b: Node2D = spots[i]["body"]
			_tw.tween_property(b, "position:x", 5.0 * signf(float(s["x"]) - float(spots[i]["x"])), 0.22).set_delay(0.06)
			_tw.tween_property(b, "position:x", 0.0, 0.3).set_delay(1.5)

## Wait: the room goes quiet, the clock is the loudest thing in it, and a thought starts
## somewhere new each time and moves through the class.
func hush() -> void:
	_begin()
	var k := _count("wait")
	var from := _hands
	_hushed = true
	Music.duck(true)
	_tw.tween_callback(_unhush).set_delay(1.7)
	for j in 3:
		_tw.tween_callback(Sfx.play.bind("tock", 0.0, 1.0 if j % 2 == 0 else 0.86)).set_delay(0.42 * j)
	if not Juice.motion_ok():
		_dim.color.a = 0.34
		_tw.tween_callback(func(): _dim.color.a = 0.0).set_delay(1.6)
		_set_hands(from + 3.0)
	else:
		_tw.tween_property(_dim, "color:a", 0.42, 0.3)
		_tw.tween_property(_dim, "color:a", 0.0, 0.5).set_delay(1.45)
		for j in 3:
			_tw.tween_method(_set_hands, from + j, from + j + 1.0, 0.10).set_delay(0.42 * j)
		look_at_point(CLOCK_AT.lerp(Vector2(480, 200), [0.35, 0.8, 0.6][k % 3]), 1.06, 0.7, 0.55, 0.6, 324.0)
	var n := spots.size()
	for j in n:
		var i := (j * 3 + k * 2) % n if n % 3 != 0 else (j + k * 2) % n
		_tw.tween_callback(_think.bind(i)).set_delay(0.12 * j)
	_tw.tween_callback(func(): for s in spots: (s["emote"] as Sprite2D).visible = false).set_delay(1.8)

func _unhush() -> void:
	_hushed = false
	Music.duck(false)

func _exit_tree() -> void:
	if _hushed:
		_unhush()

func _think(i: int) -> void:
	var t: Texture2D = Art.tex("res://assets/ui/emote_dots.png")
	var e: Sprite2D = spots[i]["emote"]
	if t != null:
		e.texture = t
		e.scale = Vector2.ONE * (36.0 / float(t.get_width()))
		e.visible = true

## Repair: the last figure is wiped off and the same idea goes up another way.
func repair() -> void:
	_begin()
	var k := _count("repair")
	Sfx.play("wipe", 0.0, 1.0 if k % 2 == 1 else 0.92)
	_tw.tween_callback(Sfx.play.bind("chalk_b" if k % 2 == 1 else "chalk_a", -2.0)).set_delay(0.34)
	board.redraw()
	look_at_point(BOARD_AT + board.focus() * 2.0, 1.08, 0.2, 0.62, 0.5, 324.0)
	if Juice.motion_ok():
		var dust := Node2D.new()          # chalk dust where the old figure was
		dust.position = BOARD_AT + board.focus() * 2.0
		add_child(dust)
		move_child(dust, back_row().get_index())
		var bits := []
		for i in 16:
			bits.append(Vector2(fposmod(i * 37.0, 72.0) - 36.0, fposmod(i * 53.0, 44.0) - 22.0))
		dust.draw.connect(func():
			for i in bits.size():
				dust.draw_rect(Rect2(bits[i] + Vector2(0, dust.get_meta("t", 0.0) * (14.0 + i % 5 * 4.0)), Vector2(4, 4)), Color(0.95, 0.93, 0.86, 0.75 * (1.0 - dust.get_meta("t", 0.0)))))
		var tw := dust.create_tween()
		tw.tween_method(func(v: float): dust.set_meta("t", v); dust.queue_redraw(), 0.0, 1.0, 0.7)
		tw.tween_callback(dust.queue_free)

## Check (after _begin): everyone shows an answer at once. How much is written on the cards is the class's
## comprehension, the same reading as the bar; no single student is marked right or wrong.
func show_answers(comprehension: float, student_states: Array = []) -> void:
	var k := _count("check")
	board.tally(k)
	Sfx.play("cards", 0.0, [1.0, 1.12, 0.92][k % 3])
	var n := _props.size()
	for i in n:
		var p: Node2D = _props[i]
		# Show individual answer cards on every check so the teacher can tell who followed vs who is stuck.
		var st := str(student_states[i]) if i < student_states.size() else ("got" if (i * 3 + k) % 10 < int(roundf(comprehension / 10.0)) else "unsure")
		p.set_meta("status", st)
		p.set_meta("lines", 3 if st == "got" else 2 if st == "partial" else 1)
		p.set_meta("tint", 2 if st == "got" else 0 if st == "partial" else 1)
		p.queue_redraw()
		var d: float = 0.045 * [i, n - 1 - i, absi(i * 2 - n + 1) / 2][k % 3]
		if not Juice.motion_ok():
			p.visible = true
			_tw.tween_callback(p.hide).set_delay(1.9)
			continue
		p.position.y = 46.0
		_tw.tween_callback(p.show).set_delay(d)
		_tw.tween_property(p, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(d)
		_tw.tween_property(p, "position:y", 52.0, 0.22).set_ease(Tween.EASE_IN).set_delay(1.75 + d)
		_tw.tween_callback(p.hide).set_delay(1.98 + d)
	look_at_point(Vector2([480, 300, 660][k % 3], 250), 1.05, 0.3, 1.0, 0.5, 324.0)

## A new reaction from the scene takes the arm down first.
func react(i: int, affect: String, emote_key: String = "") -> void:
	if i >= 0 and i < spots.size():
		_arm_down(i)
	super.react(i, affect, emote_key)

## A hand goes up: the same calm face for everyone, on their own body (tools/art/v3/raised.py).
func _arm_up(i: int) -> void:
	var t: Texture2D = Art.tex(V3 + "raised_%s.png" % str(spots[i]["pid"]))
	var spr: Sprite2D = spots[i]["spr"]
	if t == null or spots[i].has("was"):
		return
	spots[i]["was"] = spr.texture
	spr.texture = t
	(spots[i]["emote"] as Sprite2D).visible = false
	spots[i]["head"] = -20.0                            # the picture has room above for the hand
	spr.offset.y += -20.0
	if Juice.motion_ok():
		var b: Node2D = spots[i]["body"]
		b.position.y = 9.0
		b.create_tween().tween_property(b, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _arm_down(i: int) -> void:
	if spots[i].has("was"):
		var spr: Sprite2D = spots[i]["spr"]
		spr.texture = spots[i]["was"]
		spr.offset.y -= float(spots[i]["head"])
		spots[i].erase("was")
		spots[i]["head"] = 0.0

## Low attention reads in how they sit: the same number as the bar, never a new one.
func posture(attention: float) -> void:
	for i in spots.size():
		var b: Node2D = spots[i]["body"]
		var to := (100.0 - clampf(attention, 0.0, 100.0)) * 0.10
		b.set_meta("slump", to)

func _process(delta: float) -> void:
	super._process(delta)
	for s in spots:
		var spr: Sprite2D = s["spr"]
		spr.offset.y = lerpf(spr.offset.y, float((s["body"] as Node2D).get_meta("slump", 0.0)) + float(s.get("head", 0.0)), minf(1.0, delta * 3.0))

# --- drawing ------------------------------------------------------------------------------------

func _set_hands(v: float) -> void:
	_hands = v
	_clock.queue_redraw()

func _draw_clock() -> void:
	var a := TAU * _hands / 12.0 - PI / 2.0
	_clock.draw_line(Vector2.ZERO, Vector2.from_angle(a) * 13.0, INK, 2.0)
	_clock.draw_line(Vector2.ZERO, Vector2.from_angle(TAU * 10.0 / 12.0 - PI / 2.0 + _hands * 0.01) * 8.0, INK, 3.0)
	_clock.draw_rect(Rect2(-2, -2, 4, 4), Color("9b3540"))

func _draw_prop(p: Node2D) -> void:
	var pid := str(spots[int(p.get_meta("i"))]["pid"])
	var skin := Color(str(SKIN.get(pid, "e0a060")))
	var status := str(p.get_meta("status", "partial"))
	# An answer card held up in both hands, below the chin, colour-coded for quick reading.
	var face: Color = Color("d8f3de") if status == "got" else Color("fdf8ea") if status == "partial" else Color("fde2df")
	var ink_mark: Color = Color("23703a") if status == "got" else Color("7a5f26") if status == "partial" else Color("9e302a")
	p.draw_rect(Rect2(-26, -62, 52, 36), INK)
	p.draw_rect(Rect2(-24, -60, 48, 32), face)
	p.draw_rect(Rect2(-24, -32, 48, 4), face.darkened(0.16))
	if status == "got":
		p.draw_polyline(PackedVector2Array([Vector2(-8, -44), Vector2(-2, -38), Vector2(10, -52)]), ink_mark, 3.0)
	elif status == "unsure":
		p.draw_rect(Rect2(-2, -54, 5, 11), ink_mark)
		p.draw_rect(Rect2(-2, -40, 5, 4), ink_mark)
	else:
		for r in int(p.get_meta("lines", 2)):
			p.draw_rect(Rect2(-16, -54 + r * 8, 28 - r * 6, 3), ink_mark)
	for x in [-30, 22]:
		p.draw_rect(Rect2(x, -48, 10, 14), INK)
		p.draw_rect(Rect2(x + 2, -46, 6, 10), skin)
