extends Control
## The first page: the big logo, Play, and two quieter ways in. Class sign-in is a card that opens
## over the school; course links (?class_code=) open with it and have no Play.
## Parts and art: TitleKit.gd, TitleLogo.gd. The scenery behind: SchoolFront.gd.
const Edition = preload("res://scripts/Edition.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const Kit = preload("res://scenes/ui/TitleKit.gd")
const SchoolFront = preload("res://scenes/ui/SchoolFront.gd")
const TitleLines = preload("res://scripts/TitleLines.gd")
const TitleLogo = preload("res://scenes/ui/TitleLogo.gd")
const T := Kit.T
const CARD_W := 246.0

var _class_in: LineEdit
var _name_in: LineEdit
var _pw_in: LineEdit
var _status: Label
var _btn: Button
var _class_box: Control                   # the sign-in card
var _which_box: Control                   # new edition or earlier game: only for players who have one
var _logo: Control
var _front: Control

const COURSE_CODES := {
	"UA-CAT531-SUMMER26": "CAT531",
	"UA-CAT100-SUMMER26": "CAT100",
}

func _ready() -> void:
	var course_code := _web_course_code()
	var course_label: String = str(COURSE_CODES.get(course_code, ""))
	var large := bool(GameState.get_setting("large_text", false))
	var vp := get_viewport_rect().size
	_front = SchoolFront.new()
	add_child(_front)
	_front.build()

	# Everything hangs on one left edge, in the open lawn beside the school.
	var side := floorf((vp.x - 960.0) * 0.5)
	var x := maxf(8.0, floorf(((side + 446.0) / T - 212.0) * 0.5))
	var foot := vp.y / T - 270.0          # taller windows: the menu keeps to the top with the school
	if course_label == "":
		_leaves(x, foot)
	_logo = TitleLogo.new()
	_logo.position = Vector2(x - 5.0, 1.0) * T
	add_child(_logo)
	var tagline := tr("Practice the moments you can't plan.")
	var line := Kit.words(self, tagline, x, 106.0 if large else 109.0, 208.0, large, Kit.INK, true)
	line.name = "Tagline"
	line.add_theme_color_override("font_outline_color", Kit.CREAM)      # sky, hills or rain behind it
	line.add_theme_constant_override("outline_size", 8)
	var y := 132.0 if large else 126.0
	if course_label == "":
		_menu(x, y, large)
	_corner(vp)
	_card(course_code, course_label, large)

	Auth.login_ok.connect(_go_hub)
	Auth.login_failed.connect(func(m):
		Edition.enter()                   # sending the form left the new edition; it was refused, so Play is as before
		_set_status(m, true)
		if _btn != null:
			_btn.disabled = false)
	if course_label != "":
		_set_status("Enter your name and the course passcode.", false)
		_name_in.grab_focus()
	else:
		_front.home.grab_focus()

## Dark leaves close by: quiet ground for the two smaller plates.
func _leaves(x: float, foot: float) -> void:
	var y := 170.0
	Kit.pic(self, "leaves", x - 10.0, y)
	if x > 9.0:                           # wide windows: the bush runs off to the left
		Kit.pic(self, "leaves", x - 10.0 - 186.0, y, Rect2(0, 0, 186, 120)).flip_h = true
	if foot > 20.0:
		var more := ColorRect.new()
		more.color = Color("1b3f35")
		more.position = Vector2(0, (y + 119.0) * T)
		more.size = Vector2((x + 240.0) * T, foot * T)
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(more)

func _menu(x: float, y: float, large: bool) -> void:
	var fits := func(s: String) -> bool: return Kit.width(s, false) <= 198.0
	var note := TitleLines.left_off({}, fits)     # someone coming back sees where they were
	var earlier := Edition.earlier_game() if Edition.offered() else {}
	if note == "" and not earlier.is_empty():
		note = TitleLines.left_off(earlier, fits)
	var ko := TranslationServer.get_locale().begins_with("ko")
	var play := Kit.key(self, ("play_note" if note != "" else "play") + ("_ko" if ko else "_en"), x - 3.0, y, "Play", 0.0, 4.0, false)      # logged on arrival, below: the record reads as it always has
	play.pressed.connect(func():
		_close(_class_box)
		if earlier.is_empty():
			_walk_in(play)
		else:
			_which(play, earlier, large))
	_front.home = play
	if note != "":
		var big := large and Kit.width(note, true) <= 198.0
		var l := Kit.words(play, note, 7.0, 32.5 if big else 34.0, 198.0, big)
		l.name = "LeftOff"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.size.x = 198.0 * T

	var wide := "_large" if large else ""
	y += 56.0 if large else 61.0
	var open_form := Kit.key(self, "side" + wide, x - 2.0, y, "Sign in with your class", 0.0, 1.0)
	open_form.name = "ClassSignIn"
	Kit.icon(open_form, Kit.Icon.CLASS, 9, 10)
	Kit.words(open_form, tr("Sign in with your class"), 25, 8.5, 176, true)
	open_form.pressed.connect(func():
		_close(_which_box)
		_class_box.visible = not _class_box.visible
		_front.quiet(_class_box.visible)
		if _class_box.visible:
			_class_in.grab_focus())

	# A separate mode with its own page and its own diary; the lessons and their records are not part of it.
	var real := Kit.key(self, "side_about" + wide, x - 2.0, y + (32.0 if large else 33.0), TitleLines.menu("real"), 0.0, 1.0, false)
	real.name = "RealClassroom"
	real.accessibility_name = TitleLines.menu("real") + ". " + TitleLines.menu("real_line")
	Kit.icon(real, Kit.Icon.DOOR, 9, 7)
	Kit.words(real, TitleLines.menu("real"), 25, 4.0 if large else 5.0, 176, true)
	Kit.words(real, TitleLines.menu("real_about"), 25, 17.0 if large else 18.5, 178, large, Color("dfe3cd"))
	real.pressed.connect(func(): SceneRouter.change_scene("res://scenes/realclass/RealClass.tscn", {"from": "res://scenes/ui/Login.tscn"}))
	for b in [play, open_form, real]:     # one thing is chosen at a time, by mouse or by keys
		b.mouse_entered.connect(func(): if not _class_box.visible and (_which_box == null or not _which_box.visible): b.grab_focus())

func _walk_in(play: Button) -> void:
	_front.enter(func():
		_go_hub()
		Telemetry.log_ui_button(play))

## Two games on this device: the player says which. Neither save is changed by looking or choosing.
func _which(play: Button, earlier: Dictionary, large: bool) -> void:
	if _which_box != null:
		_which_box.show()
		_front.quiet(true)
		(_which_box.get_node("New") as Button).grab_focus()
		return
	_which_box = _open_card(TitleLines.which("title"), 158.0, 56.0, play)
	var now := ""
	if Edition.on():
		now = TitleLines.left_off()
	var y := 35.0
	for k in ["new", "old"]:
		var line := now if k == "new" and now != "" else TitleLines.which("new_about") if k == "new" else TitleLines.left_off(earlier)
		var b := Kit.key(_which_box, "go" if k == "new" else "go_slate", 7, y, TitleLines.which(k), 0.0, 3.0, false)
		b.name = k.capitalize()
		b.accessibility_name = TitleLines.which(k) + ". " + line
		Kit.words(b, TitleLines.which(k), 3, 11.5, 226, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l := Kit.words(_which_box, line, 11, y + 39.0, 224, large and Kit.width(line, true) <= 222.0, Kit.INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.size.x = 224.0 * T
		b.pressed.connect(func():
			_close(_which_box)
			var here := {}                # what was set on this page stays as it is on screen
			for s in ["language", "language_chosen", "audio_enabled"]:
				here[s] = GameState.get_setting(s, null)
			if k == "new":
				Edition.enter()
			else:
				Edition.leave()
			for s in here:
				if here[s] != null:
					GameState.settings[s] = here[s]
			GameState.apply_language()
			_walk_in(play))
		y += 58.0
	_front.quiet(true)
	(_which_box.get_node("New") as Button).grab_focus()

## Sound and language, two small keys of one kind.
func _corner(vp: Vector2) -> void:
	var x := vp.x / T - 67.0
	var on := func() -> bool: return bool(GameState.get_setting("audio_enabled", true))
	var sound: Button = Kit.key(self, "key", x, 4, "Sound effects", 0.0, 3.0, false)
	sound.name = "Sound"
	var ic := Kit.icon(sound, Kit.Icon.SOUND, 9, 9)
	var show := func(): ic.region_rect.position.x = 12.0 * (Kit.Icon.SOUND if on.call() else Kit.Icon.MUTE)
	show.call()
	sound.pressed.connect(func():
		GameState.set_setting("audio_enabled", not on.call())
		show.call())
	# Named in the language it switches to.
	var lang := Kit.key(self, "key", x + 33.0, 4, "English" if str(GameState.get_setting("language", "en")) == "ko" else "한국어")
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lang.accessibility_name = lang.text
	lang.tooltip_text = lang.text
	lang.name = "Language"
	Kit.icon(lang, Kit.Icon.LANGUAGE, 9, 9)
	lang.pressed.connect(func():
		SchoolFront.same_visit = true
		GameState.set_language("en" if str(GameState.get_setting("language", "en")) == "ko" else "ko")
		SceneRouter.change_scene("res://scenes/ui/Login.tscn"))

## A card from the class register, laid over the school when a player asks for it. A course link
## opens with it: there it is the only thing to do.
func _card(course_code: String, course_label: String, large: bool) -> void:
	var is_course := course_label != ""
	var row := 44.0 if large else 37.0     # large text: each name stands above its line
	var h := (31.0 if large else 35.0) + (2 if is_course else 3) * row + (65.0 if large else 68.0)
	_class_box = _open_card((tr("%s sign in") % course_label) if is_course else tr("Sign in with your class"), h, 41.0 if large else 44.0, null if is_course else _front.home)
	_class_box.name = "ClassCard"
	_class_box.visible = is_course
	_front.quiet(is_course)
	var top := 30.0 if large else 33.0
	_class_in = _field("Class code", "e.g. UA-CAT531-SUMMER26", false, top, large)
	if is_course:
		_class_in.text = course_code
		(_class_in.get_parent() as Control).visible = false
	else:
		top += row
	_name_in = _field("Your name", "First Last", false, top, large)
	_pw_in = _field("Course passcode", "enter course passcode", true, top + row, large)
	_pw_in.text_submitted.connect(func(_t): _on_sign_in())
	top += row * 2.0 - 1.0
	_status = Kit.words(_class_box, "", 11, top, 224, large, Kit.INK, true)
	_status.name = "Status"
	_status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.size = Vector2(224, 24) * T
	if large:
		top += 2.0
	_btn = Kit.key(_class_box, "go", 7, top + 24.0, ("Sign in to %s" % course_label) if is_course else "Sign in / Join", 0.0, 3.0)
	var l := Kit.words(_btn, tr("Sign in to %s") % course_label if is_course else tr("Sign in / Join"), 3, 11.5, 226, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn.pressed.connect(_on_sign_in)

## An empty card with its heading; `back`: where the keys go when it is closed (null: it cannot be).
func _open_card(title: String, h: float, y: float, back: Control) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.position = Vector2(_front.middle() / T - CARD_W * 0.5, y).floor() * T
	box.size = Vector2(CARD_W, h) * T
	add_child(box)
	_sheet(box, "card", Rect2(0, 0, CARD_W, h), Rect2(0, 0, 48, 64), [8, 28, 8, 12])
	Kit.words(box, title, 11, 7, 190, true)
	if back != null:
		var close: Button = Kit.key(box, "key", CARD_W - 34.0, -3.0, "Close", 0.0, 3.0, false)
		close.name = "CloseCard"
		Kit.icon(close, Kit.Icon.CLOSE, 9, 9)
		close.pressed.connect(func():
			_close(box)
			back.grab_focus())
	return box

func _close(box: Control) -> void:
	if box != null:
		box.hide()
	_front.quiet(false)

func _sheet(parent: Node, file: String, r: Rect2, region: Rect2, edge: Array) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = Kit.Art.tex(Kit.DIR + file + ".png")
	n.region_rect = region
	n.patch_margin_left = edge[0]
	n.patch_margin_top = edge[1]
	n.patch_margin_right = edge[2]
	n.patch_margin_bottom = edge[3]
	n.scale = Vector2(T, T)
	n.position = r.position * T
	n.size = r.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Crisp.on(n)
	parent.add_child(n)
	return n

## A name and a line to write on.
func _field(label: String, placeholder: String, secret: bool, y: float, large: bool) -> LineEdit:
	var w := 224.0
	var name_w := 0.0 if large else 88.0
	var line_y := 12.0 if large else 0.0
	var cell := Control.new()
	cell.position = Vector2(11, y) * T
	cell.size = Vector2(w, line_y + 33) * T
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_class_box.add_child(cell)
	Kit.words(cell, tr(label), 0, -1.0 if large else 10.0, name_w, large, Kit.INK)
	var paper := _sheet(cell, "field", Rect2(name_w, line_y, w - name_w, 33.0 - line_y / 12.0), Rect2(0, 0, 24, 24), [4, 4, 4, 4])
	var e := LineEdit.new()
	e.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	e.placeholder_text = " " + tr(placeholder)      # room for the cursor
	e.secret = secret
	e.accessibility_name = tr(label)
	e.add_theme_color_override("font_color", Kit.INK)
	e.add_theme_color_override("font_placeholder_color", Color("776b63"))
	e.add_theme_color_override("caret_color", Color("c23a31"))
	e.add_theme_constant_override("caret_width", 2)
	for st in ["normal", "focus", "read_only"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 8
		sb.content_margin_right = 4
		e.add_theme_stylebox_override(st, sb)
	var face := func(text: String):       # the hint is long: it keeps the small letters
		var big := large and text != ""
		e.add_theme_font_override("font", load(Kit.BIG if big else Kit.SMALL))
		e.add_theme_font_size_override("font_size", 24 if big else 20)
	face.call("")
	e.text_changed.connect(face)
	cell.add_child(e)
	e.position = Vector2(name_w, line_y) * T
	e.size = Vector2(w - name_w, 33) * T
	e.focus_entered.connect(func(): paper.region_rect.position.x = 24)
	e.focus_exited.connect(func(): paper.region_rect.position.x = 0)
	return e

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	if _front != null and _front.entering():      # any press skips the walk in
		get_viewport().set_input_as_handled()
		_front.skip()
	elif event.is_action_pressed("ui_cancel"):
		for box in [_class_box, _which_box]:
			if box != null and box.visible and box.has_node("CloseCard"):
				get_viewport().set_input_as_handled()
				(box.get_node("CloseCard") as Button).pressed.emit()

func _web_course_code() -> String:
	if not OS.has_feature("web") or not ClassDB.class_exists("JavaScriptBridge"):
		return ""
	var raw := str(JavaScriptBridge.eval("(() => { const q = new URLSearchParams(window.location.search); const h = new URLSearchParams(window.location.hash.slice(1)); const flag = (k) => q.get(k) === '1' || h.get(k) === '1'; return q.get('class_code') || h.get('class_code') || (flag('cat531') ? 'UA-CAT531-SUMMER26' : '') || (flag('cat100') ? 'UA-CAT100-SUMMER26' : ''); })()", true)).strip_edges()
	var code := raw.to_upper()
	if COURSE_CODES.has(code):
		return code
	return ""

func _on_sign_in() -> void:
	if not Auth.configured():
		_go_hub()
		return
	if _class_in.text.strip_edges() == "" or _name_in.text.strip_edges() == "" or _pw_in.text == "":
		if COURSE_CODES.has(_class_in.text.strip_edges()):
			_set_status("Enter your name and course passcode.", true)
		else:
			_set_status("Enter your class code, name, and passcode.", true)
		return
	_btn.disabled = true
	_set_status("Signing in...", false)
	Auth.login(_class_in.text, _name_in.text, _pw_in.text)

func _set_status(msg: String, err: bool) -> void:
	if _status != null:
		_status.text = msg
		_status.add_theme_color_override("font_color", Color("a8332f") if err else Color("2c5f47"))

func _go_hub() -> void:
	SceneRouter.change_scene("res://scenes/ui/Hub.tscn")

func probe() -> Dictionary:
	return _front.probe()
