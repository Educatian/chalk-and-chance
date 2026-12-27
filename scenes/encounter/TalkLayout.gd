extends RefCounted
## Makes room for the words in a one-to-one talk. The coach strip and the student's page keep their
## place while the text is short. A longer line grows its box upwards (the move row below never
## moves), the set slides up behind it, and only text that still does not fit is set smaller.
## Final pixels; layout only: it never changes what is said.

const FLOOR := 384.0           # the bottom of the coach strip, just above the move row
const COACH_ONE := 44.0        # the strip with its result line and one line from Coach Vee
const GAP := 2.0
const LINE_BASE := Rect2(48, 242, 864, 96)
const PAD := Vector2(14, 12)   # above and below the student's words
const TOP := 186.0             # the student's page never climbs over their face
const TOP_WITH_ITEMS := 218.0  # nor over the item buttons
const STAGE_RISE := 26.0

var speech: Control
var strip: Control
var tab: Control
var need: Label
var bubble: Control
var dialogue: Label
var coach: Label
var result: Label
var chip: Label
var vee: Control
var stage: Control
var has_items := false
var strip_top := 0.0           # new edition: the coach strip stops growing here, so the paper beside it keeps its room
var on_fit := Callable()
var _sizes := {}
var _home := {}

func setup(nodes: Dictionary) -> void:
	for k in nodes:
		set(k, nodes[k])
	for l in [dialogue, coach]:
		_sizes[l] = l.get_theme_font_size("font_size")
	for c in [tab, need, chip, result, vee]:
		_home[c] = c.position.y

func fit() -> void:
	for l in _sizes:
		l.add_theme_font_size_override("font_size", _sizes[l])
	var top := TOP_WITH_ITEMS if has_items else TOP
	var said := _height(dialogue)
	var tip := _height(coach)
	for i in 12:
		var tall := FLOOR - COACH_ONE - _extra(tip) < strip_top
		if not tall and FLOOR - COACH_ONE - _extra(tip) - GAP - _page(said) >= top:
			break
		# whichever takes more room gives a pixel
		var l := dialogue if said > tip and not tall else coach
		l.add_theme_font_size_override("font_size", maxi(12, l.get_theme_font_size("font_size") - 1))
		said = _height(dialogue)
		tip = _height(coach)
	var extra := _extra(tip)
	var bottom := FLOOR - COACH_ONE - extra - GAP
	var y := minf(LINE_BASE.position.y, bottom - _page(said))
	_box(strip, FLOOR - COACH_ONE - extra, COACH_ONE + extra)
	_box(speech, y, bottom - y)
	_box(bubble, y, bottom - y)
	_box(dialogue, y + PAD.x, bottom - y - PAD.x - PAD.y)
	_box(coach, FLOOR - COACH_ONE + 2.0 - extra + _under(), maxf(18.0, tip))
	var rise := LINE_BASE.position.y - y
	for c in [tab, need]:
		c.position.y = _home[c] - rise
	for c in [chip, result]:
		c.position.y = _home[c] - extra
	vee.position.y = _home[vee] - extra * 0.5
	stage.position.y = -minf(rise, STAGE_RISE)
	var half := func(r: Rect2) -> Rect2: return Rect2(r.position * 0.5, r.size * 0.5)
	dialogue.set_meta("qa_container_rect", half.call(Rect2(bubble.position, bubble.size)))
	dialogue.set_meta("qa_text_rect", half.call(Rect2(dialogue.position, dialogue.size)))
	if on_fit.is_valid():
		on_fit.call()

func _page(said: float) -> float:
	return maxf(54.0, said + PAD.x + PAD.y)

## How much taller the strip gets: its result line and everything Coach Vee says under it.
func _extra(tip: float) -> float:
	return maxf(0.0, _under() + tip - 39.0)

func _under() -> float:
	return maxf(19.0, float(result.get_line_height()) - 2.0)

func _box(c: Control, y: float, h: float) -> void:
	c.position.y = roundf(y)
	c.size.y = roundf(h)

## The room all of a label's words take, whatever part of them has been revealed so far.
func _height(l: Label) -> float:
	if not l.visible or l.text == "":
		return 0.0
	var shown := l.visible_characters
	l.visible_characters = -1
	var h := float(l.get_line_count()) * float(l.get_line_height() + l.get_theme_constant("line_spacing"))
	l.visible_characters = shown
	return h
