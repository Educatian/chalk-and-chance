extends RefCounted
## The new edition: one switch for everything that changes the task (its rules, help, scoring, clock).
## Off means the game plays and logs exactly as without this file.
##
## Who gets it: PLAIN_VISIT_IS_NEW below decides for a web page opened without a class. ?edition=new and
## ?edition=usual ask for one or the other. It never comes on with a class link, and a class sign-in
## turns it off (see leave). Away from the web (tests, the editor) it is on only with `-- --edition=new`.
##
## While on: its own save file (the usual save is only read once, for language and comfort settings),
## `edition` on every event, AI request, leaderboard row and save, and a session id that starts with
## the edition's name, so a log that keeps nothing but the session can still be told apart.
const ID := "new-1"
## THE setting: true gives a plain visit the new edition, false the usual one. Nothing else to change.
const PLAIN_VISIT_IS_NEW := true
const SAVE_PATH := "user://save_new_edition.json"
## A period has to hold the talks as well now that the clock runs during them.
const PERIOD_SCALE := 3.0
const INTERRUPT_SCALE := 1.8

static var _state := -1                  # -1 not asked yet, 0 off, 1 on
static var _offered := false             # this page was opened as the new edition

static func on() -> bool:
	if _state < 0:
		_offered = _asked_for()
		_state = 1 if _offered else 0
	return _state == 1 and not Auth.signed_in()

static func _asked_for() -> bool:
	if "--edition=new" in OS.get_cmdline_user_args():
		return true
	if not OS.has_feature("web") or not ClassDB.class_exists("JavaScriptBridge"):
		return false
	return link_asks(str(JavaScriptBridge.eval("window.location.search", true)), str(JavaScriptBridge.eval("window.location.hash", true)), PLAIN_VISIT_IS_NEW)

## Which edition a link opens: never the new one with a class of any kind, else what it asks for, else `plain`.
static func link_asks(search: String, hash_part: String, plain := false) -> bool:
	var asks := plain
	for part in (search.trim_prefix("?") + "&" + hash_part.trim_prefix("#")).split("&", false):
		var key := part.get_slice("=", 0).uri_decode().strip_edges().to_lower()
		if key in ["class_code", "cat531", "cat100"]:
			return false
		if key == "edition":
			asks = part.get_slice("=", 1).uri_decode().strip_edges().to_lower() == "new"
	return asks

## Tests and picture runs only.
static func force(state: bool) -> void:
	_state = 1 if state else 0
	_offered = state

## A class sign-in always plays the usual edition, from the moment it is sent: "Play" still works while
## the answer is on its way, so waiting for the answer would let a new-edition talk run into the class. What was played before it goes out under its own
## label first; then the usual save is read back in. Does nothing when the edition is off.
static func leave() -> void:
	if not on():
		_state = 0
		return
	_switch(false)

## Back into it, on the first page only: after a refused sign-in, or when the player picks it there.
static func enter() -> void:
	if _offered and not on() and not Auth.signed_in():
		_switch(true)

static func offered() -> bool:
	on()
	return _offered and not Auth.signed_in()

static func _switch(to_new: bool) -> void:
	if on():                          # the usual save is not written just because the player looks in
		GameState.save_game()
	Telemetry.flush_sync()
	_state = 1 if to_new else 0
	Telemetry.start_new_session()
	Game.clear_lesson()
	Game.retry_focus = {}
	Competency.reset_estimates()
	GameState.start_over()
	GameState.load_game()
	GameState.apply_language()
	load("res://scripts/UiText.gd").apply_text_scale()
	Music.apply_settings()
	load("res://scenes/ui/BadgeMoment.gd").forget()
	Auth.get_tree().call_group("edition_sign", "queue_free")

static func session_id(plain: String) -> String:
	return ("%s-%s" % [ID, plain]) if on() else plain

## What the usual save holds, read and never written; {} when nothing has been played there.
static func earlier_game() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH)) if FileAccess.file_exists(GameState.SAVE_PATH) else null
	if d is Dictionary:
		for k in ["attempts", "badges", "leaderboard_records"]:
			if d.get(k) is Dictionary and not d[k].is_empty() or d.get(k) is Array and not d[k].is_empty():
				return d
	return {}

static func save_path(usual: String) -> String:
	return SAVE_PATH if on() else usual

## In the new edition a D is a finished try, not a cleared mission: no CLEARED, no badge.
static func clears(rank: String) -> bool:
	return not on() or rank != "D"

static func period(seconds: float) -> float:
	return seconds * PERIOD_SCALE if on() else seconds

## A small sign in the hallway for players who have both games on this device, so they need not wonder
## which one this is.
static func add_sign(parent: Control, at: Vector2, text: String) -> void:
	if not on() or earlier_game().is_empty():
		return
	var l := Label.new()
	l.name = "EditionSign"
	l.add_to_group("edition_sign")
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", load("res://scripts/UiText.gd").fs(12))
	l.add_theme_color_override("font_color", Color("221a2c"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("ffd34e")
	box.border_color = Color("221a2c")
	box.set_border_width_all(2)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", box)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.reset_size()
	l.position.x = maxf(4.0, minf(at.x, parent.get_viewport_rect().size.x - l.size.x - 8.0))
