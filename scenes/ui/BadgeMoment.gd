extends Control
## The moment a badge or a level lands, back in the hallway where the trophy case is. It shows
## what the rules already awarded and saved; it awards nothing itself and any press closes it.
const Art = preload("res://scripts/Art.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const PIXEL := "res://ui/fonts/Galmuri11-Bold.ttf"
const RIM := {"routine": "46a5a4", "echo": "4b64c4", "balance": "57a052", "mirror": "a072b5", "bridge": "c2453c", "insight": "f0bd4a"}
## Every badge a lesson or a talk can give, in the order they are shown.
const ORDER := ["routine", "echo", "balance", "mirror", "bridge", "insight"]

static var _badges_seen = null       # what this visit has already celebrated (never saved)
static var _level_seen := 0

var _rays: Node2D
var _t := 0.0
var _hue := Color("f0bd4a")
var _open_a := 0.0

## Another save has been read in: its badges are not news.
static func forget() -> void:
	_badges_seen = null
	_level_seen = 0

## Something new since the last look? -> {badges: [...], level: n or 0}; also marks it seen.
static func take_news() -> Dictionary:
	var now: Array = GameState.badges.duplicate()
	var out := {"badges": [], "level": 0}
	if _badges_seen != null:
		for b in now:
			if not _badges_seen.has(b):
				out["badges"].append(b)
		if GameState.teacher_level > _level_seen:
			out["level"] = GameState.teacher_level
	_badges_seen = now
	_level_seen = GameState.teacher_level
	return out

## `title` and `line` are the hub's own words for the badge.
func build(badge: String, title: String, line: String, level: int) -> void:
	name = "BadgeOverlay"
	var vp := get_viewport_rect().size
	size = vp
	var mid := Vector2(vp.x * 0.5, 196)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.13, 0.80)
	dim.size = vp
	add_child(dim)
	_hue = Color(str(RIM.get(badge, "f0bd4a")))
	_rays = Node2D.new()
	_rays.position = mid
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	var tex: Texture2D = Art.tex("res://assets/ui/badge_%s.png" % badge) if badge != "" else null
	var medal := Sprite2D.new()
	medal.position = mid
	medal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if tex != null:
		medal.texture = tex
		medal.scale = Vector2(3, 3)
		add_child(medal)
	else:
		var big := _line("Lv %d" % GameState.teacher_level, 44, Color("ffd34e"), mid.y - 34.0, vp.x)
		big.add_theme_font_override("font", load(PIXEL))
	var board := UiKit.panel("board")
	board.position = Vector2(vp.x * 0.5 - 250.0, 324)
	board.size = Vector2(500, 132)
	add_child(board)
	var head := _line(title, 24, Color("ffd34e"), 338, vp.x)
	head.add_theme_font_override("font", load(PIXEL))
	_line(line, 14, Color("f2eedd"), 378, vp.x)
	if level > 0:
		var pts := tr("%d upgrade point") if GameState.upgrade_points == 1 else tr("%d upgrade points")
		_line("Lv %d   ·   %s" % [level, pts % GameState.upgrade_points], 14, Color("9fe3b0"), 408, vp.x)
	var ok := Button.new()
	ok.text = "Continue"
	ok.position = Vector2(vp.x * 0.5 - 90.0, 464)
	ok.size = Vector2(180, 62)
	UiKit.style_primary(ok, UiText.fs(14))
	ok.pressed.connect(queue_free)
	add_child(ok)
	ok.grab_focus()
	Sfx.play("levelup" if badge == "" else "badge")
	if not Juice.motion_ok():
		_open_a = 1.0
		return
	medal.scale = Vector2(9, 9)
	medal.modulate.a = 0.0
	for c in [board, head]:
		c.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(medal, "modulate:a", 1.0, 0.10)
	tw.parallel().tween_property(medal, "scale", Vector2(2.7, 2.7), 0.26).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Sfx.play("stamp"))
	tw.tween_property(medal, "scale", Vector2(3.25, 3.25), 0.09)
	tw.tween_property(medal, "scale", Vector2(3, 3), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_open_a", 1.0, 0.35)
	tw.parallel().tween_property(board, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(head, "modulate:a", 1.0, 0.2)

func _line(text: String, px: int, col: Color, y: float, w: float) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", UiText.fs(px) if px <= 24 else px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.position = Vector2(w * 0.5 - 230.0, y)
	l.size = Vector2(460, l.size.y)
	return l

func _process(d: float) -> void:
	if Juice.motion_ok():
		_t += d
	_rays.queue_redraw()

func _draw_rays() -> void:
	for i in 14:
		var a := TAU * i / 14.0 + _t * 0.12
		var w := 0.10 if i % 2 == 0 else 0.055
		var far := (460.0 if i % 2 == 0 else 360.0) * _open_a
		var c0 := Color(_hue.lightened(0.35), 0.34 * _open_a)
		var c1 := Color(_hue, 0.0)
		_rays.draw_polygon(PackedVector2Array([Vector2.from_angle(a - w) * 60.0, Vector2.from_angle(a - w) * far, Vector2.from_angle(a + w) * far, Vector2.from_angle(a + w) * 60.0]), PackedColorArray([c0, c1, c1, c0]))
