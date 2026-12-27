extends Node2D
## A puff of chalk dust, with a few paper scraps when the moment deserves them. Cleans itself up.
## Skipped entirely under reduced motion. Over a class it is drawn behind the students (`behind` is
## the first of them), so nothing ever lands on a face.
const CHALK := Color(1.0, 0.97, 0.88)
const SCRAPS := [Color("fdf8ea"), Color("fbdc82"), Color("9fd8d0"), Color("f3a28f"), Color("b9cdef")]
var _p: Array = []
var _t := 0.0
var _life := 0.6

## `spread` is how wide it starts; `lift` how hard it goes up.
static func burst(parent: Node, at: Vector2, chalk: int, scraps: int = 0, spread := 60.0, lift := 150.0, behind: Node = null) -> void:
	if parent == null or not is_instance_valid(parent) or not Juice.motion_ok():
		return
	var d: Node2D = load("res://scripts/Dust.gd").new()
	d.position = at
	d.z_index = 12
	for i in chalk + scraps:
		var paper := i >= chalk
		d._p.append({"at": Vector2(randf_range(-spread, spread), randf_range(-4, 4)),
			"v": Vector2(randf_range(-1.0, 1.0) * (lift * 0.9), -randf_range(0.35, 1.0) * lift * (1.5 if paper else 1.0)),
			"s": Vector2(10, 7) if paper else Vector2.ONE * (4.0 if randf() < 0.65 else 6.0),
			"c": SCRAPS[i % SCRAPS.size()] if paper else CHALK, "r": randf() * TAU, "w": randf_range(-7, 7), "paper": paper})
	d._life = 1.15 if scraps > 0 else 0.6
	parent.add_child(d)
	if behind != null and behind.get_parent() == parent:
		d.z_index = 0
		parent.move_child(d, behind.get_index())

func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	for p in _p:
		var v: Vector2 = p["v"]
		v.y += (260.0 if p["paper"] else 330.0) * delta
		v.x *= 1.0 - 2.2 * delta
		if p["paper"]:
			v.y = minf(v.y, 60.0)
		p["v"] = v
		p["at"] += v * delta
		p["r"] += float(p["w"]) * delta
	queue_redraw()

func _draw() -> void:
	for p in _p:
		var end := _life if p["paper"] else 0.6
		var a := clampf((end - _t) / (end * 0.6), 0.0, 1.0)
		if a <= 0.0:
			continue
		var s: Vector2 = p["s"]
		if p["paper"]:
			draw_set_transform(p["at"], float(p["r"]), Vector2(1.0, absf(cos(float(p["r"]) * 1.7)) * 0.8 + 0.2))
			draw_rect(Rect2(-s * 0.5 - Vector2.ONE, s + Vector2(2, 2)), Color(0.13, 0.10, 0.17, a * 0.7))
			draw_rect(Rect2(-s * 0.5, s), Color(p["c"], a))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_rect(Rect2(((p["at"] as Vector2) - s * 0.5).snapped(Vector2(2, 2)), s), Color(p["c"], a * 0.9))
