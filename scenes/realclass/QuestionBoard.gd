extends "res://scenes/realclass/ShadeStrip.gd"
## Two bars of the same length, 1/8 over 1/4. Shade one part of each and the answer can be seen.
## Same chalk and same hand as the lesson's board; what a student says is ringed on it.
const PARTS := [8, 4]
var mark := ""                         # what the last idea was about: big, same, share
var _part := [0, 0]                    # which part of each bar is being shaded

func start(korean: bool) -> void:
	setup(2, 2, false, korean)
	open = false

func bar() -> Rect2:
	return Rect2(62, 12, size.x - 78, size.y - 24)

func _row(i: int) -> Rect2:
	var r := bar()
	var h := (r.size.y - 8.0) * 0.5
	return Rect2(r.position.x, r.position.y + i * (h + 8.0), r.size.x, h)

func _cell(i: int) -> Rect2:
	var r := _row(i)
	var w: float = r.size.x / float(PARTS[i])
	return Rect2(r.position.x + w * int(_part[i]), r.position.y, w, r.size.y)

func _at(p: Vector2) -> int:
	for i in 2:
		if _row(i).grow_individual(6, 4, 6, 4).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if open and e is InputEventMouseButton and e.pressed:          # any part of a bar will do
		var i := _at(e.position)
		if i >= 0 and _hit[i].is_empty():
			_part[i] = clampi(int((e.position.x - _row(i).position.x) / (_row(i).size.x / PARTS[i])), 0, PARTS[i] - 1)
	super(e)

func _draw() -> void:
	var ink := Color("221a2c")
	var line := Color("f7f1dd") if kr else Color("31437a")
	var chalk := Color("fbdc82") if kr else Color("cf5550")
	var ring := Color("ff9f7a") if kr else Color("2b8288")
	draw_rect(Rect2(Vector2.ZERO, size), ink)
	draw_rect(Rect2(2, 2, size.x - 4, size.y - 4), Color("a0703f") if kr else Color("c3c8cf"))
	draw_rect(Rect2(7, 7, size.x - 14, size.y - 14), Color("2f6157") if kr else Color("f4f4ee"))
	var f := UiKit.pixel_font()
	for i in 2:
		var r := _row(i)
		var mid := r.get_center().y
		_num(f, "1", Vector2(36, mid - 11), 18, line)
		draw_rect(Rect2(26, mid - 1.5, 20, 3), line)
		_num(f, str(PARTS[i]), Vector2(36, mid + 12), 18, line)
		var c := _cell(i)
		var w := c.size.x / COLS
		for k in _hit[i]:
			var x := c.position.x + w * int(k)
			draw_rect(Rect2(x, c.position.y + 4, w + 0.5, c.size.y - 8), chalk)
		draw_rect(r, line, false, 3.0)
		for k in range(1, PARTS[i]):
			draw_rect(Rect2(r.position.x + r.size.x / PARTS[i] * k - 1.5, r.position.y, 3, r.size.y), line)
		match mark:
			"big":
				draw_arc(Vector2(36, mid + 11), 12.0, 0, TAU, 20, ring, 3.0)
			"same":
				draw_arc(Vector2(36, mid - 11), 11.0, 0, TAU, 20, ring, 3.0)
			"share":
				draw_rect(c.grow(1), ring, false, 5.0)
	if has_focus() and open:
		draw_rect(Rect2(3, 3, size.x - 6, size.y - 6), Color("f0bd4a"), false, 3.0)

## The same two bars on the board that stands in the room.
func draw_small(n: Node2D, line: Color) -> void:
	for i in 2:
		var y := -136.0 + i * 32.0
		var w: float = 60.0 / PARTS[i]
		if i in done:
			n.draw_rect(Rect2(-30 + w * int(_part[i]), y, w, 24), Color("fbdc82") if kr else Color("cf5550"))
		n.draw_rect(Rect2(-30, y, 60, 24), line, false, 2.0)
		for k in range(1, PARTS[i]):
			n.draw_rect(Rect2(-31 + w * k, y, 2, 24), line)
