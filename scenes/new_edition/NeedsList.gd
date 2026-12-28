extends RefCounted
## New edition: after a whole-class game, what each student needed. Hidden while you play.
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")

## rows: [{name, need, reached}]
static func open(layer: Control, rows: Array) -> Control:
	var root := ColorRect.new()
	root.name = "NeedsList"
	root.z_index = 60
	root.color = Color(0.03, 0.04, 0.08, 0.6)
	root.position = Vector2(-1000, -600)
	root.size = Vector2(2960, 1740)
	layer.add_child(root)
	var p := UiKit.panel("paper")
	p.position = Vector2(1130, 640)
	p.size = Vector2(700, 460)
	root.add_child(p)
	var sc := ScrollContainer.new()
	sc.position = Vector2(26, 22)
	sc.size = Vector2(648, 346)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	_line(v, "One way that works with each student", 18, Color("2b2136"))
	for r in rows:
		var t := TranslationServer
		_line(v, "%s: %s  (%s)" % [str(r["name"]), str(r["need"]), t.translate("you reached them") if bool(r["reached"]) else t.translate("not yet")], 14, Color("1f6157") if bool(r["reached"]) else Color("6e5a55"))
	var b := Button.new()
	b.text = "Back to the result"
	UiKit.style_primary(b, UiText.fs(14))
	b.position = Vector2(454, 380)
	b.pressed.connect(root.queue_free)
	p.add_child(b)
	b.size = Vector2(220, 62)
	b.grab_focus()
	return root

static func _line(v: Control, t: String, fs: int, c: Color) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 630
	l.add_theme_font_size_override("font_size", UiText.fs(fs))
	l.add_theme_color_override("font_color", c)
	v.add_child(l)
