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
const SLEEVE := {"deshawn_offtask": "4a5f26", "diego_ell": "861f13", "jordan_skeptic": "293528", "marcus_volatile": "cb4a01", "meilin_anxious": "1f6b67",
	"noah_g5_fractions": "365f88", "priya_quiet": "232042", "riley_avoidant": "4e3269", "sam_withdrawn": "51535a", "talia_dominator": "79214d"}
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
	look_at_point(at, 1.42 if k % 3 != 0 else 1.3, 0.22, 0.42, 0.45)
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
	look_at_point(Vector2(float(s["x"]), float(s["foot"]) - 96.0), 1.34 if k % 2 == 1 else 1.22, 0.26, 0.95, 0.5)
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
		look_at_point(CLOCK_AT.lerp(Vector2(480, 200), [0.35, 0.8, 0.6][k % 3]), 1.16, 0.7, 0.55, 0.6)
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
	look_at_point(BOARD_AT + board.focus() * 2.0, 1.56, 0.2, 0.62, 0.5)
	if Juice.motion_ok():
		var dust := Node2D.new()          # chalk dust where the old figure was
		dust.position = BOARD_AT + board.focus() * 2.0
		add_child(dust)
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
func show_answers(comprehension: float) -> void:
	var k := _count("check")
	board.tally(k)
	Sfx.play("cards", 0.0, [1.0, 1.12, 0.92][k % 3])
	var n := _props.size()
	for i in n:
		var p: Node2D = _props[i]
		p.set_meta("kind", k % 2)                       # answer cards, then a show of hands
		p.set_meta("lines", clampi(int(ceilf(comprehension / 25.0)), 1, 4))
		p.set_meta("tint", k % 3)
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
	look_at_point(Vector2([480, 300, 660][k % 3], 250), 1.12, 0.3, 1.0, 0.5)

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
		spr.offset.y = lerpf(spr.offset.y, float((s["body"] as Node2D).get_meta("slump", 0.0)), minf(1.0, delta * 3.0))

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
	if int(p.get_meta("kind", 0)) == 1:                 # an answer card held in both hands
		var face: Color = [Color("fdf8ea"), Color("fff1bd"), Color("d9f0f8")][int(p.get_meta("tint", 0))]
		p.draw_rect(Rect2(-26, -78, 52, 40), INK)
		p.draw_rect(Rect2(-24, -76, 48, 36), face)
		p.draw_rect(Rect2(-24, -44, 48, 4), face.darkened(0.16))
		for r in int(p.get_meta("lines", 1)):
			p.draw_rect(Rect2(-18, -70 + r * 7, 36 - (r * 13 + int(p.get_meta("i")) * 7) % 16, 3), Color("31437a"))
		for x in [-30, 22]:
			p.draw_rect(Rect2(x, -58, 10, 14), INK)
			p.draw_rect(Rect2(x + 2, -56, 6, 10), skin)
	else:                                               # a hand up, sleeve and all
		var sleeve := Color(str(SLEEVE.get(pid, "4b64a4")))
		var x := 34 if int(p.get_meta("i")) % 2 == 0 else -50
		p.draw_rect(Rect2(x, -112, 16, 66), INK)
		p.draw_rect(Rect2(x + 2, -98, 12, 52), sleeve)
		p.draw_rect(Rect2(x + 2, -112, 12, 14), skin)
		p.draw_rect(Rect2(x - 2, -134, 20, 24), INK)
		p.draw_rect(Rect2(x, -124, 16, 14), skin)
		for f in 4:
			p.draw_rect(Rect2(x + f * 4, -132, 3, 9), skin)
