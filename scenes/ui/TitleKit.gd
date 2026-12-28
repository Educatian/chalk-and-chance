extends RefCounted
## Parts of the first page: drawn keys, pixel words, small pictures. Positions are in texels
## (T = 2 design px), the grid of the school behind them. Art: tools/art/v3/title_menu.py.
const Art = preload("res://scripts/Art.gd")
const Hands = preload("res://scripts/Hands.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const DIR := "res://assets/v3/title/"
const BIG := "res://ui/fonts/Galmuri11-Bold.ttf"          # 12 texels tall: size 24
const SMALL := "res://ui/fonts/Galmuri9-subset.woff2"     # 10 texels tall: size 20
const T := 2.0
const INK := Color("2b2332")
const CREAM := Color("fff6dc")
enum Icon { SOUND, MUTE, LANGUAGE, CLASS, DOOR, CLOSE }

static func pic(parent: Node, file: String, x: float, y: float, region := Rect2()) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(DIR + file + ".png")
	s.centered = false
	s.scale = Vector2(T, T)
	s.position = Vector2(x, y) * T
	if region.size != Vector2.ZERO:
		s.region_enabled = true
		s.region_rect = region
	Crisp.on(s)
	parent.add_child(s)
	return s

static func icon(parent: Node, which: Icon, x: float, y: float) -> Sprite2D:
	var s := pic(parent, "icons", x, y, Rect2(which * 12, 0, 12, 12))
	s.set_meta("sinks", true)
	return s

static func words(parent: Node, text: String, x: float, y: float, w: float, big: bool, colour := CREAM, wrap := false) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", load(BIG if big else SMALL))
	l.add_theme_font_size_override("font_size", 24 if big else 20)
	l.add_theme_constant_override("line_spacing", -2 if big else 0)
	l.add_theme_color_override("font_color", colour)
	l.position = Vector2(x, y) * T
	l.size = Vector2(w, 0) * T
	parent.add_child(l)
	return l

static func width(text: String, big: bool) -> float:
	return (load(BIG if big else SMALL) as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24 if big else 20).x / T

## A key with three looks side by side in its picture: at rest, chosen, pressed. What is on it sinks
## with it. `text` is the button's own name, for screen readers, records and tests; the picture or a
## label shows the words. `logged`: false keeps it out of the event log. `tall`: how high the place to press is, when that is more than the picture.
static func key(parent: Node, file: String, x: float, y: float, text: String, tall := 0.0, sink := 3.0, logged := true) -> Button:
	var tex := Art.tex(DIR + file + ".png")
	var w := tex.get_width() / 3
	var b := Button.new()
	if not logged:                        # before it enters the page, where the log would pick it up
		Hands.unlogged(b)
	b.text = text
	b.accessibility_name = TranslationServer.translate(text)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 8)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, Color(1, 1, 1, 0))
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	b.position = Vector2(x, y) * T
	b.size = Vector2(maxf(w, 32.0), maxf(tall, tex.get_height())) * T
	var s := pic(b, file, 0, 0, Rect2(0, 0, w, tex.get_height()))
	s.show_behind_parent = true
	b.draw.connect(func():
		var mode := b.get_draw_mode()
		var n := 2 if mode in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] else 1 if b.has_focus() or b.is_hovered() else 0
		s.region_rect.position.x = n * w
		b.modulate.a = 0.55 if b.disabled else 1.0
		for c in b.get_children():
			if c is Label or c.has_meta("sinks"):
				if not c.has_meta("y"):
					c.set_meta("y", c.position.y)
				c.position.y = c.get_meta("y") + (sink * T if n == 2 else 0.0))
	return b
