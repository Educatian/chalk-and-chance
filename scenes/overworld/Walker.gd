extends Node2D
## A person strolling through the scenery (hallway, yard). Never on a classroom tile, never
## blocks, never logged: scenery only.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const RoomStage = preload("res://scenes/overworld/RoomStage.gd")
const ROW := {Vector2.DOWN: 0, Vector2.LEFT: 1, Vector2.RIGHT: 2, Vector2.UP: 3}
var speed := 46.0
var _route: Array = []        # Vector2 points; a float entry = pause for that many seconds
var _spr: Sprite2D
var _t := 0.0
var _wait := 0.0
var _row := 0
signal done

func setup(sheet: String, route: Array, spd := 46.0) -> Node2D:
	speed = spd
	_route = route.duplicate()
	add_child(RoomStage.contact_shadow(28, 14))
	_spr = Sprite2D.new()
	_spr.texture = Art.tex("res://assets/v3/cast/%s_walk.png" % sheet)
	_spr.region_enabled = true
	_spr.centered = false
	_spr.position = Vector2(-16, -61)
	Crisp.on(_spr)
	add_child(_spr)
	position = _route.pop_front()
	_frame(1)
	return self

func face(dir: Vector2) -> void:
	_row = ROW.get(dir, 0)
	_frame(1)

func _frame(col: int) -> void:
	_spr.region_rect = Rect2(col * 32, _row * 64, 32, 64)

func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	if _route.is_empty():
		return
	var goal = _route[0]
	if goal is float:
		_wait = goal
		_route.pop_front()
		_frame(1)
		return
	if goal is Vector2i:          # look that way
		face(Vector2(goal))
		_route.pop_front()
		return
	var d: Vector2 = goal - position
	var step := speed * delta
	if d.length() <= step:
		position = goal
		_route.pop_front()
		if _route.is_empty():
			_frame(1)
			done.emit()
		return
	_row = ROW[(Vector2.RIGHT if d.x > 0 else Vector2.LEFT) if absf(d.x) > absf(d.y) else (Vector2.DOWN if d.y > 0 else Vector2.UP)]
	position += d.normalized() * step
	_t += delta * speed / 46.0
	_frame([0, 1, 2, 1][int(_t * 7.0) % 4])
