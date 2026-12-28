extends Node
## Headless checks for the first page: who does what rotates, windows answer without a new kind of
## record, Play walks in and can be skipped, and a returning player sees only what is saved.
##   godot --headless --path . --scene res://scenes/dev/TitleTest.tscn
const SchoolFront = preload("res://scenes/ui/SchoolFront.gd")
const TitleLines = preload("res://scripts/TitleLines.gd")
const LOGIN := "res://scenes/ui/Login.tscn"
const PHONE := 375.0 / 540.0        # a 667x375 phone shows the 540-high page at this scale

var _bad := 0
var _stack: Node

func _ok(what: String, good: bool) -> void:
	print("TITLE | [%s] %s" % ["OK " if good else "BAD", what])
	if not good:
		_bad += 1

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _open() -> Control:
	SceneRouter.change_scene(LOGIN)
	await _wait(0.1)
	var page: Control = SceneRouter._current
	page._logo.skip()
	await _wait(0.4)
	return page

func _key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _events() -> Array:
	return Telemetry._buffer.map(func(d): return str(d["event"]))

func _ready() -> void:
	Telemetry._net = false
	LLMClient.use_stub = true
	TTSClient.enabled = false
	_stack = Node.new()
	add_child(_stack)
	SceneRouter.set_stack(_stack)
	GameState.settings["language"] = "en"
	GameState.settings["reduced_motion"] = false
	GameState.badges = []
	GameState.attempts = {}
	GameState.leaderboard_records = []
	_rotation()
	_words()
	_left_off()
	await _windows()
	await _walk_in()
	await _sizes()
	print("TITLE TEST: %s" % ("PASS" if _bad == 0 else "FAIL %d" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

func _rotation() -> void:
	var had := {}
	var twice := 0
	var before := {}
	for n in 40:
		var now := {}
		for p in SchoolFront.parts_for(n):
			for part in ["lead", "partner"]:
				now[p[part]] = p["scene"] + part
				if n < 10:
					had[p[part] + p["scene"] + part] = true
		_ok("visit %d has ten different pupils" % n, now.size() == 10) if n < 3 else null
		for who in now:
			twice += int(before.get(who, "") == now[who])
		before = now
	_ok("ten visits give every pupil every part once", had.size() == 100)
	_ok("nobody has the same part twice running", twice == 0)

func _words() -> void:
	var drafts := true
	var short := true
	for s in SchoolFront.SCENES:
		for part in ["lead", "partner"]:
			for l in TitleLines.all()["windows"][s][part]:
				drafts = drafts and l["ko_status"] == "draft" and l["ko"] != ""
				short = short and str(l["en"]).length() <= 34
	_ok("every line has a Korean draft, marked as one", drafts)
	_ok("every line is short", short)

func _left_off() -> void:
	_ok("someone new sees nothing", TitleLines.left_off() == "")
	GameState.attempts = {"lecture:lecture_fractions": 2}
	_ok("one lesson started", TitleLines.left_off() == "You started: Intro to Fractions")
	GameState.leaderboard_records = [{"scenario_id": "lecture_fractions", "score": 90, "unix": 10.0}, {"scenario_id": "discussion_fractions", "score": 40, "unix": 20.0}]
	GameState.badges = ["echo"]
	_ok("the latest lesson, not the best one", TitleLines.left_off() == "Last lesson: Fraction Talk  ·  1 badge")

func _windows() -> void:
	var page := await _open()
	var note: Label = page.find_child("LeftOff", true, false)
	_ok("a returning player sees the note", note.is_visible_in_tree() and note.text != "")
	var save := FileAccess.get_file_as_string(GameState.SAVE_PATH)
	var front: Control = page._front
	Telemetry._buffer.clear()
	var said := {}
	for w in front.windows:
		for i in 2:
			w["button"].pressed.emit()
			await get_tree().process_frame
			said[front.probe()["said"]] = true
	_ok("each window answers twice, with ten different lines", said.size() == 10 and not said.has(""))
	_ok("no record is made for a window", _events().is_empty())
	_ok("the game save is untouched", FileAccess.get_file_as_string(GameState.SAVE_PATH) == save)
	await _wait(6.0)                         # what the clicks started is over
	var most := 0
	for i in 120:
		await _wait(0.1)
		most = maxi(most, front.windows.filter(func(w): return w["t"] >= 0.0).size())
	_ok("left alone, something happens but never everywhere at once (at most %d of 5)" % most, most >= 1 and most <= 3)

func _walk_in() -> void:
	var page := await _open()
	Telemetry._buffer.clear()
	var t := Time.get_ticks_msec()
	page._front.home.pressed.emit()
	_ok("Play is answered in the same frame", page._front.entering())
	page._front.home.pressed.emit()          # pressing twice does no harm
	while not SceneRouter._current_path.ends_with("Hub.tscn") and Time.get_ticks_msec() - t < 5000:
		await get_tree().process_frame
	var took := Time.get_ticks_msec() - t
	_ok("Play is recorded once, as before", _events() == ["ui_button_pressed"] and Telemetry._buffer[0]["text"] == "Play" and Telemetry._buffer[0]["scene"].ends_with("Hub.tscn"))
	_ok("the walk takes %d ms" % took, took > 500 and took < 1500)
	page = await _open()
	page._front.home.pressed.emit()
	await _wait(0.15)
	_key(KEY_A)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("any key skips it", SceneRouter._current_path.ends_with("Hub.tscn"))
	_key(KEY_A, false)
	GameState.settings["reduced_motion"] = true
	page = await _open()
	_ok("reduced motion: every window shows its moment, still", not page._front._moving and page._front.windows.any(func(w): return w["bird"].visible))
	page._front.home.pressed.emit()
	_ok("reduced motion: Play goes straight in", SceneRouter._current_path.ends_with("Hub.tscn"))
	GameState.settings["reduced_motion"] = false

func _sizes() -> void:
	for big in [false, true]:
		GameState.settings["large_text"] = big
		for lang in ["en", "ko"]:
			GameState.settings["language"] = lang
			GameState.settings["language_chosen"] = true
			GameState.apply_language()
			var page := await _open()
			var small := []
			var over := []
			for b in page.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and minf(b.size.x, b.size.y) * PHONE < 44.0:
					small.append(b.name)
			for w in page._front.windows:
				w["button"].pressed.emit()
				await get_tree().process_frame
				var box: Panel = page._front._bubble.get_child(1)
				var l: Label = page._front._bubble.get_node("Words")
				if l.position.x + l.get_minimum_size().x > box.size.x - 8.0 or box.get_global_rect().end.x > page.size.x:
					over.append(l.text)
			_ok("%s%s: every button is 44 px on a phone %s" % [lang, " large" if big else "", small], small.is_empty())
			_ok("%s%s: words stay inside their bubble %s" % [lang, " large" if big else "", over], over.is_empty())
			page.find_child("RealClassroom", true, false).get_parent().get_child(2).pressed.emit()      # open the sign-in form
			page._set_status("Enter your class code, name, and passcode.", true)
			await _wait(0.1)
			_ok("%s%s: the sign-in message is on the board" % [lang, " large" if big else ""], page._class_box.visible and page._status.get_global_rect().end.y < page._board.get_global_rect().end.y - 6.0)
			_ok("%s%s: the board fits the page" % [lang, " large" if big else ""], page._board.get_rect().end.y <= page.size.y)
	GameState.settings["large_text"] = false
