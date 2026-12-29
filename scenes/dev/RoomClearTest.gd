extends Node
## Names, talk bubbles, check marks and drift bars in the classroom must not sit on one another, nor on the
## next row's heads. Every room lesson, English and Korean, both text sizes, everyone already heard.
const Edition = preload("res://scripts/Edition.gd")
const Art = preload("res://scripts/Art.gd")
const UiText = preload("res://scripts/UiText.gd")
const ROOMS := ["discussion_fractions", "independent_fractions", "group_work_fractions", "custom_comparing_decimals", "science_force_motion", "reading_main_idea", "culturally_responsive_intro"]
const SPARE := 1.0          # a pixel of outline may touch

func _ready() -> void:
	var bad := 0
	var show := "--show" in OS.get_cmdline_user_args()
	Edition.force(true)
	LLMClient.use_stub = true
	Telemetry._net = false
	for large in [false, true]:
		GameState.settings["large_text"] = large
		UiText.apply_text_scale()
		for lang in ["en", "ko"]:
			GameState.set_language(lang)
			for id in ROOMS:
				Game.current_scenario_id = id
				Game.clear_lesson()
				Game.start_lesson(id, 300.0)
				var all := {}
				for r in load("res://scripts/Content.gd").json("res://data/scenarios/%s.json" % id).get("roster", []):
					all[str(r["id"])] = 1
				Game.lesson["voiced"] = all
				var room: Node2D = load("res://scenes/overworld/Overworld.tscn").instantiate()
				add_child(room)
				await get_tree().process_frame
				var hits := _hits(room)
				bad += hits.size()
				if show or not hits.is_empty():
					print("%s %s%s: %d overlaps %s" % [id, lang, " large" if large else "", hits.size(), hits.slice(0, 40 if show else 4)])
				room.queue_free()
				await get_tree().process_frame
	print("ROOM CLEAR TEST: %s (%d overlaps)" % ["PASS" if bad == 0 else "FAIL", bad])
	get_tree().quit(0 if bad == 0 else 1)

func _hits(room: Node2D) -> Array:
	var parts: Array = []       # [student, kind, rect]
	for tile in room._npcs:
		var n: Dictionary = room._npcs[tile]
		var node: Node2D = n["node"]
		for c in node.get_children():
			var r := Rect2()
			var kind := ""
			if c is Label and c.text == n["display_name"]:
				kind = "name"
				var f: Font = c.get_theme_font("font")
				var fs: int = c.get_theme_font_size("font_size")
				var w := f.get_string_size(c.get_parent().atr(c.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var top: float = c.position.y + f.get_ascent(fs) - fs * 0.78
				r = Rect2(c.position.x + (c.size.x - w) * 0.5, top, w, fs * 0.98)
			elif c.name == "Heard":
				kind = "tick"
				r = Rect2(c.position, (c.texture as Texture2D).get_size() * c.scale if c.size == Vector2.ZERO else c.size * c.scale)
			elif c is Sprite2D and c.hframes == 2:
				kind = "bubble"
				var b := Art.opaque_bounds(c.texture, Rect2i(0, 0, c.texture.get_width() / 2, c.texture.get_height()))
				r = Rect2(c.position + Vector2(b.position) * c.scale - Vector2(0, 3), Vector2(b.size) * c.scale + Vector2(0, 3))
			elif c is ColorRect and c.size.x == 6.0:
				kind = "bar"
				r = Rect2(c.position, c.size)
			elif c is AnimatedSprite2D:
				kind = "body"
				var at: AtlasTexture = c.sprite_frames.get_frame_texture("focused", 0)
				var o := Art.opaque_bounds(at.atlas, Rect2i(at.region))
				r = Rect2(c.position + Vector2(o.position) * c.scale, Vector2(o.size) * c.scale)
				r.size.y = minf(r.size.y, 24.0)      # the head: the desk hides the rest
			if kind != "":
				r.position += node.position
				parts.append([n["display_name"], kind, r])
	var out: Array = []
	for i in parts.size():
		for j in range(i + 1, parts.size()):
			var a: Array = parts[i]
			var b: Array = parts[j]
			var over: Rect2 = (a[2] as Rect2).intersection(b[2])
			if over.size.x > SPARE and over.size.y > SPARE and not (a[1] == "body" and b[1] == "body"):
				out.append("%s %s/%s %s %dx%d" % [a[0], a[1], b[0], b[1], roundi(over.size.x), roundi(over.size.y)])
	return out
