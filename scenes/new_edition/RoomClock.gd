extends Node
## New edition: the room does not stop while you talk to one student. The period clock runs, and the
## students you are not with drift a little, so a long talk has a price you can see.
signal bell
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const DRIFT := 0.55             # off-task points per second for everyone you are not with
const DRIFT_TOP := 80.0         # a talk never causes a disruption by itself; it leaves work to do
const RESTLESS := 45.0
const LAST_CALL := 20.0

var running := true
var _face: Label
var _present: Callable
var _leave: Callable
var _held: Callable              # true while class time should stand still (an answer on its way, a debrief open)
var _layer: Control
var _rang := false

func over(layer: Control, at: Vector2, present: Callable, leave: Callable, held := Callable()) -> Node:
	name = "RoomClock"
	_layer = layer
	_present = present
	_leave = leave
	_held = held
	_face = Label.new()
	_face.name = "RoomClockFace"
	_face.position = at
	_face.add_theme_font_override("font", UiKit.pixel_font())
	_face.add_theme_font_size_override("font_size", 24)
	_face.add_theme_color_override("font_outline_color", Color("14131c"))
	_face.add_theme_constant_override("outline_size", 6)
	_face.mouse_filter = Control.MOUSE_FILTER_PASS
	_face.tooltip_text = "Class time left. It keeps running while you talk."
	layer.add_child(_face)
	_show(float(Game.lesson.get("period_left", 0.0)))
	return self

func _process(delta: float) -> void:
	if not running or _rang or (_held.is_valid() and _held.call()) or not Game.lesson.get("active", false):
		return
	tick(minf(delta, 0.25))

func tick(dt: float) -> void:
	var left := maxf(0.0, float(Game.lesson.get("period_left", 0.0)) - dt)
	Game.lesson["period_left"] = left
	var here: Array = _present.call()
	var off: Dictionary = Game.lesson.get("offtask", {})
	for pid in off:
		var v := float(off[pid])
		off[pid] = maxf(0.0, v - 6.0 * dt) if pid in here else maxf(v, minf(DRIFT_TOP, v + DRIFT * dt))
	_show(left)
	if left <= 0.0:
		_ring()

func restless() -> int:
	return (Game.lesson.get("offtask", {}) as Dictionary).values().filter(func(v): return float(v) >= RESTLESS).size()

func _show(left: float) -> void:
	_face.visible = Game.lesson.get("active", false)
	_face.text = "%d:%02d" % [int(left) / 60, int(left) % 60]
	_face.add_theme_color_override("font_color", Color("ff9a80") if left <= LAST_CALL else Color("f2eedd"))

func _ring() -> void:
	_rang = true
	running = false
	Sfx.play("bell")
	bell.emit()
	var shade := ColorRect.new()
	shade.name = "BellCard"
	shade.z_index = 100                 # over every button and tool on the page
	shade.color = Color(0.03, 0.04, 0.08, 0.6)
	shade.position = Vector2(-1000, -600)
	shade.size = Vector2(2960, 1740)
	_layer.add_child(shade)
	var card := UiKit.panel("paper")
	card.position = Vector2(1240, 760)
	card.size = Vector2(480, 200)
	shade.add_child(card)
	var l := Label.new()
	l.text = "The bell rang. Class time ran out while you were talking."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector2(28, 28)
	l.custom_minimum_size = Vector2(424, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UiText.fs(17))
	l.add_theme_color_override("font_color", Color("2b2136"))
	card.add_child(l)
	var b := Button.new()
	b.text = "Finish up"
	UiKit.style_primary(b, UiText.fs(14))
	b.position = Vector2(130, 114)
	b.pressed.connect(func():
		shade.queue_free()
		_leave.call())
	card.add_child(b)
	b.size = Vector2(220, 62)
	for side in ["focus_next", "focus_previous", "focus_neighbor_left", "focus_neighbor_right", "focus_neighbor_top", "focus_neighbor_bottom"]:
		b.set(side, NodePath("."))
	b.grab_focus()

## While the card is up, keys belong to it alone (moves have number keys).
func _unhandled_key_input(_e: InputEvent) -> void:
	if _rang and _layer.has_node("BellCard"):
		get_viewport().set_input_as_handled()
