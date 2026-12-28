extends Control
## Three drafts of the title screen for the owner to choose from. Not part of the game yet: only a
## debug web build opens one, with ?dev_title=a, b or c. The scene behind them is SchoolFront.
## Art: tools/art/v3/title_logos.py. Positions are in texels (T = 2 design px).
##   a  the school wears its name: letters on the roof, a row of keys on the lawn
##   b  a big logo in the open sky, one large key, a plain list on dark leaves
##   c  the school says its name: a chalk speech bubble, and a signpost for the menu
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const Hands = preload("res://scripts/Hands.gd")
const SchoolFront = preload("res://scenes/ui/SchoolFront.gd")
const TitleLines = preload("res://scripts/TitleLines.gd")
const DIR := "res://assets/v3/title/drafts/"
const PIXEL := "res://ui/fonts/Galmuri11-Bold.ttf"
const T := 2.0
const INK := Color("2b2332")
const CREAM := Color("fff6dc")
var _page: Control
var _front: Control
var _vp: Vector2
var _menu: Array = []
var _t := 0.0

static func asked() -> String:
	if not (OS.is_debug_build() and OS.has_feature("web")):
		return ""
	var s := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('dev_title') || ''", true))
	return s if s in ["a", "b", "c"] else ""

func build(which: String, page: Control) -> void:
	_page = page
	_vp = get_viewport_rect().size
	size = _vp
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front = SchoolFront.new()
	page._front = _front
	add_child(_front)
	call("_" + which)
	_front.home = _menu[0]
	_menu[0].grab_focus()

# --- the three ----------------------------------------------------------------------

func _a() -> void:
	var mid := floorf(_vp.x * 0.25)       # texels
	_front.stage.merge({"x": (mid - 351.0) * T, "pole": 188.0, "teacher": Vector2(384, 203), "principal": Vector2(318, 202),
		"lanes": [203.0, 204.0], "side_only": true, "bubble": [8.0, 8.0]}, true)
	_front.build()
	_pic("a_chalk", mid - 351.0 + 202.0, 3)
	_pic("a_chance", mid - 351.0 + 390.0, 3)
	_pic("a_coin", mid - 20.0, 1)
	_pic("a_leaves", mid - 330.0, _vp.y / T - 30.0)
	var line := _words(self, tr("Practice the moments you can't plan."), Vector2(0, _vp.y - 13.5 * T), 18, CREAM, false)
	line.size = Vector2(_vp.x, 13.0 * T)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var y := _vp.y / T - 64.0
	var play := _play("a_play", mid - 76.5, y)
	var l := _key("a_side", mid - 76.5 - 129.0, y + 2.0)
	_center(l, TitleLines.menu("class"), 39, 3)
	var r := _key("a_side", mid + 76.5 + 4.0, y + 2.0)
	_center(r, TitleLines.menu("real") + "\n" + TitleLines.menu("real_about"), 39, 3)
	_wire(play, l, r)
	_corner(Vector2(_vp.x / T - 66.0, 5), true)

func _b() -> void:
	_front.stage["principal"] = Vector2(300, 232)
	_front.build()
	var free := (floorf((_vp.x - 960.0) * 0.5) + 446.0) / T       # open lawn left of the school
	var x := maxf(4.0, floorf((free - 216.0) * 0.5))
	var leaves := _pic("b_leaves", 0, _vp.y / T - 102.0)
	leaves.position.x = (x - 6.0) * T if x > 40.0 else -4.0
	if x > 40.0:                          # wide windows: the bush starts further out and runs off to the left
		var more := _pic("b_leaves", 0, _vp.y / T - 102.0)
		more.region_enabled = true
		more.region_rect = Rect2(0, 0, 186, 120)
		more.position.x = leaves.position.x - 186.0 * T
	_pic("b_logo", x, 5)
	var line := _words(self, tr("Practice the moments you can't plan."), Vector2(x + 16.0, 110.5) * T, 18, CREAM, false)
	line.name = "Tagline"
	var play := _play("b_play", x + 2.0, 131)
	var l := _row("b_class", x + 2.0, 187, 3, tr("Sign in with your class"), "")
	var r := _row("b_real", x + 2.0, 221, 4, TitleLines.menu("real"), TitleLines.menu("real_line"))
	_wire(play, l, r)
	_corner(Vector2(_vp.x / T - 66.0, 5), true)

func _c() -> void:
	var spare := maxf(0.0, _vp.x / T - 480.0)
	var left := floorf(spare * 0.5)
	_front.stage.merge({"x": (left - 219.0) * T, "from": 396.0, "bubble": [8.0, _vp.x - (left + 262.0) * T]}, true)
	_front.stage["lanes"] = [262.0, 268.0]
	_front.stage["principal"] = Vector2(300, 232)
	_front.build()
	var x := left + 266.0
	_pic("c_post", x + 104.0, 116)
	_pic("c_logo", x, 1)
	_pic("c_grass", x + 86.0, 256)
	var line := _words(self, tr("Practice the moments you can't plan."), Vector2(x + 18.0, 101) * T, 16, CREAM, false)
	line.size = Vector2(182.0 * T, 12.0 * T)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var play := _play("c_play", x + 18.0, 126)
	var r := _key("c_real", x + 14.0, 175)
	_words(r, TitleLines.menu("real"), Vector2(26, 6.5) * T, 24, INK, true)
	_words(r, TitleLines.menu("real_about"), Vector2(26, 19.5) * T, 16, INK, false).add_theme_constant_override("line_spacing", -1)
	var l := _key("c_sign", x + 22.0, 226)
	_words(l, tr("Sign in with your class"), Vector2(14, 11.5) * T, 24, INK, true)
	_wire(play, l, r)
	_corner(Vector2(4, _vp.y / T - 36.0), true)

# --- parts ---------------------------------------------------------------------------

func _pic(file: String, x: float, y: float, parent: Node = self) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(DIR + file + ".png")
	s.centered = false
	s.scale = Vector2(T, T)
	s.position = Vector2(x, y) * T
	Crisp.on(s)
	parent.add_child(s)
	return s

func _words(parent: Node, text: String, at: Vector2, px: int, colour: Color, pixel: bool) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	if pixel:
		l.add_theme_font_override("font", load(PIXEL))
	parent.add_child(l)
	return l

func _bare(at: Vector2, area: Vector2) -> Button:
	var b := Hands.unlogged(Button.new())
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(b)
	b.position = at * T
	b.size = area * T
	return b

## A drawn key with three looks side by side in its picture. The words on it sink with it.
func _key(file: String, x: float, y: float) -> Button:
	var tex := Art.tex(DIR + file + ".png")
	var w := tex.get_width() / 3
	var b := _bare(Vector2(x, y), Vector2(w, tex.get_height()))
	var s := _pic(file, 0, 0, b)
	s.show_behind_parent = true
	s.region_enabled = true
	var look := func():
		var n := 2 if b.button_pressed or b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] else 1 if b.has_focus() or b.is_hovered() else 0
		s.region_rect = Rect2(n * w, 0, w, tex.get_height())
		for c in b.get_children():
			if c is Label or c.has_meta("sinks"):
				if not c.has_meta("y"):
					c.set_meta("y", c.position.y)
				c.position.y = c.get_meta("y") + (4.0 if n == 2 else 0.0)
	b.draw.connect(look)
	look.call()
	return b

func _play(file: String, x: float, y: float) -> Button:
	var b := _key(file + ("_ko" if TranslationServer.get_locale().begins_with("ko") else "_en"), x, y)
	b.accessibility_name = tr("Play")
	b.name = "Play"
	return b

## Centred on a key's face: a pixel title, and under it plain small lines.
func _center(b: Button, text: String, h: float, top: float) -> void:
	var lines := text.split("\n")
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("sinks", true)
	box.add_theme_constant_override("separation", -2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(box)
	box.position = Vector2(3, top) * T
	box.size = Vector2(b.size.x - 14.0, h * T)
	for i in lines.size():
		var l := _words(box, lines[i], Vector2.ZERO, 24 if i == 0 or lines.size() == 2 else 16, CREAM, i == 0 or lines.size() == 2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## A line of the list: a quiet leaf-coloured key with an icon.
func _row(file: String, x: float, y: float, icon: int, title: String, about: String) -> Button:
	var b := _key(file, x, y)
	var mid := 3.0 + (25.0 if about == "" else 26.0) * 0.5 - 6.0
	var ic := _pic("icons", 9, mid, b)
	ic.set_meta("sinks", true)
	ic.region_enabled = true
	ic.region_rect = Rect2(icon * 12, 0, 12, 12)
	_words(b, title, Vector2(26, 8.5 if about == "" else 6.0) * T, 24, CREAM, true)
	if about != "":
		_words(b, about, Vector2(26, 21) * T, 16, CREAM, false)
	return b

func _corner(at: Vector2, across: bool) -> void:
	for i in 2:
		var b := _key("key", at.x + (31.0 * i if across else 0.0), at.y + (0.0 if across else 32.0 * i))
		var ic := _pic("icons", 9, 9, b)
		ic.set_meta("sinks", true)
		ic.region_enabled = true
		if i == 0:
			var show := func(): ic.region_rect = Rect2(0 if bool(GameState.get_setting("audio_enabled", true)) else 12, 0, 12, 12)
			show.call()
			b.accessibility_name = tr("Sound effects")
			b.pressed.connect(func():
				GameState.set_setting("audio_enabled", not bool(GameState.get_setting("audio_enabled", true)))
				show.call())
		else:
			ic.region_rect = Rect2(24, 0, 12, 12)
			b.accessibility_name = "English" if TranslationServer.get_locale().begins_with("ko") else "한국어"
			b.pressed.connect(func():
				SchoolFront.same_visit = true
				GameState.set_language("en" if str(GameState.get_setting("language", "en")) == "ko" else "ko")
				SceneRouter.change_scene("res://scenes/ui/Login.tscn"))

## Play and Real classroom work as on the page now. The class form is not drawn in this round.
func _wire(play: Button, class_in: Button, real: Button) -> void:
	_menu = [play, class_in, real]
	class_in.accessibility_name = tr("Sign in with your class")
	real.accessibility_name = TitleLines.menu("real") + ". " + TitleLines.menu("real_line")
	play.pressed.connect(func(): _front.enter(_page._go_hub))
	real.pressed.connect(func(): SceneRouter.change_scene("res://scenes/realclass/RealClass.tscn", {"from": "res://scenes/ui/Login.tscn"}))
