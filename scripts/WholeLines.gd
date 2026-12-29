extends RefCounted
## Coach Vee's words are never cut off. Layout only (final pixels): it never changes what is said.
## board(): the two plates under the crisis scene share one space; the one with more to say takes room
## from the other, then the letters of all three get a little smaller, and only the longest text grows upwards.
## shrink(): one label in a box that cannot grow.

const LEAST := 12
const TOP := 328.0             # the student's plate
const FLOOR := 456.0           # the bottom of the coach plate, just above the moves
const STRIP := 48.0            # result line and one line from Coach Vee
const TALK_PAD := 20.0
const STRIP_PAD := 8.0

static func height(l: Label) -> float:
	if l.text == "" or not l.visible:
		return 0.0
	return float(l.get_line_count()) * float(l.get_line_height() + l.get_theme_constant("line_spacing"))

static func shrink(l: Label, room: float, least := LEAST) -> void:
	if not l.has_meta("own_size"):
		l.set_meta("own_size", l.get_theme_font_size("font_size"))
	var fs := int(l.get_meta("own_size"))
	l.add_theme_font_size_override("font_size", fs)
	while fs > least and height(l) > room:
		fs -= 1
		l.add_theme_font_size_override("font_size", fs)

## n: talk, bubble, strip (plates), dialogue, result, coach, chip.
static func board(n: Dictionary) -> void:
	var words: Array = [n["dialogue"], n["coach"], n["result"]]
	for l in words:
		shrink(l, INF)
	var room := FLOOR - TOP
	for i in 30:
		if _talk(n) + _strip(n) <= room:
			break
		var tall: Label = null
		var most := 0.0
		for l in words:                                   # all give evenly; the longest first
			var fs: int = l.get_theme_font_size("font_size")
			var k := fs / (18.0 if l == n["dialogue"] else 14.0) + height(l) * 0.0002
			if fs > LEAST and k > most:
				most = k
				tall = l
		if tall == null:
			break
		tall.add_theme_font_size_override("font_size", tall.get_theme_font_size("font_size") - 1)
	var strip := maxf(STRIP, _strip(n))
	var top := minf(TOP, FLOOR - strip - _talk(n))
	var edge := FLOOR - strip
	_box(n["talk"], top, edge - top)
	_box(n["bubble"], top + 2.0, edge - top)
	_box(n["dialogue"], top + 11.0, edge - top - TALK_PAD)
	var said: Label = n["dialogue"]                        # what UILayoutAudit measures, in authored pixels
	said.set_meta("qa_container_rect", Rect2(n["bubble"].position * 0.5, n["bubble"].size * 0.5))
	said.set_meta("qa_text_rect", Rect2(said.position * 0.5, said.size * 0.5))
	_box(n["strip"], edge, strip)
	(n["chip"] as Control).position.y = edge + 4.0
	var under := maxf(18.0, height(n["result"]))
	_box(n["result"], edge + 4.0, under)
	_box(n["coach"], edge + 4.0 + under, maxf(20.0, height(n["coach"])))

static func _talk(n: Dictionary) -> float:
	return height(n["dialogue"]) + TALK_PAD

static func _strip(n: Dictionary) -> float:
	return maxf(18.0, height(n["result"])) + height(n["coach"]) + STRIP_PAD

static func _box(c: Control, y: float, h: float) -> void:
	c.position.y = roundf(y)
	c.size.y = roundf(h)

## Did any words or widths change since the last fit?
static func changed(labels: Array, seen: Array) -> bool:
	var now := labels.map(func(l): return [l.text, l.size.x, l.visible, TranslationServer.get_locale()])
	if now == seen:
		return false
	seen.assign(now)
	return true
