extends RefCounted
const UiKit = preload("res://scripts/UiKit.gd")

static func button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_right = 5
	style.corner_radius_bottom_left = 5
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

static func plate_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_right = 6
	style.corner_radius_bottom_left = 6
	return style

static func apply_button_style(button: Button, accent: bool = false) -> void:
	# v2 kit: chalkboard button; accent buttons (primary calls to action) use the paper face.
	if accent:
		UiKit.style_primary(button, button.get_theme_font_size("font_size"))
	else:
		UiKit.style_board_button(button, -1, 4)   # compact list buttons: 2-texel frame, tight padding

static func card_style(is_next: bool, locked: bool, _earned: bool) -> StyleBox:
	if locked:
		return UiKit.plate(10)
	return UiKit.board(16) if is_next else UiKit.board_button("normal", 12)

## Every menu page is a sheet of paper on the teacher's desk. Pages are laid out in chalk
## colours; this swaps the slate for paper, the chalk for ink of the same meaning
## (green stays green, gold stays gold) and the row bands for ruled lines.
const INK := Color("2a2030")

## A menu page that is a thing from the school: `kind` names its picture (assets/v3/ui/obj_*.png),
## drawn at 2 px per texel where the page's first panel was. `on_paper` turns chalk text to ink.
static func object_page(overlay: Control, kind: String, on_paper: bool = true) -> void:
	_lock_overlay(overlay)
	for c in overlay.get_children():
		if c is Panel and c.size.x > 300.0 and not c.has_meta("no_object"):
			c.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pic := Sprite2D.new()
			pic.name = "Object"
			pic.texture = load("res://assets/v3/ui/obj_%s.png" % kind)
			pic.centered = false
			pic.scale = Vector2(2, 2)
			load("res://scripts/Crisp.gd").on(pic)
			c.add_child(pic)
		elif c is ColorRect and c.anchor_right >= 1.0:
			c.color = Color(0.09, 0.06, 0.12, 0.66)
			_cover(c)
		elif on_paper:
			_ink(c)
	var ox := floorf((overlay.get_viewport_rect().size.x - 960.0) * 0.5) if overlay.is_inside_tree() else 0.0
	if ox > 0.0:
		for c in overlay.get_children():
			if not (c.has_meta("cover")):
				c.position.x += ox

static func _lock_overlay(overlay: Control) -> void:
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if not overlay.is_inside_tree():
		return
	overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)
	overlay.position = Vector2.ZERO
	overlay.size = overlay.get_viewport_rect().size

## The dimmed hallway behind a page, all of it.
static func _cover(dim: ColorRect) -> void:
	if not dim.is_inside_tree():
		return
	dim.set_meta("cover", true)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_preset(Control.PRESET_TOP_LEFT)
	dim.position = Vector2.ZERO
	dim.size = dim.get_viewport_rect().size

## Something on a cabinet shelf: the thing itself, and its brass plate with the words. The whole
## stretch of shelf is the button.
static func shelf_item(b: Button, id: String) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 112
		empty.content_margin_right = 14
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_stylebox_override("focus", UiKit.button("focus"))
	var ink := Color("2a2030")
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_disabled_color", Color("3f3a4a"))
	var plate := Panel.new()
	plate.show_behind_parent = true
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.position = Vector2(100, 5)
	plate.size = b.size - Vector2(104, 10)
	var brass := StyleBoxFlat.new()
	brass.bg_color = Color("a8a095") if b.disabled else Color("ecd08a")
	brass.border_color = ink
	brass.set_border_width_all(2)
	brass.shadow_color = Color(0, 0, 0, 0.35)
	brass.shadow_size = 1
	brass.shadow_offset = Vector2(0, 3)
	plate.add_theme_stylebox_override("panel", brass)
	b.add_child(plate)
	for x in [5.0, plate.size.x - 11.0]:              # the two screws
		var dot := ColorRect.new()
		dot.color = Color("6f5a34")
		dot.size = Vector2(5, 5)
		dot.position = Vector2(x + 1.0, plate.size.y * 0.5 - 2.0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(dot)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/v3/ui/shelf_%s.png" % id)
	pic.position = Vector2(8, b.size.y + 4.0 - 76.0)       # its foot on the glass
	pic.size = Vector2(84, 76)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load("res://scripts/Crisp.gd").on(pic)
	b.add_child(pic)
	if not b.disabled:
		b.mouse_entered.connect(func(): brass.bg_color = Color("fbe6ad"); pic.position.y -= 3.0)
		b.mouse_exited.connect(func(): brass.bg_color = Color("ecd08a"); pic.position.y += 3.0)

## Smallest tap target on a page: 62 units is 44 px or more on an 844x390 phone.
const TAP := 62.0

static func paper_page(overlay: Control, centre: bool = true) -> void:
	_lock_overlay(overlay)
	var ox := floorf((overlay.get_viewport_rect().size.x - 960.0) * 0.5) if centre and overlay.is_inside_tree() else 0.0
	for c in overlay.get_children():
		if c is Panel and c.size.x > 120.0 and not c.has_meta("no_tape"):
			c.add_theme_stylebox_override("panel", UiKit.paper())
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tape(overlay, c)
		elif c is ColorRect and c.anchor_right >= 1.0:
			c.color = Color(0.09, 0.06, 0.12, 0.72)
			_cover(c)
		elif c is ColorRect and c.size.y >= 20.0:
			var line := ColorRect.new()          # a ruled line under the row
			line.color = Color("d8c9a6")
			line.size = Vector2(c.size.x, 2)
			line.position = Vector2(0, c.size.y - 1)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.color = Color("efe3c6") if c.color.a > 0.6 else Color(0, 0, 0, 0)
			c.add_child(line)
		elif c is ColorRect and c.color.v < 0.05:
			c.color = Color("cdbd98")
		_ink(c)
	if ox > 0.0:                      # wide phones: pages are laid out on 960, then centred
		for c in overlay.get_children():
			if not (c is ColorRect and (c.anchor_right >= 1.0 or c.has_meta("cover"))):
				c.position.x += ox

static func _ink(n: Node) -> void:
	if n is Label:
		n.add_theme_color_override("font_color", ink_for(n.get_theme_color("font_color")))
	elif n is RichTextLabel:
		n.add_theme_color_override("default_color", ink_for(n.get_theme_color("default_color")))
	elif n is ScrollContainer or n is BoxContainer:
		for c in n.get_children():
			_ink(c)

static func ink_for(c: Color) -> Color:
	if c.v < 0.45:
		return c
	if c.s < 0.14:
		return INK if c.v > 0.75 else Color("7a6f66")
	if c.h < 0.08 or c.h > 0.93:
		return Color("a03a34")
	if c.h < 0.2:
		return Color("875410") if c.s > 0.35 else INK
	if c.h < 0.46:
		return Color("2f6a3c")
	return Color("2c566e") if c.s > 0.2 else Color("5a5260")

## Behind a full-page form: the empty classroom, out of focus.
static func desk_backdrop(host: Control) -> void:
	var room: Node2D = load("res://scenes/encounter/ClassRow.gd").new()
	host.add_child(room)
	room.build("table", [], Rect2(20, 50, 920, 248), "board")
	room.modulate = Color(0.62, 0.58, 0.70)
	room.position = Vector2(floorf((host.get_viewport_rect().size.x - 960.0) * 0.5), 0)

## Two strips of tape hold the sheet down.
static func _tape(overlay: Control, panel: Panel) -> void:
	for right in [false, true]:
		var t := Polygon2D.new()
		t.polygon = PackedVector2Array([Vector2(-30, -8), Vector2(28, -10), Vector2(31, 8), Vector2(-28, 10)])
		t.color = Color(0.93, 0.78, 0.45, 0.82)
		t.position = panel.position + Vector2(panel.size.x - 66 if right else 66.0, 1)
		t.rotation = 0.05 if right else -0.06
		overlay.add_child(t)
		overlay.move_child(t, panel.get_index() + 1)

## Modal entrance: fade the dim + scale the content up from 96%. Skipped for reduced motion.
static func pop_in(overlay: Control, duration: float = 0.18) -> void:
	if overlay == null or bool(GameState.get_setting("reduced_motion", false)):
		return
	var vp := overlay.get_viewport_rect().size if overlay.is_inside_tree() else Vector2(960, 540)
	overlay.pivot_offset = vp * 0.5
	overlay.modulate.a = 0.0
	overlay.scale = Vector2(0.96, 0.96)
	var tw := overlay.create_tween().set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, duration * 0.8)
	tw.tween_property(overlay, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("open")
