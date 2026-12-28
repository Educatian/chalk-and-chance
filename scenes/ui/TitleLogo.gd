extends Control
## The big logo. The words drop in, the die falls on the second word, hops and comes to rest on "&":
## about a second, and nothing waits for it. Later the die turns over once in a while. With reduced
## motion the logo simply stands there. Art: tools/art/v3/title_menu.py.
const Kit = preload("res://scenes/ui/TitleKit.gd")
const REST := Vector2(162, -2)            # the die's picture, in texels, when it lies still
const LANDS := 0.55
const ENDS := 1.0
const HOP := 0.65
const STEPS := 12
var _word: Sprite2D
var _die: Sprite2D
var _t := 0.0
var _next := 0.0
var _hop := -1.0
var _ticked := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_word = Kit.pic(self, "logo", 0, 0)
	_die = Kit.pic(self, "die", REST.x, REST.y, Rect2(0, 0, 60, 60))
	if Juice.motion_ok():
		_next = randf_range(7.0, 10.0)
		_pose()
	else:
		set_process(false)

func still() -> bool:
	return _hop < 0.0 and (_t >= ENDS or not is_processing())

func _process(delta: float) -> void:
	_t += minf(delta, 0.05)               # a slow first frame must not swallow the entrance
	if _t < ENDS + 0.1:
		_pose()
		return
	_next -= delta
	if _next <= 0.0 and _hop < 0.0:
		_hop = 0.0
	if _hop >= 0.0:
		_hop += delta
		var p := clampf(_hop / HOP, 0.0, 1.0)
		_set_die(Vector2(0, -12.0 * sin(p * PI)), -p)
		if p >= 1.0:
			_hop = -1.0
			_next = randf_range(8.0, 12.0)
			_set_die(Vector2.ZERO, 0.0)

## turn: whole turns still to go (0 is "&" upright)
func _set_die(off: Vector2, turn: float) -> void:
	_die.position = ((REST + off).round()) * Kit.T
	_die.region_rect.position.x = posmod(roundi(turn * STEPS), STEPS) * 60

func _pose() -> void:
	var w := clampf(_t / 0.32, 0.0, 1.0)
	var bump := sin(clampf((_t - LANDS) / 0.12, 0.0, 1.0) * PI) * 2.0      # the die lands on the word
	_word.position.y = roundf(-112.0 * pow(1.0 - w, 3.0) + bump) * Kit.T
	var off := Vector2.ZERO
	if _t < LANDS:
		var a := clampf((_t - 0.12) / (LANDS - 0.12), 0.0, 1.0)
		off = Vector2(lerpf(64.0, 9.0, a), -96.0 * (1.0 - a * a))
	elif _t < 0.84:
		var a := (_t - LANDS) / (0.84 - LANDS)
		off = Vector2(lerpf(9.0, 1.0, a), -15.0 * sin(a * PI))
	elif _t < ENDS:
		var a := (_t - 0.84) / (ENDS - 0.84)
		off = Vector2(lerpf(1.0, 0.0, a), -4.0 * sin(a * PI))
	_set_die(off, 1.5 * pow(1.0 - clampf(_t / ENDS, 0.0, 1.0), 1.4))
	if _t >= LANDS and not _ticked:
		_ticked = true
		Sfx.play("tick")
