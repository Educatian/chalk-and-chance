extends RefCounted
## The v2 UI frame kit (docs/ui-design-plan.md 3.5): three nine-slice frames built from
## the code-generated textures in assets/v2/ui, plus the pixel display face. Each texture
## is already drawn at 2 px per texel, so borders sit on the same grid as the world art.

const BOARD := "res://assets/v3/ui/frame_board.png"
const PAPER := "res://assets/v3/ui/frame_paper.png"
const BTN := "res://assets/v3/ui/button_%s.png"
const PIXEL_FONT := "res://ui/fonts/Galmuri11-Bold.ttf"

static var _cache := {}

## Chalkboard frame: HUD bands, dialogue, encounter panels, interrupt cards.
static func board(pad: int = 12) -> StyleBoxTexture:
	return _box(BOARD, 14, pad)

## Paper card: briefings, results, documents, settings.
static func paper(pad: int = 14) -> StyleBoxTexture:
	return _box(PAPER, 10, pad)

## Button face for a state: normal, hover, pressed, disabled, focus (focus is a ring).
static func button(state: String, pad: int = 6) -> StyleBoxTexture:
	return _box(BTN % state, 9, pad)

## Slim HUD plate: dark slate without the wooden frame, for small readouts over the world.
static func plate(pad: int = 8) -> StyleBoxTexture:
	return _box("res://assets/v3/ui/frame_plate.png", 8, pad)

## Speech frame: what a person says, on cream paper.
static func speech(pad: int = 14) -> StyleBoxTexture:
	return _box("res://assets/v3/ui/frame_dialogue.png", 12, pad)

static func trough() -> StyleBoxTexture:
	return _box("res://assets/v3/ui/trough.png", 5, 0)

## The one button a screen wants you to press next.
static func style_primary(b: Button, font_size: int = 14, pad: int = 6) -> void:
	style_button(b, font_size, pad)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _box("res://assets/v3/ui/button_primary_%s.png" % st, 9, pad))
	if pixel_font() != null:            # red with cream pixel letters, as Play on the first page
		b.add_theme_font_override("font", pixel_font())
	for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, Color("fff6dc"))
	b.add_theme_color_override("font_disabled_color", Color("4a3f42"))

static func _box(path: String, margin: int, pad: int) -> StyleBoxTexture:
	var key := "%s|%d|%d" % [path, margin, pad]
	if _cache.has(key):
		return _cache[key]
	var sb := StyleBoxTexture.new()
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	sb.texture = t
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	_cache[key] = sb
	return sb

static func pixel_font() -> Font:
	if not _cache.has("font") and ResourceLoader.exists(PIXEL_FONT):
		_cache["font"] = load(PIXEL_FONT)
	return _cache.get("font", null)

## Apply the kit to one button (all five states).
static func style_button(b: Button, font_size: int = 14, pad: int = 6) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, button(st, pad))
	b.add_theme_font_size_override("font_size", font_size)   # smooth face: option text is running text
	b.add_theme_color_override("font_color", Color("14131c"))
	b.add_theme_color_override("font_hover_color", Color("14131c"))
	b.add_theme_color_override("font_pressed_color", Color("5a3a26"))
	b.add_theme_color_override("font_focus_color", Color("14131c"))
	b.add_theme_color_override("font_disabled_color", Color("4a5a72"))

## Panel with a kit frame.
static func panel(kind: String = "board") -> Panel:
	var p := Panel.new()
	var sb: StyleBox = board()
	match kind:
		"paper": sb = paper()
		"plate": sb = plate()
		"speech": sb = speech()
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Dark chalkboard button face (cards, lists, secondary actions with chalk-coloured text).
static func board_button(state: String, pad: int = 8) -> StyleBoxTexture:
	var st := state if state != "focus" else "normal"
	return _box("res://assets/v3/ui/button_board_%s.png" % st, 9, pad)

static func style_board_button(b: Button, font_size: int = -1, pad: int = 8) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, board_button(st, pad))
	b.add_theme_stylebox_override("focus", button("focus"))
	b.add_theme_color_override("font_disabled_color", Color("8fa39c"))
	if font_size > 0:
		b.add_theme_font_size_override("font_size", font_size)

## Push the kit into the project theme so every screen that relies on theme defaults
## (Panel, PanelContainer, Button) gets the v2 frames. Called once at boot (Juice._ready).
static func apply_to_theme() -> void:
	var base := ThemeDB.fallback_font
	if base != null and ResourceLoader.exists("res://ui/fonts/Pretendard-Medium.ttf"):
		var fb: Array[Font] = base.fallbacks.duplicate()
		var ko: Font = load("res://ui/fonts/Pretendard-Medium.ttf")
		if not fb.has(ko):
			fb.append(ko)
			base.fallbacks = fb
	var theme := ThemeDB.get_project_theme()
	if theme == null or not ResourceLoader.exists(BOARD):
		return
	theme.set_stylebox(&"panel", &"Panel", board())
	theme.set_stylebox(&"panel", &"PanelContainer", board())
	for st in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(StringName(st), &"Button", board_button(st))
	theme.set_stylebox(&"focus", &"Button", button("focus"))
	theme.set_color(&"font_color", &"Button", Color("f2eedd"))
	theme.set_color(&"font_hover_color", &"Button", Color("ffffff"))
	theme.set_color(&"font_pressed_color", &"Button", Color("b9b7a8"))
	theme.set_color(&"font_focus_color", &"Button", Color("f2eedd"))
	theme.set_color(&"font_disabled_color", &"Button", Color("8fa39c"))
	# A line to type on is paper with ink on it, like everything else you write in this school.
	for st in ["normal", "read_only", "focus"]:
		var line := StyleBoxFlat.new()
		line.bg_color = Color("fffdf4")
		line.border_color = Color("2a2030")
		line.set_border_width_all(2)
		line.content_margin_left = 14
		line.content_margin_right = 10
		if st == "focus":                                    # drawn over the paper
			line.draw_center = false
			line.border_color = Color("2f8f98")
			line.set_border_width_all(4)
		theme.set_stylebox(StringName(st), &"LineEdit", line)
	theme.set_color(&"font_color", &"LineEdit", Color("2a2030"))
	theme.set_color(&"font_placeholder_color", &"LineEdit", Color("6f635c"))
	theme.set_color(&"caret_color", &"LineEdit", Color("c23a31"))
	theme.set_constant(&"caret_width", &"LineEdit", 2)

## Teaching-move button: paper face, icon left, full label, one-line hint underneath.
## Authored in 480x270 space (sizes are scaled x2 by PixelUi.scale_tree afterwards).
static func style_move_button(b: Button, font_size: int, icon_path: String, hint: String, hint_size: int, hint_w := 84.0) -> void:
	style_button(b, font_size)
	var f := pixel_font()   # the move's short name is a label, like a title; the hint is smooth
	if f != null:
		b.add_theme_font_override("font", f)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBoxTexture = (button(st) as StyleBoxTexture).duplicate()
		sb.content_margin_left = 10
		sb.content_margin_bottom = 22
		sb.content_margin_top = 4
		b.add_theme_stylebox_override(st, sb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if ResourceLoader.exists(icon_path):
		# Built-in icon slot: drawn at the texture's 16 px, label placed after it.
		b.icon = load(icon_path)
		b.expand_icon = false
		b.add_theme_constant_override("h_separation", 6)
	if hint != "":
		if not b.is_inside_tree():
			# Labels measured outside the tree use the fallback font; build the hint on entry.
			b.ready.connect(func(): _add_move_hint(b, hint, hint_size, hint_w), CONNECT_ONE_SHOT)
		else:
			_add_move_hint(b, hint, hint_size, hint_w)

static func _add_move_hint(b: Button, hint: String, hint_size: int, hint_w: float) -> void:
	if true:
		var h := Label.new()
		h.name = "MoveHint"
		h.text = hint
		h.position = Vector2(5, 21)
		h.clip_text = true
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_font_size_override("font_size", hint_size + GameState.ui_font_delta())
		h.add_theme_color_override("font_color", Color("5a3a26"))
		b.add_child(h)
		h.size = Vector2(hint_w, 10)   # after the font override, or the default font height wins

## No room for the hint : the name stands in the middle of the button.
static func name_only(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.get_theme_stylebox(st).content_margin_bottom = 6
		b.get_theme_stylebox(st).content_margin_top = 6

## Bring a button's lettering down until its words fit the room they have (large text, long names).
static func fit_text(b: Button, room: float, px: int) -> void:
	var f := b.get_theme_font("font")
	while px > 10 and f.get_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	b.add_theme_font_size_override("font_size", px)

## Shared setting for encounter-family screens (480x270 authored space): the dimmed
## classroom backdrop, a framed title strip and chalkboard panels behind content regions.
## Call first in _build_ui so everything else draws on top.
static func add_scene_frame(layer: Control, title_rect: Rect2, panels: Array) -> void:
	var path := "res://assets/v2/ui/encounter_backdrop_modern.png"
	if ResourceLoader.exists(path):
		var bd := TextureRect.new()
		bd.texture = load(path)
		bd.size = Vector2(480, 270)
		bd.stretch_mode = TextureRect.STRETCH_SCALE
		bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bd.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bd.modulate = Color(0.55, 0.57, 0.62)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(bd)
	for r in [title_rect] + panels:
		var p := panel("board")
		p.position = r.position
		p.size = r.size
		layer.add_child(p)

## Prefer the palette-remapped v2 portrait when one exists.
static func portrait_path(path: String) -> String:
	if path.contains("/assets/portraits/"):
		var v3 := path.replace("/assets/portraits/", "/assets/v3/portraits/")
		if ResourceLoader.exists(v3):
			return v3
		var v2 := path.replace("/assets/portraits/", "/assets/v2/portraits/")
		if ResourceLoader.exists(v2):
			return v2
	return path
