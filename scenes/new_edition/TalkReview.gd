extends Control
## New edition: after a talk, every turn in order: your move and your words, what the child did next,
## and whether it landed. Beside it: one pattern, what this child needed (hidden until now), and the
## ways in. A label the game is not sure of says so. Any moment can be tried again.
signal closed
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const ResultsCard = preload("res://scripts/ResultsCard.gd")
const Art = preload("res://scripts/Art.gd")
const PathJudge = preload("res://scripts/PathJudge.gd")
const MomentReplay = preload("res://scenes/new_edition/MomentReplay.gd")
const INK := Color("2b2136")
const MUTED := Color("6e5a55")
const NEXT := Color("1f6157")
const LIST := Rect2(24, 62, 566, 372)
const SIDE := Rect2(612, 62, 268, 372)
## How the child looked, as one plain word after what they said.
const LOOKED := {"neutral": "calm", "curious": "curious", "thinking": "thoughtful", "engaged": "busy with it", "excited": "excited", "proud": "proud",
	"warming": "more at ease", "shy": "shy", "confused": "confused", "anxious": "worried", "frustrated": "frustrated", "withdrawn": "closed off"}

var talk: Node                   # NewTalk
var scroll: ScrollContainer
var _list: VBoxContainer
var _again: Array = []
var _back: Button
var _replay: Control

func open(t: Node, from_talk: bool) -> void:
	name = "TalkReview"
	talk = t
	z_index = 30
	position = Vector2(-1000, -600)       # covers wide phones as well
	size = Vector2(2960, 1740)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.08, 0.72)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var p := UiKit.panel("paper")
	p.position = Vector2(1028, 610)
	p.size = Vector2(904, 520)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(p)
	_text(p, tr("Turn by turn with %s") % talk.enc.display_name, Vector2(24, 18), 560, 18, INK)
	scroll = ScrollContainer.new()
	scroll.position = LIST.position
	scroll.size = LIST.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	p.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.custom_minimum_size.x = LIST.size.x - 14
	scroll.add_child(_list)
	for x in talk.turns:
		_row(x)
	_side(p)
	_back = Button.new()
	_back.text = "Return to the room" if from_talk else "Back to the result"
	UiKit.style_primary(_back, UiText.fs(14))
	_back.position = Vector2(660, 444)
	_back.pressed.connect(func(): closed.emit())
	p.add_child(_back)
	_back.size = Vector2(220, 62)
	_text(p, tr("A try you make here is kept apart. It never changes your score, their trust or your skill record."), Vector2(24, 452), 600, 12, MUTED)
	_back.grab_focus()

func _text(into: Control, t: String, at: Vector2, w: float, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.position = at
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", UiText.fs(fs))
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("line_spacing", -2)
	into.add_child(l)
	return l

static func kind_of(x: Dictionary) -> String:
	if _paused(x):
		return "neutral"
	return str({"advance": "right", "early": "early", "miss": "wrong"}.get(str(x["fit"]), "neutral")) if not x["spent"] else "wrong"

func verdict(x: Dictionary) -> String:
	var note := str(x["note"])
	if note.begins_with("the same move again"):
		note = "you had used it already, and no other move had landed since"
	if _paused(x):
		return tr("A good pause. They needed a question after it.")
	match kind_of(x):
		"right": return tr("It landed.") + ((" " + _cap(tr(note)) + ".") if note != "" else "")
		"early": return tr("Too early. Try %s first.") % PathJudge.first_moves(note)
		"wrong": return tr("It did not move their thinking.") + ((" " + _cap(tr(note)) + ".") if note != "" else "")
	return _cap(tr(note)) + "." if note != "" else tr("It kept the talk open.")

static func _paused(x: Dictionary) -> bool:
	return str(x["tag"]) == "wait" and str(x["fit"]) == "miss" and bool(x.get("wait_ok", false)) and not x["spent"] and str(x["note"]) == ""

static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)

func _row(x: Dictionary) -> void:
	var box := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("f4e6cb")
	s.border_color = Color("dccbb0")
	s.set_border_width_all(2)
	s.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", s)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(h)
	var ic := TextureRect.new()
	ic.texture = Art.tex(str(ResultsCard.ICONS[kind_of(x)]))
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(20, 20)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var w := LIST.size.x - 14 - 16 - 30 - 116 - 12
	var move := tr(str(x["tag"]).capitalize()) if str(x["tag"]) != "" else tr("No clear move")
	_text(v, "%d.  %s" % [talk.shown(x["n"]), move], Vector2.ZERO, w, 14, NEXT)
	if not bool(x["sure"]):
		_text(v, tr("The game is not sure of this name. It could also be %s.") % tr(str(x["also"]).capitalize()) if str(x["also"]) != ""
			else tr("The game is not sure of this name. It is a guess from your words."), Vector2.ZERO, w, 12, Color("8a4b12"))
	_text(v, tr("You: %s") % str(x["said"]), Vector2.ZERO, w, 14, INK)
	if x.get("told", false):
		_text(v, str(x["reply"]), Vector2.ZERO, w, 14, INK)
	elif str(x["reply"]) != "":
		_text(v, "%s: %s (%s)" % [talk.enc.display_name, str(x["reply"]).trim_prefix(talk.enc.display_name + ": "), tr("looked " + str(LOOKED.get(str(x["mood"]), "calm")))], Vector2.ZERO, w, 14, INK)
	_text(v, verdict(x), Vector2.ZERO, w, 12, MUTED)
	var b := Button.new()
	b.text = "Try again"
	b.tooltip_text = "Go back to this moment and try another move."
	UiKit.style_button(b, UiText.fs(12))
	b.custom_minimum_size = Vector2(112, 62)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	b.pressed.connect(replay.bind(int(x["n"]) - 1))
	h.add_child(b)
	_again.append(b)

func _side(p: Control) -> void:
	var sc := ScrollContainer.new()
	sc.position = SIDE.position
	sc.size = SIDE.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	var w := SIDE.size.x - 12
	var found: Dictionary = talk.pattern()
	_text(v, tr("One pattern"), Vector2.ZERO, w, 12, MUTED)
	_text(v, str(found["text"]), Vector2.ZERO, w, 14, INK)
	if not (found["turns"] as Array).is_empty():
		_text(v, tr("Look at turn %s" if (found["turns"] as Array).size() == 1 else "Look at turns %s") % _few(found["turns"].map(talk.shown)), Vector2.ZERO, w, 12, MUTED)
	_gap(v)
	_text(v, tr("What %s needed") % talk.enc.display_name, Vector2.ZERO, w, 12, MUTED)
	_text(v, str(talk.enc.target_concept), Vector2.ZERO, w, 14, INK)
	_gap(v)
	_text(v, tr("Ways that work with %s") % talk.enc.display_name, Vector2.ZERO, w, 12, MUTED)
	for path in talk.enc._pj.paths:
		var steps: Array = (path["steps"] as Array).map(func(st): return tr(" or ").join((st as Array).map(func(t): return tr(str(t).capitalize()))))
		_text(v, tr(str(path.get("label", ""))), Vector2.ZERO, w, 14, INK)
		_text(v, tr(", then ").join(steps), Vector2.ZERO, w, 12, NEXT)

func _gap(v: Control) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = 8
	v.add_child(c)

func replay(i: int) -> void:
	if _replay != null:
		return
	_replay = MomentReplay.new()
	add_child(_replay)
	_replay.open(talk, talk.turns[i])
	_replay.closed.connect(func():
		_replay.queue_free()
		_replay = null
		_again[i].grab_focus())

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and _replay == null:
		closed.emit()
		get_viewport().set_input_as_handled()

## The turns behind the pattern; a long talk names the first ones only.
static func _few(turns: Array) -> String:
	var t := ", ".join(turns.slice(0, 8).map(func(n): return str(n)))
	return t if turns.size() <= 8 else t + " ..."
