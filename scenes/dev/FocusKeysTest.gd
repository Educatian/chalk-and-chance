extends Node
## Tab and the arrows on a page with a card over it: always on the card, never on what lies under it.
var _bad := 0

func _press(a: String) -> void:
	var e := InputEventKey.new()
	e.keycode = {"tab": KEY_TAB, "left": KEY_LEFT, "right": KEY_RIGHT, "down": KEY_DOWN}[a]
	e.physical_keycode = e.keycode
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame

func _ok(what: String, good: bool) -> void:
	_bad += int(not good)
	print("KEYS | [%s] %s" % ["OK " if good else "FAIL", what])

func _button(p: Control, n: String, at: Vector2) -> Button:
	var b := Button.new()
	b.name = n
	b.text = n
	b.position = at
	b.size = Vector2(120, 60)
	p.add_child(b)
	return b

func _ready() -> void:
	var page := Control.new()
	page.size = Vector2(960, 540)
	add_child(page)
	for i in 3:
		_button(page, "under%d" % i, Vector2(40 + i * 200, 300))
	var focus := func() -> String:
		var f := get_viewport().gui_get_focus_owner()
		return str(f.name) if f != null else ""
	await get_tree().process_frame
	await _press("tab")
	_ok("with nothing chosen, Tab reaches the first button (%s)" % focus.call(), focus.call() == "under0")
	var card := Control.new()
	card.name = "SomeOverlay"
	card.size = page.size
	page.add_child(card)
	for i in 3:
		_button(card, "on%d" % i, Vector2(140 + i * 200, 320))
	var seen := []
	for i in 7:
		await _press("tab")
		seen.append(focus.call())
	_ok("with a card open Tab stays on it, round and round %s" % [seen], seen == ["on0", "on1", "on2", "on0", "on1", "on2", "on0"])
	await _press("right")
	var r: String = focus.call()
	await _press("down")
	_ok("the arrows move on the card and never off it (%s, %s)" % [r, focus.call()], r == "on1" and focus.call() == "on1")
	card.queue_free()
	await get_tree().process_frame
	await _press("tab")
	_ok("the card is gone: Tab works on the page again (%s)" % focus.call(), focus.call().begins_with("under"))
	print("FOCUS KEYS TEST: %s" % ("PASS" if _bad == 0 else "FAIL %d" % _bad))
	get_tree().quit(int(_bad > 0))
