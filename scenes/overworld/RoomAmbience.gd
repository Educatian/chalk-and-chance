extends Node2D
## Light, air and life around the lesson. Presentation only: reads the period clock and the
## player's position, never writes game state and logs nothing. With reduced motion the room
## keeps its light but nothing drifts, sways or strolls.
const Crisp = preload("res://scripts/Crisp.gd")
const Art = preload("res://scripts/Art.gd")
const RoomStage = preload("res://scenes/overworld/RoomStage.gd")
const Walker = preload("res://scenes/overworld/Walker.gd")
const T := 32.0
const PASSERS := ["extra_a", "extra_b", "extra_c", "extra_d", "mr_hollis", "principal_reyes", "coach_vee"]

var day := 0.0                # 0 morning .. 1 end of the period
var _shafts: Array = []
var _light: Node2D
var _air: CPUParticles2D
var _next_passer := 2.5
var _next_yard := 5.0
var _motion := true
var _rng := RandomNumberGenerator.new()   # own dice: scenery never touches the lesson's random stream

func _ready() -> void:
	_motion = Juice.motion_ok()
	_light = Node2D.new()
	_light.z_index = 0          # on the floor, under people
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for win in [Vector2(2, 6), Vector2(7, 11)]:
		# One wide patch per window bay, cut by its mullions, with a brighter heart.
		var mid: float = (win.x + win.y) * 0.5
		for part in [Vector3(win.x, mid, 3.0), Vector3(mid, win.y, 3.0), Vector3(win.x, mid, 14.0), Vector3(mid, win.y, 14.0)]:
			var p := Polygon2D.new()
			p.material = add
			p.set_meta("row", part.x)
			p.set_meta("rows", part.y - part.x)
			p.set_meta("inset", part.z)
			_light.add_child(p)
			_shafts.append(p)
	add_child(_light)
	_set_light()
	if _motion:
		_air = CPUParticles2D.new()
		_air.amount = 26
		_air.lifetime = 9.0
		_air.preprocess = 9.0
		_air.position = Vector2(7.0 * T, 6.5 * T)
		_air.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_air.emission_rect_extents = Vector2(6.0 * T, 4.6 * T)
		_air.direction = Vector2(1, 0.4)
		_air.gravity = Vector2(0, 1.2)
		_air.initial_velocity_min = 2.0
		_air.initial_velocity_max = 7.0
		_air.scale_amount_min = 1.0
		_air.scale_amount_max = 2.0
		var g := Gradient.new()
		g.set_color(0, Color(1, 0.95, 0.75, 0.0))
		g.add_point(0.3, Color(1, 0.95, 0.75, 0.55))
		g.add_point(0.7, Color(1, 0.95, 0.75, 0.45))
		g.set_color(g.get_point_count() - 1, Color(1, 0.95, 0.75, 0.0))
		_air.color_ramp = g
		_air.z_index = 7
		add_child(_air)
	else:
		# a still hallway is not an empty one
		_place_still("extra_c", Vector2(24.9, 8.0) * T, Vector2.LEFT)

func set_day(v: float) -> void:
	if absf(v - day) < 0.004:
		return
	day = clampf(v, 0.0, 1.0)
	_set_light()

## The sun moves over the lesson: patches slide and lengthen, and the colour warms.
func _set_light() -> void:
	var reach := lerpf(4.4, 6.6, day)
	var drop := lerpf(0.35, 2.0, day)
	var col := Color(1.0, 0.90, 0.62).lerp(Color(1.0, 0.72, 0.42), day)
	for p: Polygon2D in _shafts:
		var y := float(p.get_meta("row")) * T
		var k := float(p.get_meta("inset"))
		var h := float(p.get_meta("rows")) * T
		var x0 := T + 1.0
		var x1 := x0 + reach * T - k * 3.0
		p.polygon = PackedVector2Array([Vector2(x0, y + k), Vector2(x1, y + drop * T + k),
			Vector2(x1, y + drop * T + h - k), Vector2(x0, y + h - k)])
		var a := Color(col, 0.17)
		var b := Color(col, 0.02)
		p.vertex_colors = PackedColorArray([a, b, b, a])

func _process(delta: float) -> void:
	if not _motion:
		return
	_next_passer -= delta
	if _next_passer <= 0.0:
		_next_passer = _rng.randf_range(5.0, 11.0)
		_send_passer()
	_next_yard -= delta
	if _next_yard <= 0.0:
		_next_yard = _rng.randf_range(5.0, 9.0)
		_send_leaf()

func _send_passer() -> void:
	var w := Walker.new()
	var down := _rng.randf() < 0.5
	var x := _rng.randf_range(24.8, 26.0) * T
	var a := Vector2(x, -3.5 * T)
	var b := Vector2(x, 17.0 * T)
	var route: Array = [a, b] if down else [b, a]
	var roll := _rng.randf()
	if roll < 0.45:              # glance in at the door on the way past
		var door := Vector2(24.75 * T, 6.35 * T)
		route = [route[0], Vector2(x, door.y), door, Vector2i.LEFT, _rng.randf_range(1.4, 2.8), Vector2(x, door.y), route[1]]
	w.setup(PASSERS[_rng.randi() % PASSERS.size()], route, _rng.randf_range(40.0, 62.0))
	w.z_index = 2
	w.done.connect(w.queue_free)
	add_child(w)

func _place_still(sheet: String, at: Vector2, dir: Vector2) -> void:
	var w := Walker.new()
	w.setup(sheet, [at])
	w.face(dir)
	w.z_index = 2
	add_child(w)

func _send_leaf() -> void:
	var s := RoomStage.sprite("props/leaf.png", Vector2(_rng.randf_range(-90, -40), _rng.randf_range(-60, 160)))
	s.z_index = 3
	add_child(s)
	var to := s.position + Vector2(_rng.randf_range(10, 40), _rng.randf_range(90, 170))
	var tw := create_tween()
	tw.tween_property(s, "position:y", to.y, 4.0)
	tw.parallel().tween_property(s, "position:x", to.x, 4.0).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(s, "rotation", _rng.randf_range(2.0, 6.0), 4.0)
	tw.tween_property(s, "modulate:a", 0.0, 1.2)
	tw.tween_callback(s.queue_free)
