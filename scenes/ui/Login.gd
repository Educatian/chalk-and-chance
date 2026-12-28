extends Control
const UiText = preload("res://scripts/UiText.gd")
const HubUi = preload("res://scenes/ui/HubUi.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const BrandLogo = preload("res://scripts/BrandLogo.gd")
const SchoolFront = preload("res://scenes/ui/SchoolFront.gd")
const TitleLines = preload("res://scripts/TitleLines.gd")
const Hands = preload("res://scripts/Hands.gd")
const TitleDrafts = preload("res://scenes/ui/TitleDrafts.gd")
const RealLines = preload("res://scripts/realclass/Lines.gd")
## Landing and learner sign-in. The demo path stays one click, while class sign-in remains
## available for saved course progress.

var _class_in: LineEdit
var _name_in: LineEdit
var _pw_in: LineEdit
var _status: Label
var _btn: Button
var _class_box: VBoxContainer
var _logo: Control
var _board: Panel
var _front: Control
var _draft: Control
var _tagline: Label
var _menu: VBoxContainer
const PRESS := 64.0      # 44 px on the smallest phones (375 px high)

const COURSE_CODES := {
	"UA-CAT531-SUMMER26": "CAT531",
	"UA-CAT100-SUMMER26": "CAT100",
}

func _ready() -> void:
	var course_code := _web_course_code()
	var is_course := COURSE_CODES.has(course_code)
	var course_label: String = str(COURSE_CODES.get(course_code, ""))
	var vp := get_viewport_rect().size
	var draft := TitleDrafts.asked()
	if draft != "":
		_draft = TitleDrafts.new()
		add_child(_draft)
		_draft.build(draft, self)
		return
	_front = SchoolFront.new()
	add_child(_front)
	_front.build()
	_add_language_switch(vp)

	# The school's own notice board stands on the lawn: logo, tagline, then the menu.
	var col_x := 38.0 if vp.x >= 760.0 else 28.0
	var col_w := minf(380.0, vp.x - col_x * 2.0)
	_board = UiKit.panel("board")
	_board.position = Vector2(col_x - 26.0, 18.0)
	_board.size = Vector2(col_w + 56.0, 290.0)
	for px in [70.0, col_w - 34.0]:
		var post := Polygon2D.new()
		post.polygon = PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(7, 700), Vector2(-7, 700)])
		post.color = Color("5b3524")
		post.position = Vector2(col_x - 24.0 + px, 60.0)
		add_child(post)
	add_child(_board)
	_logo = BrandLogo.new(3 if vp.x >= 760.0 else 2)
	_logo.position = Vector2(col_x - 2.0, 40.0)
	add_child(_logo)

	_tagline = Label.new()
	_tagline.text = tr("Practice the moments you can't plan.")
	_tagline.position = Vector2(col_x, 142.0)
	_tagline.add_theme_font_size_override("font_size", UiText.fs(18))
	_tagline.add_theme_color_override("font_color", Color("f2eedd"))
	add_child(_tagline)

	_menu = VBoxContainer.new()
	_menu.position = Vector2(col_x, 184.0)
	_menu.custom_minimum_size = Vector2(col_w, 0)
	_menu.add_theme_constant_override("separation", 6)      # the sign-in form and its message fit under it
	add_child(_menu)
	_menu.resized.connect(func(): _board.size.y = minf(_menu.position.y + _menu.size.y + 22.0, vp.y - 10.0) - _board.position.y)

	var demo := Hands.unlogged(Button.new())      # logged on arrival, below: the record reads as it always has
	demo.text = "Play"
	demo.visible = not is_course
	if OS.has_feature("web") and TTSClient.voice_gate_required and not TTSClient.voice_gate_unlocked:
		_add_voice_off_icon(vp)
	demo.custom_minimum_size = Vector2(col_w, PRESS)
	demo.add_theme_font_size_override("font_size", UiText.fs(18))
	_apply_button_style(demo, true)
	demo.pressed.connect(func(): _front.enter(func():
		_go_hub()
		Telemetry.log_ui_button(demo)))
	_front.home = demo if demo.visible else null
	_menu.add_child(demo)
	var left_off := Label.new()           # someone coming back sees where they were
	left_off.name = "LeftOff"
	left_off.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	left_off.text = TitleLines.left_off()
	left_off.visible = left_off.text != "" and not is_course
	left_off.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_off.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left_off.custom_minimum_size = Vector2(col_w, 0)
	left_off.add_theme_font_size_override("font_size", UiText.fs(14))
	left_off.add_theme_color_override("font_color", Color("ffdf8a"))
	_menu.add_child(left_off)

	var open_form := Button.new()
	open_form.text = "Sign in with your class"
	open_form.custom_minimum_size = Vector2(col_w, PRESS)
	open_form.visible = not is_course
	_chalk_item(open_form)
	_menu.add_child(open_form)

	# A separate mode with its own page and its own diary; the lessons and their records are not part of it.
	var real := Hands.unlogged(Button.new())
	real.name = "RealClassroom"
	real.text = RealLines.say("entry")
	real.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	real.custom_minimum_size = Vector2(col_w, PRESS)
	real.visible = not is_course
	_chalk_item(real)
	real.pressed.connect(func(): SceneRouter.change_scene("res://scenes/realclass/RealClass.tscn", {"from": "res://scenes/ui/Login.tscn"}))
	_menu.add_child(real)
	open_form.pressed.connect(func():      # the form needs the room
		real.visible = not real.visible
		left_off.visible = real.visible and left_off.text != "")

	# The class form folds away until asked for (course links open it straight away).
	_class_box = VBoxContainer.new()
	_class_box.add_theme_constant_override("separation", 6)
	_class_box.visible = is_course
	_menu.add_child(_class_box)
	open_form.pressed.connect(func():
		_class_box.visible = not _class_box.visible
		if _class_box.visible:
			(_class_in if _class_in.is_visible_in_tree() else _name_in).grab_focus())

	if is_course:
		var course_head := Label.new()
		course_head.text = "%s sign in" % course_label
		course_head.add_theme_font_size_override("font_size", UiText.fs(18))
		course_head.add_theme_color_override("font_color", Color("ffd34e"))
		_class_box.add_child(course_head)
	# Two by two, so the fields and the button keep a thumb's height without running off the board.
	var form := GridContainer.new()
	form.columns = 2
	form.add_theme_constant_override("h_separation", 10)
	form.add_theme_constant_override("v_separation", 4)
	_class_box.add_child(form)
	_class_in = _field(form, "Class code", "e.g. UA-CAT531-SUMMER26", false)
	_name_in = _field(form, "Your name", "First Last", false)
	_pw_in = _field(form, "Course passcode", "enter course passcode", true)
	if course_code != "":
		_class_in.text = course_code
	if is_course:
		(_class_in.get_parent() as Control).visible = false
	_pw_in.text_submitted.connect(func(_t): _on_sign_in())

	_btn = Button.new()
	_btn.text = "Sign in / Join"
	if is_course:
		_btn.text = "Sign in to %s" % course_label
	_btn.custom_minimum_size = Vector2(0, HubUi.TAP)
	_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	_apply_button_style(_btn, false)
	_btn.pressed.connect(_on_sign_in)
	form.add_child(_btn)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(col_w, 0)
	_status.add_theme_font_size_override("font_size", UiText.fs(12))
	_status.add_theme_color_override("font_color", Color(0.95, 0.6, 0.55))
	_status.visible = false      # no empty strip on the board
	_menu.add_child(_status)

	Auth.login_ok.connect(_go_hub)
	Auth.login_failed.connect(func(m): _set_status(m, true); if _btn != null: _btn.disabled = false)
	if is_course:
		_set_status("Enter your name and the course passcode.", false)

	# Intro: the ring fills, then the tagline and menu fade in. Any press skips it.
	_tagline.modulate.a = 0.0
	_menu.modulate.a = 0.0
	_logo.animate(func():
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_tagline, "modulate:a", 1.0, 0.25 if Juice.motion_ok() else 0.0)
		tw.tween_property(_menu, "modulate:a", 1.0, 0.25 if Juice.motion_ok() else 0.0)
		# Keyboard/gamepad players start on the main action; course builds start on the name field.
		if demo.visible:
			demo.grab_focus()
		else:
			_name_in.grab_focus())

## Voice is off in the public build: a small speaker-off icon in the corner says so.
func _add_voice_off_icon(vp: Vector2) -> void:
	var chip := UiKit.panel("plate")      # so a pale icon reads against the sky
	chip.size = Vector2(44, 44)
	chip.position = Vector2(vp.x - 162, 21)
	add_child(chip)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/brand/ui/voice_off.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.tooltip_text = "Voice is off"
	ic.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(ic)
	ic.size = Vector2(24, 24)
	ic.position = Vector2(vp.x - 152, 31)      # clear of the language button, level with its middle

## Language switch on the first screen, named in the language it switches to.
func _add_language_switch(vp: Vector2) -> void:
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = "English" if str(GameState.get_setting("language", "en")) == "ko" else "한국어"
	b.add_theme_font_size_override("font_size", UiText.fs(12))
	UiKit.style_board_button(b, UiText.fs(12))
	b.pressed.connect(func():
		SchoolFront.same_visit = true
		GameState.set_language("en" if str(GameState.get_setting("language", "en")) == "ko" else "ko")
		SceneRouter.change_scene("res://scenes/ui/Login.tscn"))
	add_child(b)
	b.size = Vector2(96, PRESS)
	b.position = Vector2(vp.x - 110, 12)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	if _logo != null and not _logo.done:
		_logo.skip()
		get_viewport().set_input_as_handled()
	elif _front != null and _front.entering():      # any press skips the walk in
		get_viewport().set_input_as_handled()
		_front.skip()

## A line on the board rather than a button box: chalk words in a hand-drawn frame, with an arrow.
func _chalk_item(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 20
		sb.content_margin_right = 40
		b.add_theme_stylebox_override(st, sb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16 + GameState.ui_font_delta())
	b.add_theme_color_override("font_color", Color("e6e2d2"))
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color("ffe9a8"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.draw.connect(func():
		var lit := b.has_focus() or b.is_hovered()
		var chalk := Color("ffe9a8") if lit else Color(0.90, 0.89, 0.82, 0.55)
		var r := Rect2(Vector2(3, 5), b.size - Vector2(6, 10))
		var wob := func(p: Vector2, i: int) -> Vector2: return p + Vector2(sin(i * 2.4), cos(i * 1.7)) * 1.2
		var pts := PackedVector2Array()
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			for j in 8:
				pts.append(wob.call(corners[k].lerp(corners[(k + 1) % 4], j / 8.0), k * 8 + j))
		pts.append(pts[0])
		b.draw_polyline(pts, chalk, 2.5 if lit else 1.6)
		var a := Vector2(b.size.x - 24.0, b.size.y * 0.5)
		b.draw_polyline(PackedVector2Array([a + Vector2(-5, -7), a + Vector2(3, 0), a + Vector2(-5, 7)]), chalk, 2.6))

func _panel_style(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.28)
	style.shadow_size = 8
	return style

func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _apply_button_style(btn: Button, primary: bool) -> void:
	# v2 kit: the primary action is a paper button, the rest chalkboard buttons.
	if primary:
		UiKit.style_primary(btn, btn.get_theme_font_size("font_size"))
	else:
		UiKit.style_board_button(btn)

func _field(parent: Node, label: String, placeholder: String, secret: bool) -> LineEdit:
	var l := Label.new()
	l.text = label
	l.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(cell)
	cell.add_child(l)
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(0, HubUi.TAP)
	cell.add_child(e)
	return e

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
		_status.visible = msg != ""
		_status.add_theme_color_override("font_color",
			Color(0.95, 0.6, 0.55) if err else Color(0.7, 0.9, 0.7))

func _go_hub() -> void:
	SceneRouter.change_scene("res://scenes/ui/Hub.tscn")

func probe() -> Dictionary:
	return _front.probe()
