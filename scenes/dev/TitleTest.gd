extends Node
## Headless checks for the first page: who does what rotates, windows answer without a new kind of
## record, Play walks in and can be skipped, a returning player sees only what is saved, the logo
## never holds anything up, and every word keeps inside its plate in both languages and sizes.
##   godot --headless --path . --scene res://scenes/dev/TitleTest.tscn
const SchoolFront = preload("res://scenes/ui/SchoolFront.gd")
const TitleLines = preload("res://scripts/TitleLines.gd")
const Edition = preload("res://scripts/Edition.gd")
const RealClassLog = preload("res://scripts/realclass/RealClassLog.gd")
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
	await _bird()
	await _logo()
	await _walk_in()
	await _sizes()
	await _two_games()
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
	GameState.last_lesson = "reading_main_idea"
	_ok("a lesson that was not cleared still counts as the last one", TitleLines.left_off().begins_with("Last lesson: ") and not TitleLines.left_off().contains("Fraction Talk"))
	GameState.last_lesson = ""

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

## The bird, in each window, from the first flap to the last: never over a pupil's face.
func _bird() -> void:
	var page := await _open()
	var front: Control = page._front
	front.set_process(false)
	var w: Dictionary = front.windows.filter(func(v): return v["scene"] == "gaze")[0]
	var over := []
	for at in SchoolFront.HOLES.size():
		for left in [true, false]:
			w["hole"] = SchoolFront.HOLES[at]
			w["left"] = left
			for i in 129:
				w["t"] = i * 0.05
				front._pose(w)
				if not w["bird"].visible:
					continue
				var bird := Rect2(w["bird"].position + Vector2(1, 1), Vector2(14, 14))
				for hole in SchoolFront.HOLES:
					for side in [-16.0, 16.0]:
						var face := Rect2(hole.position.x + hole.size.x * 0.5 + side - 9.0, hole.position.y, 18, hole.size.y - SchoolFront.DESK - 4.0)
						if face.intersects(bird):
							over.append([at, left, w["t"]])
	_ok("the bird never crosses a face %s" % [over.slice(0, 4)], over.is_empty())

func _logo() -> void:
	SceneRouter.change_scene(LOGIN)
	await get_tree().process_frame
	var page: Control = SceneRouter._current
	_ok("the logo arrives while the page is ready", not page._logo.still() and page._front.home.has_focus())
	page._front.home.pressed.emit()
	_ok("Play answers during the entrance", page._front.entering())
	page._front.skip()
	page = await _open()
	await _wait(0.9)
	var die: Sprite2D = page._logo._die
	_ok("the die is at rest after about a second", page._logo.still() and die.region_rect.position.x == 0.0)
	page._logo._next = 0.0
	await _wait(0.3)
	_ok("later it turns over once", not page._logo.still())
	await _wait(0.8)
	_ok("and lies still again for at least 8 s", page._logo.still() and page._logo._next > 7.0)
	GameState.settings["reduced_motion"] = true
	page = await _open()
	var at: Vector2 = page._logo._die.position
	page._logo._next = 0.0
	await _wait(0.5)
	_ok("reduced motion: the logo simply stands there", page._logo.still() and page._logo._die.position == at and not page._logo.is_processing())
	GameState.settings["reduced_motion"] = false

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
	_ok("Play is recorded once, as before %s" % [_events()], _events() == ["ui_button_pressed"] and Telemetry._buffer[0]["text"] == "Play" and Telemetry._buffer[0]["scene"].ends_with("Hub.tscn"))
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
			var name := "%s%s" % [lang, " large" if big else ""]
			var play: Button = page._front.home
			var form: Button = page.find_child("ClassSignIn", true, false)
			var real: Button = page.find_child("RealClassroom", true, false)
			_ok("%s: one left edge, Play first" % name, absf(form.position.x - real.position.x) < 1.0 and absf(play.position.x - real.position.x) <= 2.0 and play.size.x >= form.size.x and form.size.x == real.size.x)
			_ok("%s: the menu stays on the page" % name, real.get_global_rect().end.y <= page.size.y)
			_ok("%s: menu words stay on their plates %s" % [name, _spill(page)], _spill(page).is_empty())
			Telemetry._buffer.clear()
			form.pressed.emit()
			_ok("%s: the card opens, ready to type" % name, page._class_box.visible and page._class_in.has_focus())
			page._btn.pressed.emit()          # nothing filled in: a message, and no sign-in
			await _wait(0.1)
			var card: Rect2 = page._class_box.get_global_rect()
			var s: Label = page._status
			_ok("%s: the card is on the page" % name, Rect2(Vector2.ZERO, page.size).encloses(card) and s.text != "")
			_ok("%s: the message fits above the button (%.0f tall)" % [name, s.get_minimum_size().y], s.get_minimum_size().y <= 27 * 2 and s.get_global_rect().end.y <= page._btn.get_global_rect().position.y + 6.0)
			_ok("%s: card words stay in place %s" % [name, _spill(page._class_box)], _spill(page._class_box).is_empty())
			var cut := []
			small.clear()
			for e in page._class_box.find_children("*", "LineEdit", true, false):
				if e.get_theme_font("font").get_string_size(e.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.get_theme_font_size("font_size")).x > e.size.x - 12.0:
					cut.append(e.placeholder_text)
				if e.size.y * PHONE < 44.0:
					small.append(e.placeholder_text)
			for b in page._class_box.find_children("*", "Button", true, false):
				if minf(b.size.x, b.size.y) * PHONE < 44.0:
					small.append(b.name)
			_ok("%s: hints are whole and fields 44 px %s %s" % [name, cut, small], cut.is_empty() and small.is_empty())
			_key(KEY_ESCAPE)
			await get_tree().process_frame
			await get_tree().process_frame
			_key(KEY_ESCAPE, false)
			_ok("%s: Esc closes the card" % name, not page._class_box.visible)
			form.pressed.emit()
			page.find_child("CloseCard", true, false).pressed.emit()
			page.find_child("Sound", true, false).pressed.emit()
			page.find_child("Sound", true, false).pressed.emit()
			await get_tree().process_frame
			var logged := Telemetry._buffer.filter(func(d): return d["event"] == "ui_button_pressed").map(func(d): return str(d["text"]))
			_ok("%s: only the two sign-in buttons are in the log %s" % [name, logged], logged == ["Sign in with your class", "Sign in / Join", "Sign in with your class"])
			_ok("%s: the card closes and Play has the keys" % name, not page._class_box.visible and play.has_focus())
	GameState.settings["large_text"] = false

## Someone who played before the new edition: their progress is shown, and both games can be had.
func _two_games() -> void:
	GameState.settings["language"] = "en"
	GameState.apply_language()
	GameState.save_game()
	var old := FileAccess.get_file_as_string(GameState.SAVE_PATH)
	DirAccess.remove_absolute(Edition.SAVE_PATH)
	_ok("the usual edition keeps its diary", RealClassLog.here() == RealClassLog.PATH)
	Edition.force(true)
	_ok("the new edition has a diary of its own", RealClassLog.here() == RealClassLog.NEW_PATH and RealClassLog.NEW_PATH != RealClassLog.PATH)
	GameState.start_over()
	GameState.load_game()
	Telemetry.start_new_session()
	for big in [false, true]:
		GameState.settings["large_text"] = big
		for lang in ["en", "ko"]:
			GameState.settings["language"] = lang
			GameState.apply_language()
			var p := await _open()
			p._front.home.pressed.emit()
			await _wait(0.1)
			_ok("%s%s: both games are offered, words in place %s" % [lang, " large" if big else "", _spill(p._which_box)], p._which_box.visible and not p._front.entering() and _spill(p._which_box).is_empty() and Rect2(Vector2.ZERO, p.size).encloses(p._which_box.get_global_rect()))
	GameState.settings["large_text"] = false
	GameState.settings["language"] = "en"
	GameState.apply_language()
	var page := await _open()
	var note: Label = page.find_child("LeftOff", true, false)
	_ok("the earlier game's progress is on Play", note != null and note.text == "Last lesson: Fraction Talk  ·  1 badge")
	page._front.home.pressed.emit()
	_key(KEY_ESCAPE)
	await _wait(0.1)
	_key(KEY_ESCAPE, false)
	_ok("Esc goes back to the page", not page._which_box.visible and page._front.home.has_focus())
	page._front.home.pressed.emit()
	(page._which_box.get_node("New") as Button).pressed.emit()
	await _wait(1.6)
	_ok("new edition: fresh, labelled", SceneRouter._current_path.ends_with("Hub.tscn") and Edition.on() and GameState.badges.is_empty() and Telemetry.session_id.begins_with("new-1"))
	page = await _open()
	page._front.home.pressed.emit()
	Telemetry._buffer.clear()
	(page._which_box.get_node("Old") as Button).pressed.emit()
	await _wait(1.6)
	_ok("earlier game: its progress, no label", SceneRouter._current_path.ends_with("Hub.tscn") and not Edition.on() and GameState.badges == ["echo"] and not Telemetry.session_id.begins_with("new-1") and _events().count("ui_button_pressed") == 1 and not Telemetry._buffer[-1].has("edition"))
	var before := GameState.badges.duplicate()
	(SceneRouter._current.get_node("FirstPage") as Button).pressed.emit()
	await _wait(0.6)
	page = SceneRouter._current
	_ok("the hallway leads back to the first page, nothing lost", SceneRouter._current_path.ends_with("Login.tscn") and GameState.badges == before and page._which_box == null)
	page._front.home.pressed.emit()
	(page._which_box.get_node("New") as Button).pressed.emit()
	await _wait(1.6)
	_ok("and back to the new edition", Edition.on() and Telemetry.session_id.begins_with("new-1"))
	_ok("the earlier save is byte for byte the same", FileAccess.get_file_as_string(GameState.SAVE_PATH) == old)
	Auth.token = "t"
	SceneRouter.change_scene("res://scenes/ui/Hub.tscn")
	await _wait(0.2)
	_ok("signed in with a class: no such button", not SceneRouter._current.has_node("FirstPage"))
	Auth.token = ""
	Auth.login_failed.emit("no")
	Edition.leave()
	page = await _open()
	Auth.login_failed.emit("Sign-in didn't work.")
	_ok("a refused sign-in does not end the new edition", Edition.on())
	Edition.force(false)
	page = await _open()
	page._front.home.pressed.emit()
	_ok("the usual edition never asks", page._which_box == null and page._front.entering())

## Labels that run past the button or card they belong to.
func _spill(root: Node) -> Array:
	var out := []
	for l in root.find_children("*", "Label", true, false):
		var p := l.get_parent() as Control
		if not l.is_visible_in_tree() or p == null or not (p is Button or p.get_parent() == root):
			continue
		var font: Font = l.get_theme_font("font")
		var w := 0.0
		for line in l.text.split("\n"):
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			w = l.size.x
		var room: float = p.size.x - l.position.x if p is Button else l.size.x + 1.0
		if w > room or (p is Button and l.position.y + l.get_minimum_size().y > p.size.y + 4.0):
			out.append(l.text)
	return out
