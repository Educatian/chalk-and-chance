extends RefCounted
## One results/debrief card for encounters and classroom periods, in 960x540 design space:
## grade + one-sentence verdict, three labelled score parts (each with its cause),
## rewards as icons, the moments that decided it, one next target, then the actions.
## Celebration scales with the grade: S/A/B get the completion burst, C/D stay calm.

const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const CompletionFx = preload("res://scenes/encounter/CompletionFx.gd")
const Art = preload("res://scripts/Art.gd")

const RECT := Rect2(150, 30, 660, 480)
const ICONS := {
	"right": "res://assets/v2/ui/icon_ok.png",
	"early": "res://assets/v2/ui/icon_early.png",
	"wrong": "res://assets/v2/ui/icon_notyet.png",
	"neutral": "res://assets/v2/ui/icon_neutral.png",
}
const INK := Color("2b2136")
const MUTED := Color("6e5a55")
const NEXT := Color("1f6157")

## data: title, rank, verdict, parts [{label, frac, value, cause}] (3), rewards {badge, caption,
## none, level_up, level_after, items}, moments [{kind, text}], next, buttons [{label, cb, primary}].
static func build(parent: Node, data: Dictionary) -> Control:
	var root := Control.new()
	root.name = "ResultsCard"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	var rank := str(data.get("rank", "-"))
	var celebrate := rank in ["S", "A", "B"]
	var r := RECT
	var shift := float(data.get("shift", 0.0))   # leave room for the student beside the card
	if not celebrate and shift == 0.0:
		var dim := ColorRect.new()
		dim.color = Color(0.02, 0.03, 0.07, 0.62)
		dim.position = Vector2(-600, -400)        # past the page: a wide phone shows more
		dim.size = UiText.DESIGN + Vector2(1200, 800)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(dim)
	var panel := UiKit.panel("paper")
	panel.position = r.position
	panel.size = r.size
	root.add_child(panel)
	var first_card_child := root.get_child_count() - 1   # everything from the panel on is the card

	# Grade disc + verdict.
	var x0 := r.position.x + 24.0
	var y := r.position.y + 22.0
	var disc := Label.new()
	disc.name = "Grade"
	disc.text = rank
	disc.position = Vector2(x0, y)
	disc.size = Vector2(64, 64)
	disc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Smooth face: in the pixel face D reads as 0 at this size.
	disc.add_theme_font_size_override("font_size", 40)
	var rc := stamp_color(rank)
	disc.add_theme_color_override("font_color", rc)
	var ring := StyleBoxFlat.new()
	# A rubber stamp on the report card: double ring, slightly turned.
	ring.bg_color = Color(rc, 0.10)
	ring.border_color = rc
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(32)
	disc.add_theme_stylebox_override("normal", ring)
	disc.pivot_offset = Vector2(32, 32)
	disc.rotation = -0.10
	root.add_child(disc)
	_label(root, str(data.get("title", "")), Vector2(x0 + 80, y), Vector2(500, 18), UiText.fs(12), MUTED)
	var brand := TextureRect.new()   # the brand mark, small, in the card's corner
	brand.texture = Art.tex("res://assets/brand/mark/mark_color_32.png")
	brand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(brand)
	brand.position = Vector2(r.end.x - 24 - 32, y - 4)
	var says := _label(root, str(data.get("verdict", "")), Vector2(x0 + 80, y + 16), Vector2(490, 46), UiText.fs(17), INK, true)
	says.add_theme_constant_override("line_spacing", -5)   # two lines fit above the rule
	says.size = Vector2(490, 46)

	# Ruled like a school report: one line above each section.
	var grow := 10.0 if GameState.ui_font_delta() > 0 else 0.0      # larger text: two lines of cause need more
	for ry in [r.position.y + 94.0, r.position.y + 176.0 + grow]:
		var rule := ColorRect.new()
		rule.color = Color("dccbb0")
		rule.position = Vector2(x0, ry)
		rule.size = Vector2(r.size.x - 48.0, 2)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(rule)

	# Three score parts: label + value, bar, cause.
	y = r.position.y + 104.0
	var parts: Array = data.get("parts", [])
	var cw := (r.size.x - 48.0 - 24.0) / 3.0
	for i in range(mini(3, parts.size())):
		var p: Dictionary = parts[i]
		var px := x0 + i * (cw + 12.0)
		_label(root, str(p.get("label", "")), Vector2(px, y - grow * 0.3), Vector2(cw, 16), UiText.fs(14), INK)
		var v := _label(root, str(p.get("value", "")), Vector2(px, y - grow * 0.3), Vector2(cw, 16), UiText.fs(14), INK)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var frac := clampf(float(p.get("frac", 0.0)), 0.0, 1.0)
		var bg := Panel.new()
		bg.add_theme_stylebox_override("panel", UiKit.trough())
		bg.position = Vector2(px, y + 19)
		bg.size = Vector2(cw, 14)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bg)
		var fill := ColorRect.new()
		fill.name = "PartFill%d" % i
		fill.position = bg.position + Vector2(3, 3)
		fill.size = Vector2(maxf(2.0, (cw - 6.0) * frac), 8)
		fill.color = Color("5fbf6a") if frac >= 0.66 else (Color("e0b54a") if frac >= 0.4 else Color("ec8a6e"))
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(fill)
		_label(root, str(p.get("cause", "")), Vector2(px, y + 34), Vector2(cw, 34), UiText.fs(12), MUTED, true)

	# Moments that decided it (A4): what you did -> how they reacted -> why it mattered.
	y = r.position.y + 182.0 + grow
	_label(root, "Moments that decided it", Vector2(x0, y), Vector2(400, 16), UiText.fs(12), MUTED)
	y += 20.0
	var moments: Array = data.get("moments", [])
	for m in moments.slice(0, 3):
		var ic := TextureRect.new()
		ic.texture = Art.tex(str(ICONS.get(str(m.get("kind", "neutral")), ICONS["neutral"])))
		ic.position = Vector2(x0, y + 2)
		ic.size = Vector2(16, 16)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(ic)
		ic.size = Vector2(16, 16)
		_label(root, str(m.get("text", "")), Vector2(x0 + 24, y), Vector2(r.size.x - 72, 38), UiText.fs(14), INK, true)
		y += 44.0
	if moments.is_empty():
		_label(root, "Nothing landed before the bell.", Vector2(x0 + 24, y), Vector2(r.size.x - 72, 20), UiText.fs(14), MUTED)
		y += 28.0

	# One next target, straight after the moments (no fixed slots, no empty band).
	y += 10.0
	_label(root, "Next time", Vector2(x0, y), Vector2(120, 16), UiText.fs(12), NEXT)
	_label(root, str(data.get("next", "")), Vector2(x0 + 80, y), Vector2(r.size.x - 128, 36), UiText.fs(14), NEXT, true)

	# Rewards as icons. They come last and say what they are for (finishing), so a low grade beside a
	# new badge does not read as a mixed message.
	y += 48.0
	var rw: Dictionary = data.get("rewards", {})
	_label(root, str(rw.get("caption", "Earned")), Vector2(x0, y + 6), Vector2(150, 16), UiText.fs(12), MUTED)
	var rx := x0 + 156.0
	var badge := str(rw.get("badge", ""))
	if badge != "":
		rx = _icon_chip(root, "res://assets/ui/badge_%s.png" % badge, TranslationServer.translate("%s badge") % TranslationServer.translate(badge.capitalize()), Vector2(rx, y))
	if bool(rw.get("level_up", false)):
		rx = _icon_chip(root, "", "Lv %d  +1 upgrade" % int(rw.get("level_after", 0)), Vector2(rx, y))
	var items = rw.get("items", {})
	if typeof(items) == TYPE_DICTIONARY:
		for id in items.keys():
			if int(items[id]) > 0:
				if rx > r.end.x - 120:                  # no room left on this line
					rx = x0 + 156.0
					y += 32.0
				rx = _icon_chip(root, Items.icon_for(str(id)), TranslationServer.translate("%s x%d") % [Items.short_name_for(str(id)), int(items[id])], Vector2(rx, y))
	for e in rw.get("extra", []):
		rx = _icon_chip(root, ICONS["right"], str(e), Vector2(rx, y))
	if rx == x0 + 156.0:
		_label(root, str(rw.get("none", "Nothing this time.")), Vector2(rx, y + 6), Vector2(r.end.x - rx - 24, 16), UiText.fs(12), MUTED)

	# The card ends under the rewards; centre it on screen.
	var card_h := y + 40.0 + 82.0 - r.position.y
	panel.size.y = card_h
	var bottom := r.position.y + card_h
	# Actions: secondary on the left, the primary at normal size on the right.
	var btns: Array = data.get("buttons", [])
	var bx := r.end.x - 24.0
	var focus: Button = null
	for i in range(btns.size() - 1, -1, -1):
		var bd: Dictionary = btns[i]
		var b := Button.new()
		b.text = str(bd.get("label", "OK"))
		var primary := bool(bd.get("primary", false))
		if primary:
			UiKit.style_primary(b, UiText.fs(14))
			focus = b
		else:
			UiKit.style_board_button(b, UiText.fs(14))
		b.pressed.connect(bd["cb"])
		root.add_child(b)
		var w := maxf(200.0 if primary else 190.0, b.get_combined_minimum_size().x)
		bx -= w
		b.position = Vector2(bx, bottom - 74.0)
		b.size = Vector2(w, 62)
		bx -= 10.0
	var dy := floorf((UiText.DESIGN.y - card_h) * 0.5) - r.position.y
	for i in range(first_card_child, root.get_child_count()):
		var c := root.get_child(i)
		if c is Control:
			(c as Control).position += Vector2(shift, dy)
	root.set_meta("card_rect", Rect2(r.position.x + shift, r.position.y + dy, r.size.x, card_h))
	root.set_meta("rank", rank)
	root.set_meta("focus", focus)
	root.set_meta("on_reveal", data.get("on_reveal", Callable()))
	var hold := float(data.get("hold", 0.0))
	if hold <= 0.0:
		reveal(root)
	else:
		root.visible = false
		root.create_tween().tween_callback(func(): reveal(root)).set_delay(hold)
	return root

## Bring the card in: it lands on the desk, then the grade is stamped. Safe to call twice.
static func reveal(root: Control) -> void:
	if not is_instance_valid(root) or root.has_meta("shown"):
		return
	root.set_meta("shown", true)
	root.visible = true
	var cb: Callable = root.get_meta("on_reveal")
	if cb.is_valid():
		cb.call()
	var rank := str(root.get_meta("rank"))
	if rank in ["S", "A", "B"]:   # the burst frames the card at its final size, behind it
		var n0 := root.get_child_count()
		CompletionFx.add_completion_burst(root, root.get_meta("card_rect"), true, rank, false)
		for i in range(n0, root.get_child_count()):
			root.move_child(root.get_child(root.get_child_count() - 1), 0)
	var focus = root.get_meta("focus")
	if focus != null and is_instance_valid(focus):
		(focus as Button).grab_focus.call_deferred()
	if not Juice.motion_ok():
		return
	var home := root.position.y
	root.position.y = home + 460.0
	var tw := root.create_tween()
	tw.tween_property(root, "position:y", home, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var disc := root.get_node_or_null("Grade") as Control
	if disc != null:
		disc.scale = Vector2(2.6, 2.6)
		disc.modulate.a = 0.0
		tw.tween_interval(0.12)
		tw.tween_callback(func(): Sfx.play("stamp"))
		tw.tween_property(disc, "modulate:a", 1.0, 0.05)
		tw.parallel().tween_property(disc, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in 3:
		var fill := root.get_node_or_null("PartFill%d" % i) as Control
		if fill != null:
			var w := fill.size.x
			fill.size.x = 2.0
			var ft := fill.create_tween()
			ft.tween_interval(0.45 + 0.12 * i)
			ft.tween_property(fill, "size:x", w, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Ink version of the grade colour, dark enough to read on paper.
static func stamp_color(rank: String) -> Color:
	return grade_color(rank).darkened(0.38 if rank in ["S", "A", "B"] else 0.55)   # ink has to read on cream

static func grade_color(rank: String) -> Color:
	match rank:
		"S":
			return Color(1.0, 0.84, 0.30)
		"A":
			return Color(0.40, 0.95, 0.72)
		"B":
			return Color(0.50, 0.78, 1.0)
	return Color("c9d2e0")   # C/D: calm slate, never alarm red

static func _icon_chip(root: Control, icon: String, text: String, pos: Vector2) -> float:
	var x := pos.x
	var t: Texture2D = Art.tex(icon) if icon != "" else null
	if t != null:
		var ic := TextureRect.new()
		ic.texture = t
		ic.position = Vector2(x, pos.y)
		ic.size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(ic)
		ic.size = Vector2(28, 28)
		x += 32.0
	var w := float(text.length()) * 7.5 + 8.0
	_label(root, text, Vector2(x, pos.y + 6), Vector2(w, 16), UiText.fs(14), INK)
	return x + w + 16.0

static func _label(root: Control, text: String, pos: Vector2, size: Vector2, fs: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = str(TranslationServer.translate(text)).replace("->", "→") if text.contains("->") else text
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(size.x, 0)   # wrap width fixed before the height resolves
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	root.add_child(l)
	l.size = size
	return l

## Verdict sentence for a grade; `weak` names the part that held it back.
static func verdict(rank: String, part: String) -> String:
	return TranslationServer.translate(_verdict_en(rank, part))

static func _verdict_en(rank: String, part: String) -> String:
	var weak := part.to_lower()
	match rank:
		"S":
			return "Excellent. Keep teaching like this."
		"A":
			return "Really good. A little room left in %s." % weak
		"B":
			return "Solid. %s held the score back a little." % weak.capitalize()
		"C":
			return "You got there the long way. Next to practice: %s." % weak.capitalize()
	return "%s pulled the score down. Start there." % weak.capitalize()

## Classroom grade from the share of the best possible period score. Honest caps: a
## missed objective means no badge, so at most C; under half the objectives met is D.
static func classroom_rank(frac: float, stars: int, n: int) -> String:
	var rank := "S" if frac >= 0.9 else ("A" if frac >= 0.8 else ("B" if frac >= 0.65 else ("C" if frac >= 0.5 else "D")))
	if n > 0 and stars * 2 < n:
		return "D"
	if stars < n and rank in ["S", "A", "B"]:
		return "C"
	return rank

## Index of the weakest part (lowest frac); ties go to the first.
static func weakest(parts: Array) -> int:
	var wi := 0
	for i in range(parts.size()):
		if float(parts[i].get("frac", 0.0)) < float(parts[wi].get("frac", 0.0)):
			wi = i
	return wi
