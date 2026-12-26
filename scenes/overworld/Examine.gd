extends RefCounted
## Small looks at the room (Z on furniture or a wall). Flavour only: nothing here touches the
## lesson, hints at a move, locks the controls or is logged beyond the interact key press that
## was already recorded.
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const T := 32

const LINES := {
	"board": "Today's work is up. Someone drew a tiny smiley in the corner.",
	"door": "The door to the hall. The bell will let you know when.",
	"clock": "The clock runs two minutes fast. Everyone knows.",
	"coats": "Coats and one lost mitten. It has been here since October.",
	"poster": "A class poster. The corners are held up with a lot of tape.",
	"window": "Sun on the sill. The big tree is a good place to rest your eyes.",
	"fish": "Two fish. The class voted on their names: Pencil and Eraser.",
	"plant": "A plant with a name tag and a watering chart.",
	"radiator": "The radiator ticks when it warms up.",
	"cork": "Student work, pinned up. Every paper has a name on it.",
	"hall": "You can hear another class walking past.",
	"books": "The class library. The space books are always checked out.",
	"globe": "A globe. It has been spun many, many times.",
	"bins": "Supply bins. Markers with their caps on. A small miracle.",
	"pet": "The hamster is asleep in its wheel.",
	"sink": "The sink. Paint in three colors that will not come off.",
	"teacher": "Your desk. Coffee, a laptop, and a stack of things to read.",
	"desk": "An empty desk. The chair is pushed in.",
}

static func line_for(tile: Vector2i, seats: Array, walls: Dictionary, style: String) -> String:
	if tile == Vector2i(2, 2) or tile == Vector2i(3, 2):
		return LINES["teacher"]
	if seats.has(tile):
		return LINES["desk"]
	if not walls.has(tile):
		return ""
	if tile.y == 0:
		if tile.x == 1:
			return LINES["door"]
		if tile.x >= (9 if style == "us" else 8) and tile.x <= (14 if style == "us" else 17):
			return LINES["board"]
		if tile.x == 20:
			return LINES["clock"]
		return LINES["coats"] if tile.x > 20 else LINES["poster"]
	if tile.x == 0:
		if tile.y in [7, 8]:
			return LINES["fish"]
		return LINES["window"] if tile.y % 3 != 1 else (LINES["plant"] if tile.y > 3 else LINES["radiator"])
	if tile.x >= 23:
		if tile.y in [2, 3, 4]:
			return LINES["cork"]
		if tile.y in [5, 6]:
			return LINES["hall"]
		return LINES["globe"] if tile.y == 7 else LINES["books"]
	if tile.y >= 12:
		var slot := int((tile.x * T - 6) / 40.0) % 19
		if slot == 3:
			return LINES["pet"]
		return LINES["sink"] if slot == 16 else LINES["bins"]
	return ""

static func show(room: Node2D, tile: Vector2i, text: String) -> void:
	var old := room.get_node_or_null("ExamineNote")
	if old != null:
		old.name = "ExamineOld"
		old.queue_free()
	var p := UiKit.panel("paper")
	p.name = "ExamineNote"
	p.z_index = 40
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiText.fs(14))
	l.add_theme_color_override("font_color", Color("221a2c"))
	l.position = Vector2(12, 8)
	l.size = Vector2(236, 20)
	p.add_child(l)
	room.add_child(p)
	l.size.y = l.get_line_count() * l.get_line_height() + 4
	p.size = Vector2(260, l.size.y + 20)
	var at := Vector2(tile * T) + Vector2(T * 0.5 - 130, -p.size.y - 8 if tile.y > 4 else T + 10)
	p.position = at.clamp(Vector2(-40, -28), Vector2(24 * T - 220, 13 * T - p.size.y - 6))
	Juice.pop_in(p)
	var tw := p.create_tween()
	tw.tween_interval(1.4 + text.length() * 0.035)
	tw.tween_property(p, "modulate:a", 0.0, 0.2)
	tw.tween_callback(p.queue_free)
