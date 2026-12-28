extends Control
## The way out of a lesson that has no room to walk out of (the lecture and the crisis): a Leave
## button and Esc, and the same question the classroom asks. Leaving posts no result.
## The two answers are ordinary logged buttons, as in the classroom; Leave itself is not logged.

const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")

const ASK := "Leave this lesson?\nThe period ends now and this try won't count."

## The button, for a page authored at 480x270. `can` says whether leaving makes sense right now.
static func button(host: Control, at: Rect2, can: Callable) -> Button:
	var b := Hands.unlogged(Button.new())
	b.name = "Leave"
	b.text = "Leave"
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Esc"
	UiKit.style_board_button(b, UiText.S_CAPTION, 4)
	b.clip_text = true
	b.position = at.position
	b.size = at.size
	b.ready.connect(func(): b.size = at.size)      # again, once the real font is measured
	b.pressed.connect(func():
		if can.call():
			ask(host))
	return b

static func open_on(host: Node) -> Control:
	return host.get_node_or_null("LeavePrompt")

static func ask(host: Control) -> void:
	if open_on(host) != null:
		return
	var card: Control = new()
	card.name = "LeavePrompt"
	card.z_index = 100
	host.add_child(card)

## Esc: ask, or stay when already asked. True when the key was used.
static func key(host: Control, event: InputEvent, can: bool) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	var card := open_on(host)
	if card != null:
		if event.keycode == KEY_ESCAPE:
			card.close()
			return true
		return not event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB, KEY_UP, KEY_DOWN]      # no moves behind the card
	if event.keycode == KEY_ESCAPE and can:
		ask(host)
		return true
	return false

var _back: Control

func close() -> void:
	name = "LeavePromptClosing"
	queue_free()
	if is_instance_valid(_back) and _back.is_visible_in_tree():
		_back.grab_focus()

func _ready() -> void:
	set_meta("card", true)
	_back = get_viewport().gui_get_focus_owner()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var page := Control.new()
	page.size = UiText.DESIGN
	page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)
	UiText.keep_centered(page)
	var card := UiKit.panel("board")
	card.position = Vector2(190, 146)
	card.size = Vector2(580, 248)
	page.add_child(card)
	var l := Label.new()
	l.text = ASK
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiText.style(l, UiText.BODY, Color(0.97, 0.96, 0.9))
	l.position = Vector2(214, 164)
	l.size = Vector2(532, 70)
	page.add_child(l)
	var y := 246.0
	for d in [["Stay in the lesson", close], ["Back to the mission hub", _go]]:
		var b := Button.new()
		b.text = d[0]
		UiKit.style_board_button(b, UiText.fs(14))
		b.pressed.connect(d[1])
		page.add_child(b)
		b.position = Vector2(214, y)
		b.size = Vector2(532, 64)
		if y < 250.0:
			b.grab_focus()
		y += 70.0
	Juice.pop_in(card)

func _go() -> void:
	Game.clear_lesson()
	SceneRouter.change_scene("res://scenes/ui/Hub.tscn")
