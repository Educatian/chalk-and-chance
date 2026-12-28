extends Sprite2D
## The board behind the class. It is written on as the lesson goes: one figure for each part
## presented, and the same idea drawn another way when the teacher re-explains it. It repeats what
## Lesson Progress already shows and judges nothing. 118x28 texels, three figures at a time.
const W := 118
const H := 28
const SLOT := 39
const FORMS := ["bar", "circle", "line", "dots"]
const FRACTIONS := [[1, 2], [1, 4], [3, 4], [2, 4], [1, 8], [4, 8], [5, 8], [1, 3], [2, 3]]
const DIGITS := {"1": "010110010010111", "2": "110001010100111", "3": "110001010001110", "4": "101101111001001",
	"5": "111100110001110", "8": "111101111101111"}

var fractions := true
var parts := 0                      # how many parts have been presented
var by_hand: Array = []             # cells you shaded yourself for the next part, if you did
var _form := {}                     # part -> which way it is drawn now
var _img: Image
var _ink: Array = []
var _wet: Array = []                # [x, y, colour] still to be drawn
var _rate := 0.0
var _debt := 0.0

func setup(style: String, about_fractions: bool) -> void:
	fractions = about_fractions
	centered = false
	scale = Vector2(2, 2)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ink = [Color("eef3e4"), Color("fbdc82"), Color("f8a78a"), Color("b3daf0")] if style == "kr" else [Color("31437a"), Color("377a45"), Color("9b3540"), Color("1c5f69")]
	_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	texture = ImageTexture.create_from_image(_img)

## Where the newest figure is, in board texels from the top left.
func focus() -> Vector2:
	return Vector2(clampi((parts - 1) % 3, 0, 2) * SLOT + 20, 14)

## The next part of the lesson goes up. After three the board is wiped and started again.
func present() -> void:
	_settle()
	if parts % 3 == 0:
		_img.fill(Color(0, 0, 0, 0))
	parts += 1
	_form[parts] = (parts - 1) % FORMS.size() if by_hand.is_empty() else 0
	_draw_part(0.42)
	by_hand = []

## The fraction the next part is about, and the colour a bar is drawn in.
func upcoming() -> Array:
	return FRACTIONS[parts % FRACTIONS.size()]

func bar_ink() -> Color:
	return _ink[0]

## The same idea, drawn another way in another colour.
func redraw() -> void:
	_settle()
	if parts == 0:
		return
	_img.fill_rect(Rect2i((parts - 1) % 3 * SLOT, 0, SLOT, H), Color(0, 0, 0, 0))
	_form[parts] = (int(_form[parts]) + 1) % FORMS.size() if by_hand.is_empty() else FORMS.find(other_way())
	_draw_part(0.5)
	by_hand = []

## Redrawn by hand, a figure becomes a point on a number line, and a line becomes a bar.
func other_way() -> String:
	return "bar" if FORMS[int(_form.get(parts, 0))] == "line" else "line"

## How the newest figure is drawn: one of FORMS.
func form() -> String:
	return FORMS[int(_form.get(parts, 0))]

func current() -> Array:
	return FRACTIONS[(parts - 1) % FRACTIONS.size()]

func snapshot() -> Image:                # the newest figure as it is on the board
	_settle()
	return _img.get_region(Rect2i((parts - 1) % 3 * SLOT, 0, SLOT, H))

## Whole-class checks are tallied along the edge.
func tally(n: int) -> void:
	_settle()
	for k in mini(n, 10):
		for y in 4:
			_dot(W - 3 - (k % 5) * 2, 2 + int(k / 5.0) * 6 + y, _ink[1])
	(texture as ImageTexture).update(_img)

func _draw_part(secs: float) -> void:
	var x := (parts - 1) % 3 * SLOT + 3
	var c: Color = _ink[int(_form[parts]) % _ink.size()]
	if fractions:
		var f: Array = FRACTIONS[(parts - 1) % FRACTIONS.size()]
		_figure(FORMS[int(_form[parts])], f[0], f[1], x, c)
	else:
		_notes(int(_form[parts]), x, c)
	_rate = float(_wet.size()) / secs
	_debt = 0.0
	if not Juice.motion_ok() or not is_inside_tree():
		_settle()

func _process(delta: float) -> void:
	if _wet.is_empty():
		return
	_debt += _rate * delta
	var n := mini(int(_debt), _wet.size())
	_debt -= n
	for i in n:
		_dot(_wet[i][0], _wet[i][1], _wet[i][2])
	_wet = _wet.slice(n)
	(texture as ImageTexture).update(_img)

func _settle() -> void:
	for p in _wet:
		_dot(p[0], p[1], p[2])
	_wet.clear()
	(texture as ImageTexture).update(_img)

func _dot(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		_img.set_pixel(x, y, c)

func _box(x: int, y: int, w: int, h: int, c: Color) -> void:
	for i in w:
		_wet.append([x + i, y, c]); _wet.append([x + i, y + h - 1, c])
	for j in h:
		_wet.append([x, y + j, c]); _wet.append([x + w - 1, y + j, c])

func _fill(x: int, y: int, w: int, h: int, c: Color) -> void:
	for i in w:
		for j in h:
			if (i + j) % 2 == 0:
				_wet.append([x + i, y + j, c])

func _number(n: int, x: int, y: int, c: Color) -> void:
	var bits: String = DIGITS[str(n)]
	for i in 15:
		if bits[i] == "1":
			_wet.append([x + i % 3, y + int(i / 3.0), c])

func _figure(form: String, a: int, b: int, x: int, c: Color) -> void:
	match form:
		"bar":
			var w := 24
			_box(x, 8, w + 1, 12, c)
			for i in range(1, b):
				for j in 12:
					_wet.append([x + i * w / b, 8 + j, c])
			for i in (by_hand if by_hand.size() == a else range(a)):
				_fill(x + i * w / b + 1, 9, w / b - 1, 10, c)
		"circle":
			for k in 72:
				var t := TAU * k / 72.0
				_wet.append([x + 12 + roundi(cos(t) * 11.0), 14 + roundi(sin(t) * 11.0), c])
			for i in b:
				var t := TAU * i / b - PI / 2.0
				for r in 11:
					_wet.append([x + 12 + roundi(cos(t) * r), 14 + roundi(sin(t) * r), c])
			for yy in range(-10, 11):
				for xx in range(-10, 11):
					if xx * xx + yy * yy < 100 and (xx + yy) % 2 == 0 and fposmod(atan2(yy, xx) + PI / 2.0, TAU) < TAU * a / b:
						_wet.append([x + 12 + xx, 14 + yy, c])
		"line":
			for i in 25:
				_wet.append([x + i, 15, c])
			for i in b + 1:
				for j in (7 if i == 0 or i == b else 3):
					_wet.append([x + i * 24 / b, 15 - (3 if i == 0 or i == b else 1) + j, c])
			for j in 6:
				_wet.append([x + a * 24 / b, 5 + j, c])
			for d in [[-1, 9], [1, 9], [-2, 8], [2, 8]]:
				_wet.append([x + a * 24 / b + d[0], d[1], c])
		"dots":
			var per := 4 if b > 4 else b
			for i in b:
				var ox := x + (i % per) * 6
				var oy := 9 + int(float(i) / per) * 7
				_box(ox, oy, 5, 5, c)
				if i < a:
					_fill(ox + 1, oy + 1, 3, 3, c)
	_number(a, x + 29, 6, c)
	for i in 5:
		_wet.append([x + 28 + i, 13, c])
	_number(b, x + 29, 16, c)

## Imported lessons on other topics: notes, a web, steps and a sketch, with no words to get wrong.
func _notes(form: int, x: int, c: Color) -> void:
	match form:
		0:
			for r in 4:
				_box(x, 5 + r * 5, 2, 2, c)
				for i in 24 - (r * 7) % 9:
					_wet.append([x + 5 + i, 6 + r * 5, c])
		1:
			_box(x + 11, 10, 11, 8, c)
			for d in [[0, 4], [24, 4], [0, 20], [24, 20]]:
				_box(x + d[0], d[1], 8, 5, c)
				for i in 5:
					_wet.append([x + (9 + i if d[0] == 0 else 23 - i), (9 if d[1] == 4 else 18) + (0 if d[1] == 4 else 1), c])
		2:
			for r in 3:
				_box(x + r * 11, 17 - r * 5, 9, 7, c)
		3:
			for i in 28:
				_wet.append([x + 2 + i, 21, c])
				_wet.append([x + 2 + i, 19 - int(12.0 * sin(PI * i / 28.0)), c])
			for j in 16:
				_wet.append([x + 2, 5 + j, c])
