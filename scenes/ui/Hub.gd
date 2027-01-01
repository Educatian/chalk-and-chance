extends Control
const Content = preload("res://scripts/Content.gd")
const BrandLogo = preload("res://scripts/BrandLogo.gd")
const UiText = preload("res://scripts/UiText.gd")
## Mission-select hub. Lists the scenarios from Game.SCENARIOS (reading each JSON for its
## title/badge), shows which badges are earned, and routes to the chosen scenario.

const Art = preload("res://scripts/Art.gd")
const PixelUi = preload("res://scripts/PixelUi.gd")
const HubReports = preload("res://scenes/ui/HubReports.gd")
const HubTraceText = preload("res://scenes/ui/HubTraceText.gd")
const Hands = preload("res://scripts/Hands.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const HubUi = preload("res://scenes/ui/HubUi.gd")
const RealLines = preload("res://scripts/realclass/Lines.gd")
const Narrative = preload("res://scripts/Narrative.gd")
const Edition = preload("res://scripts/Edition.gd")

const BadgeMoment = preload("res://scenes/ui/BadgeMoment.gd")
const Hallway = preload("res://scenes/ui/Hallway.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const Crisp = preload("res://scripts/Crisp.gd")
var _hall: Control = null
var _near_box: VBoxContainer = null
var _near_action := Callable()

const TAG_STEP := 87.0

func _ready() -> void:
	_build()
	_celebrate()

## Back from a lesson with something new on the lanyard: give it its moment.
func _celebrate() -> void:
	var news := BadgeMoment.take_news()
	var got: Array = news["badges"]
	if got.is_empty() and int(news["level"]) == 0:
		return
	var id := str(got.back()) if not got.is_empty() else ""
	var m := BadgeMoment.new()
	add_child(m)
	if id != "":
		m.build(id, tr("%s badge") % _badge_name(id), tr(_badge_desc(id)) if TranslationServer.get_locale().begins_with("ko") else _badge_desc(id).left(1).to_upper() + _badge_desc(id).substr(1) + ".", int(news["level"]))
	else:
		m.build("", "LEVEL UP REWARDS", GameState.teacher_profile_label(), int(news["level"]))

func setup(_data: Dictionary) -> void:
	pass

func _build() -> void:
	var vp := get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks on the floor walk
	_hall = Hallway.new()
	add_child(_hall)
	_hall.build(_door_plan())
	_hall.near_changed.connect(_show_near)
	_hall.used.connect(_use_station)

	# Readouts hang over the hallway ceiling: who you are on the left, the menus on the right.
	load("res://scripts/Edition.gd").add_sign(self, Vector2(10, 52), "New edition")
	var plate := UiKit.panel("plate")
	plate.position = Vector2(6, 4)
	plate.size = Vector2(330, 46)
	add_child(plate)
	var lv := Label.new()
	lv.text = "Lv %d" % GameState.teacher_level
	lv.position = Vector2(16, 6)
	lv.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	lv.add_theme_font_size_override("font_size", UiText.fs(18))
	lv.add_theme_color_override("font_color", Color("ffd34e"))
	lv.tooltip_text = "Your level. %d more XP to the next upgrade point." % GameState.xp_to_next_level()
	lv.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(lv)
	var xp_bg := Panel.new()
	xp_bg.add_theme_stylebox_override("panel", UiKit.trough())
	xp_bg.position = Vector2(76, 11)
	xp_bg.size = Vector2(104, 12)
	xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(xp_bg)
	var xp_fill := ColorRect.new()
	xp_fill.position = Vector2(78, 13)
	xp_fill.size = Vector2(100.0 * GameState.level_progress(), 8)
	xp_fill.color = Color("5fbf6a")
	xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(xp_fill)
	var xp_txt := Label.new()
	xp_txt.text = "%d / %d XP" % [GameState.teacher_xp - GameState.xp_for_level(GameState.teacher_level), GameState.xp_for_level(GameState.teacher_level + 1) - GameState.xp_for_level(GameState.teacher_level)]      # this level, like the bar
	if GameState.upgrade_points > 0:
		var pts := tr("%d upgrade point") if GameState.upgrade_points == 1 else tr("%d upgrade points")
		xp_txt.text = pts % GameState.upgrade_points
	xp_txt.position = Vector2(188, 7)
	xp_txt.size = Vector2(142, 18)
	xp_txt.clip_text = true
	xp_txt.add_theme_font_size_override("font_size", UiText.fs(12))
	xp_txt.add_theme_color_override("font_color", Color("ffd34e") if GameState.upgrade_points > 0 else Color("d5dedb"))
	add_child(xp_txt)

	var earned_n := 0
	for b0 in BadgeMoment.ORDER:
		if GameState.has_badge(b0):
			earned_n += 1
	var bcap := Label.new()
	bcap.text = "Badges %d/%d" % [earned_n, BadgeMoment.ORDER.size()]
	bcap.position = Vector2(16, 28)
	bcap.size = Vector2(100, 18)
	bcap.add_theme_font_size_override("font_size", UiText.fs(12))
	bcap.add_theme_color_override("font_color", Color("d5dedb"))
	add_child(bcap)
	var bx := 188.0
	for bid in BadgeMoment.ORDER:
		var got := GameState.has_badge(bid)
		var icon := TextureRect.new()
		icon.texture = Art.tex("res://assets/ui/badge_%s.png" % bid)
		icon.position = Vector2(bx, 25)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.modulate = Color.WHITE if got else Color(0.62, 0.72, 0.74, 0.62)
		icon.tooltip_text = "%s badge: %s%s" % [_badge_name(bid), _badge_desc(bid), "" if got else "  (not earned yet)"]
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(icon)
		icon.size = Vector2(20, 20)
		bx += 22.4

	var commands := [
		["Schedule", _open_schedule, "Every mission on one page."],
		["Skills", _open_evidence_journal, "How each skill is going, from the moves you've made."],
		["Upgrade", _open_upgrades_or_explain, "Spend the points you get when you level up."],
		["Profile", null, ""],
		["Items", _open_items, "Pick what to bring to class."],
		["Board", _open_leaderboard, "Past runs and reports."],
		["Settings", _open_settings, "Audio, text size, motion, classroom look."],
	]
	var cx := vp.x - 16.0 - commands.size() * TAG_STEP      # Profile's tag is 12 wider: it carries a name
	var menu_end := 0.0
	for c in commands:
		var b := Button.new()
		b.position = Vector2(cx, 4)
		var wide: float = TAG_STEP - 2.0 + (12.0 if str(c[0]) == "Profile" else 0.0)
		b.size = Vector2(wide, HubUi.TAP)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", UiText.fs(12))
		HubUi.apply_button_style(b)
		b.icon = load("res://assets/v3/ui/tag_%s.png" % str(c[0]).to_lower())
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("v_separation", 0)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if str(c[0]) == "Profile":
			_refresh_profile_button(b)
			b.add_theme_font_size_override("font_size", UiText.fs(11))
			for st in ["normal", "hover", "pressed", "focus"]:      # the longest name needs the whole width
				var box := b.get_theme_stylebox(st).duplicate()
				box.content_margin_left = 1.0
				box.content_margin_right = 1.0
				b.add_theme_stylebox_override(st, box)
			UiKit.fit_text(b, wide - 6.0, UiText.fs(11))
			b.tooltip_text = "%s\n%s\nClick to choose a profile." % [GameState.teacher_profile_label(), GameState.teacher_profile_mechanic_text()]
			b.pressed.connect(func():
				if _overlay_open():
					return
				_open_profile_picker()
			)
		else:
			b.text = str(c[0])
			b.tooltip_text = str(c[2])
			var cmd_cb: Callable = c[1]
			b.pressed.connect(func():
				if _overlay_open():
					return
				cmd_cb.call()
			)
		add_child(b)
		b.size = Vector2(wide, HubUi.TAP)
		menu_end = maxf(menu_end, b.position.y + maxf(b.size.y, b.get_combined_minimum_size().y))
		cx += wide + 2.0
	_hall.hang_signs(maxf(menu_end, 80.0) + 12.0)
	if not GameState.equipped_item_ids().is_empty():
		_draw_equipped_items(Vector2(16, 53))      # under your own plate, clear of the room names

	# Coach Vee walks with you: one line of advice, in the same place she speaks in a lesson.
	var strip := UiKit.panel("plate")
	strip.position = Vector2(vp.x * 0.5 - 380.0, 342)
	strip.size = Vector2(760, 46)
	add_child(strip)
	var vee := TextureRect.new()
	vee.texture = Art.tex("res://assets/portraits/coach_vee_neutral.png")
	vee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vee.position = strip.position + Vector2(4, -20)
	vee.size = Vector2(56, 60)
	vee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Crisp.on(vee)
	add_child(vee)
	var coach := Label.new()
	coach.text = "Coach Vee:  " + Game.practice_recommendation()
	coach.position = strip.position + Vector2(66, 1)
	coach.custom_minimum_size = Vector2(686, 0)   # a wrapping label needs its width first
	coach.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach.add_theme_constant_override("line_spacing", -3)
	coach.add_theme_font_size_override("font_size", UiText.fs(14))
	coach.add_theme_color_override("font_color", Color("a8d8b0"))
	coach.tooltip_text = Game.practice_recommendation()
	coach.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(coach)
	coach.size = Vector2(686, 44)   # after the font resolves, or the label clamps wider

	_near_box = VBoxContainer.new()
	# Larger text needs a taller card; it grows upward over the floor, with the advice above it.
	var lift := 30.0 if GameState.ui_font_delta() > 0 else 0.0
	for n in [strip, vee, coach]:
		n.position.y -= lift
	_first_page_button(390.0 - lift)
	_near_box.position = Vector2(vp.x * 0.5 - 400.0, 394.0 - lift)
	_near_box.custom_minimum_size = Vector2(800, 0)
	add_child(_near_box)
	_show_near(_hall.near)

## Back out to the first page. Only there can the other game, the class sign-in or the real classroom be
## chosen. Nothing is lost by leaving. A signed-in student has nothing to choose there, so no button.
func _first_page_button(foot: float) -> void:
	if not Auth.configured() or Auth.signed_in():
		return
	var b := Button.new()
	b.name = "FirstPage"
	b.text = "First page"
	b.tooltip_text = "Back to the first page. Everything you've done is kept."
	b.icon = load("res://assets/v3/ui/tag_front.png")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("v_separation", 0)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_size_override("font_size", UiText.fs(12))
	HubUi.apply_button_style(b)
	b.pressed.connect(func():
		if _overlay_open():
			return
		SceneRouter.change_scene("res://scenes/ui/Login.tscn"))
	add_child(b)
	b.size = Vector2(88, HubUi.TAP)
	b.position = Vector2(6, foot - b.get_combined_minimum_size().y)      # beside the advice, above the card

## One door per mission: open lessons first, then locked ones. A new badge moves its door forward.
func _door_plan() -> Array:
	var ids: Array = []                    # open lessons first, then locked ones, as the list always was
	var shut: Array = []
	for sid in _scenario_ids():
		var req := str(_load(sid).get("requires", ""))
		(shut if req != "" and not GameState.has_badge(req) else ids).append(sid)
	ids.append_array(shut)
	var next_id := _next_mission_id(ids)
	var out: Array = []
	for pick: String in ids:
		var cfg := _load(pick)
		var badge := str(cfg.get("badge", ""))
		var requires := str(cfg.get("requires", ""))
		var state := "open"
		if GameState.mission_cleared(pick, badge):
			state = "cleared"
		elif requires != "" and not GameState.has_badge(requires):
			state = "locked"
		elif pick == next_id:
			state = "next"
		out.append({"id": pick, "title": str(cfg.get("title", pick)).split("  -  ")[0], "badge": badge, "state": state})
	return out

func _next_mission_id(ids: Array) -> String:
	for id in ids:
		var cfg := _load(id)
		var badge := str(cfg.get("badge", ""))
		var requires := str(cfg.get("requires", ""))
		if not GameState.mission_cleared(id, badge) and (requires == "" or GameState.has_badge(requires)):
			return id
	return ""

## The card for whatever you are standing in front of.
func _show_near(st: Dictionary) -> void:
	if _near_box == null or not is_instance_valid(_near_box):
		return
	for c in _near_box.get_children():
		_near_box.remove_child(c)
		c.queue_free()
	_near_action = Callable()
	match str(st.get("kind", "")):
		"door":
			var id := str(st["id"])
			var cfg := _load(id)
			var state := str(st["state"])
			_add_mission_card(_near_box, id, cfg, state == "cleared", state == "locked", state == "next", true)
			_near_action = _open_locked_mission_notice.bind(id, cfg) if state == "locked" else _open_mission_briefing.bind(id)
		"import":
			_station_card("Planning table", "Bring in a lesson plan and rehearse it here.", "+  Import a lesson plan...", _go_import)
		"trophy":
			_station_card("Trophy case", "Five badges, one for each kind of teaching you have shown.", "Upgrade", _open_upgrades_or_explain)
		"supplies":
			_station_card("Supply shelf", "Pick what to bring to class.", "Items", _open_items)
		"board":
			_station_card("Notice board", "Past runs and reports.", "Board", _open_leaderboard)
		"vee":
			_station_card("Coach Vee", "How each skill is going, from the moves you've made.", "Skills", _open_evidence_journal)
		"chat":
			pass
		"":
			var hint := Label.new()
			hint.text = "Tap a door to open its mission. Tap the floor to walk." if InputFeel.is_touch() else "Move: arrows or WASD. Select/talk: Z, Enter, or Space."
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint.add_theme_font_size_override("font_size", UiText.fs(12))
			hint.add_theme_color_override("font_color", Color("5a4636"))
			_near_box.add_child(hint)
	if _near_box.get_child_count() > 0:
		Juice.pop_in(_near_box)

func _station_card(title: String, line: String, action: String, cb: Callable) -> void:
	_near_action = cb
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 72)
	card.add_theme_stylebox_override("panel", HubUi.card_style(false, false, false))
	_near_box.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	t.add_theme_font_size_override("font_size", UiText.fs(18))
	t.add_theme_color_override("font_color", Color("f2eedd"))
	col.add_child(t)
	var l := Label.new()
	l.text = line
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiText.fs(14))
	l.add_theme_color_override("font_color", Color("d5dedb"))
	col.add_child(l)
	var b := Button.new()
	b.text = action
	b.custom_minimum_size = Vector2(190, HubUi.TAP)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(b, true)
	b.pressed.connect(cb)
	row.add_child(b)

func _use_station(st: Dictionary) -> void:
	_show_near(st)
	if _near_action.is_valid():
		_near_action.call()

func _overlay_open() -> bool:
	for c in get_children():
		if c is Control and str(c.name).ends_with("Overlay") and not c.is_queued_for_deletion():
			return true
	return false

func _close_all_overlays() -> void:
	for c in get_children():
		if c is Control and str(c.name).ends_with("Overlay"):
			remove_child(c)
			c.queue_free()

func _process(_d: float) -> void:
	if _hall == null or not is_instance_valid(_hall):
		return
	var busy := _overlay_open()
	if _hall.paused and not busy:
		_hall.shut_doors()
	_hall.paused = busy

## In the hall the arrow keys always walk, and Z / Enter / Space uses what you stand at.
## Tab still reaches every button; an open page keeps the normal menu keys.
func _input(event: InputEvent) -> void:
	if _hall == null or not is_instance_valid(_hall) or _overlay_open() or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_left") or event.is_action("ui_right") or event.is_action("ui_up") or event.is_action("ui_down"):
		get_viewport().gui_release_focus()
	elif get_viewport().gui_get_focus_owner() == null and (event.is_action("ui_accept") or (event is InputEventKey and event.keycode == KEY_Z)):
		_hall.use(_hall.near)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if _hall == null or not is_instance_valid(_hall) or _overlay_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_hall.tap(event.position)

## Every mission on one page: the quick way for anyone who would rather pick from a list.
func _open_schedule() -> void:
	_close_all_overlays()
	var vp := get_viewport_rect().size
	var overlay := Control.new()
	overlay.name = "ScheduleOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.12, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var panel := UiKit.panel("board")
	panel.position = Vector2(30, 16)
	panel.size = Vector2(vp.x - 60, vp.y - 32)
	overlay.add_child(panel)
	var head := Label.new()
	head.text = "Schedule"
	head.position = Vector2(56, 44)
	head.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	head.add_theme_font_size_override("font_size", UiText.fs(18))
	head.add_theme_color_override("font_color", Color("ffd34e"))
	overlay.add_child(head)
	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(vp.x - 176, 26)
	close.size = Vector2(120, HubUi.TAP)
	HubUi.apply_button_style(close)
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	var real := Hands.unlogged(Button.new())     # a separate mode, not one of the missions below
	real.name = "RealClassroom"
	real.text = RealLines.say("entry")
	real.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	HubUi.apply_button_style(real)
	real.pressed.connect(func(): SceneRouter.change_scene("res://scenes/realclass/RealClass.tscn"))
	overlay.add_child(real)
	real.position = Vector2(vp.x - 176 - 306, 26)
	real.size = Vector2(296, HubUi.TAP)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.position = Vector2(50, 94)
	scroll.size = Vector2(vp.x - 100, vp.y - 126)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scroll)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(vp.x - 116, 0)
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var first: Button = null
	for d in _door_plan():
		var st := str(d["state"])
		var b := _add_mission_card(list, d["id"], _load(d["id"]), st == "cleared", st == "locked", st == "next")
		if b != null and (first == null or st == "next"):
			first = b
	var imp := Button.new()
	imp.text = "+  Import a lesson plan..."
	imp.custom_minimum_size = Vector2(0, HubUi.TAP)
	imp.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(imp)
	imp.pressed.connect(_go_import)
	list.add_child(imp)
	var hint := Label.new()
	hint.text = "Tap a door to open its mission. Tap the floor to walk." if InputFeel.is_touch() else "Move: arrows or WASD. Select/talk: Z, Enter, or Space."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", UiText.fs(14))
	hint.add_theme_color_override("font_color", Color("a8d8b0"))
	list.add_child(hint)
	await get_tree().process_frame   # the cards need their real heights before we scroll to one
	await get_tree().process_frame
	if first != null and is_instance_valid(first):
		first.grab_focus()

## ESC closes the topmost open overlay (Settings, Items, Briefing, Leaderboard, ...).
## Every overlay is a direct child Control named "*Overlay", newest on top.
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode != KEY_ESCAPE:
		return
	for i in range(get_child_count() - 1, -1, -1):
		var c := get_child(i)
		if c is Control and str(c.name).ends_with("Overlay"):
			c.queue_free()
			get_viewport().set_input_as_handled()
			return

## All scenarios found in data/scenarios/ (built-ins first in Game.SCENARIOS order, then any
## imported custom_*.json), so a lesson-plan import shows up automatically.
func _scenario_ids() -> Array:
	var found: Array = []
	for d in ["res://data/scenarios", "user://scenarios"]:
		var dir := DirAccess.open(d)
		if dir != null:
			for f in dir.get_files():
				if f.ends_with(".json") and not (f.get_basename() in found):
					found.append(f.get_basename())
	var ordered: Array = []
	for b in Game.SCENARIOS:
		if b in found:
			ordered.append(b)
			found.erase(b)
	found.sort()
	ordered.append_array(found)
	if Edition.on():                       # the doors follow the story, so "next" is the next chapter
		var place := func(id): return int(Narrative.chapter(id).get("chapter", 99)) * 100 + ordered.find(id)
		var by_story := ordered.duplicate()
		by_story.sort_custom(func(a, b): return place.call(a) < place.call(b))
		return by_story
	return ordered

func _load(id: String) -> Dictionary:
	var path := Game.scenario_path(id)
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var d = Content.localize(path, JSON.parse_string(f.get_as_text()))
			f.close()
			if typeof(d) == TYPE_DICTIONARY:
				return d
	return {"title": id}

func _choose(id: String) -> void:
	Game.current_scenario_id = id
	var cfg := _load(id)
	var mode := str(cfg.get("mode", ""))
	var next_path := "res://scenes/overworld/Overworld.tscn"
	var next_data := {}
	if mode == "gym":
		next_path = "res://scenes/encounter/GymEncounter.tscn"
		next_data = {"scenario": cfg}
	elif mode == "lecture":
		next_path = "res://scenes/encounter/LectureScene.tscn"
		next_data = {"scenario": cfg}
	# Story chapter intro first, when this mission has one and cinematics are on.
	if bool(GameState.get_setting("cinematics", true)) and Narrative.has_intro(id):
		SceneRouter.change_scene("res://scenes/cinematic/MissionCinematic.tscn", {
			"scenario": cfg, "next_path": next_path, "next_data": next_data,
		})
	else:
		SceneRouter.change_scene(next_path, next_data)

func _open_mission_briefing(id: String) -> void:
	_close_all_overlays()
	var cfg := _load(id)
	var fd := GameState.ui_font_delta()
	var vp := get_viewport_rect().size
	var overlay := Control.new()
	overlay.name = "MissionBriefingOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	# Laid out on the 960 page, centred on wider screens.
	var ox := floorf((vp.x - 960.0) * 0.5)
	var panel := Panel.new()
	panel.position = Vector2(ox + 50, 14)
	panel.size = Vector2(860, 512)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = str(cfg.get("title", id))
	title.position = Vector2(ox + 80, 34)
	title.size = Vector2(800, 28)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(18))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)
	var badge := Label.new()
	badge.text = _mission_meta(cfg)
	badge.position = Vector2(ox + 80, 62)
	badge.size = Vector2(800, 22)
	badge.clip_text = true
	badge.add_theme_font_size_override("font_size", UiText.fs(12))
	badge.add_theme_color_override("font_color", Color(0.70, 0.82, 0.94))
	overlay.add_child(badge)

	# A snapshot of the room itself, taped to the page.
	var frame := ColorRect.new()
	frame.position = Vector2(ox + 76, 90)
	frame.size = Vector2(388, 194)
	frame.color = Color("fffaf0")
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(frame)
	var image := TextureRect.new()
	image.position = Vector2(ox + 82, 96)
	image.size = Vector2(376, 182)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture = Art.tex(Art.scenario_backdrop_path(cfg, id, false))   # the mission's own room, current look
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Crisp.on(image)
	overlay.add_child(image)

	var reward := Label.new()
	reward.text = _mission_reward_text(str(cfg.get("badge", "")), false)
	if Edition.on() and GameState.has_badge(str(cfg.get("badge", ""))):      # XP and items come with a badge, once
		reward.text = "You already have this badge. Play for a better grade."
	reward.position = Vector2(ox + 80, 286)
	reward.size = Vector2(384, 22)
	reward.clip_text = true
	reward.add_theme_font_size_override("font_size", UiText.fs(12))
	reward.add_theme_color_override("font_color", Color(0.96, 0.86, 0.50))
	overlay.add_child(reward)

	_add_brief_label(overlay, "CASE", str(cfg.get("story_hook", "")), Vector2(ox + 488, 90), Vector2(392, 96), Color(0.92, 0.92, 0.92))
	_add_brief_label(overlay, "SUCCESS", _brief_objectives_text(cfg), Vector2(ox + 488, 188), Vector2(392, 98), Color(0.92, 0.92, 0.92))
	var scored_raw := tr(Game.scenario_edge_label(cfg)).trim_prefix("Scored: ").trim_prefix("채점: ").strip_edges()
	var scored_txt := (scored_raw.left(1).to_upper() + scored_raw.substr(1)) if scored_raw != "" else ""
	_add_brief_label(overlay, "SCORED ON", scored_txt, Vector2(ox + 488, 288), Vector2(392, 84), Color(0.92, 0.92, 0.92))
	_add_brief_label(overlay, "DIFFICULTY", _scenario_adaptive_text(cfg), Vector2(ox + 80, 309), Vector2(384, 68), Color(0.92, 0.92, 0.92))

	# Coach Vee's first word before you go in.
	var note := UiKit.panel("speech")
	note.name = "CoachNote"
	note.set_meta("no_tape", true)
	note.position = Vector2(ox + 140, 380)
	note.size = Vector2(740, 64)
	overlay.add_child(note)
	var vee := TextureRect.new()
	vee.texture = Art.tex("res://assets/portraits/coach_vee_warm.png")
	vee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vee.position = Vector2(ox + 72, 378)
	vee.size = Vector2(66, 66)
	vee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Crisp.on(vee)
	overlay.add_child(vee)
	_add_brief_label(overlay, "FIRST MOVE", _mission_first_move(cfg), Vector2(ox + 156, 387), Vector2(710, 52), Color(0.92, 0.92, 0.92))

	var back := Button.new()
	back.text = "Back"
	back.position = Vector2(ox + 80, 450)
	back.size = Vector2(160, HubUi.TAP)
	back.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(back)
	back.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(back)

	var start := Button.new()
	start.text = "Start rehearsal"
	start.position = Vector2(ox + 620, 450)
	start.size = Vector2(260, HubUi.TAP)
	start.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(start, true)
	start.pressed.connect(func():
		overlay.queue_free()
		_choose(id)
	)
	overlay.add_child(start)
	HubUi.paper_page(overlay, false)
	note.add_theme_stylebox_override("panel", UiKit.speech())
	frame.color = Color("fffaf0")
	start.grab_focus()

func _add_brief_label(parent: Control, head: String, body: String, pos: Vector2, size: Vector2, color: Color) -> void:
	var h := Label.new()
	h.text = head
	h.position = pos
	h.size = Vector2(size.x, 18)
	h.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	h.add_theme_font_size_override("font_size", UiText.fs(12))
	h.add_theme_color_override("font_color", Color("e87058"))
	parent.add_child(h)
	var label := Label.new()
	label.text = tr(body)
	label.position = pos + Vector2(0, 18)
	label.custom_minimum_size = Vector2(size.x, 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_constant_override("line_spacing", -1)
	label.add_theme_font_size_override("font_size", UiText.fs(14))
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	label.size = Vector2(size.x, size.y - 18)

func _wrap_words(text: String, max_chars: int) -> String:
	text = tr(text)   # translate before the line breaks go in, or no key can match
	if TranslationServer.get_locale().begins_with("ko"):
		max_chars = maxi(8, max_chars / 2)   # Hangul is about twice as wide as Latin
	var out: Array = []
	var line := ""
	for raw in text.replace("  |  ", " | ").split(" "):
		var word := str(raw)
		if word == "":
			continue
		if line != "" and line.length() + 1 + word.length() > max_chars:
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		out.append(line)
	return "\n".join(out)

func _brief_objectives_text(cfg: Dictionary) -> String:
	var objectives: Array = cfg.get("objectives", [])
	if objectives.is_empty():
		return "Reach every student without losing the room."
	var labels: Array = []
	for o in objectives.slice(0, 5 if Edition.on() else 3):
		if typeof(o) == TYPE_DICTIONARY and str(o.get("label", "")) != "":
			labels.append(UiText.goal(o))
	return "  |  ".join(labels)

func _mission_first_move(cfg: Dictionary) -> String:
	var fmt := str(cfg.get("format", "discussion"))
	match fmt:
		"lecture":
			return "Present a short chunk. Pause. Then Question a highlighted student before going on."
		"group_work":
			return "Sit with one table and hear what they think. Then get a quiet kid talking."
		"independent":
			return "Get up and walk. Stand near whoever's drifting, then talk to them quietly."
	return "Look at their paper and their face first. Then ask, wait, or say their idea back."

func _scenario_skill_focus(cfg: Dictionary) -> Array:
	var mode := str(cfg.get("mode", ""))
	var fmt := str(cfg.get("format", ""))
	var badge := str(cfg.get("badge", ""))
	if mode == "lecture" or fmt == "lecture":
		return ["formative_check", "wait_time", "restraint"]
	if mode == "gym":
		return ["elicit_reasoning", "extend_thinking", "revoicing", "behavior_mgmt", "wait_time"]
	if fmt == "group_work" or badge == "balance":
		return ["group_monitoring", "formative_check", "status_treatment"]
	if badge == "bridge":
		return ["funds_of_knowledge", "behavior_mgmt", "wait_time"]
	return ["wait_time", "elicit_reasoning", "behavior_mgmt"]

func _scenario_adaptive_text(cfg: Dictionary) -> String:
	var d := Game.adaptive_difficulty(_scenario_skill_focus(cfg))
	var p := int(round(float(d.get("prob", 0.5)) * 100.0))
	var evidence := int(d.get("evidence", 0))
	if evidence < 3:                                     # the 50% it starts from says nothing about the player
		return tr("%s. It adjusts once you've tried moves like these.") % tr(Game.adaptive_difficulty_label(d))
	if Edition.on():
		return tr("%s. It's set from the %d moves like these you've made.") % [tr(Game.adaptive_difficulty_label(d)), evidence]
	return tr("%s. It's set from the %d moves like these you've made: about %d%% should land.") % [
		tr(Game.adaptive_difficulty_label(d)),
		evidence,
		p,
	]

func _add_mission_card(parent: VBoxContainer, id: String, cfg: Dictionary, earned: bool, locked: bool, is_next: bool, compact: bool = false) -> Button:
	# Card (plan 4.6): thumbnail of the mission's own room, status + title, a chips line,
	# one line of premise, the focus goal. Everything else lives in the briefing.
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 100 if compact else 112)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", HubUi.card_style(is_next, locked, earned))
	parent.add_child(card)

	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 0 if compact else 10)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)

	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(142, 80) if compact else Vector2(160, 90)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.texture = Art.tex(Art.scenario_backdrop_path(cfg, id, true))
	if locked:
		thumb.modulate = Color(0.45, 0.48, 0.56)
	row.add_child(thumb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	info.add_child(top)
	var chip := Label.new()
	chip.text = _mission_chip(earned, locked, is_next)
	chip.add_theme_font_size_override("font_size", UiText.fs(12))
	chip.add_theme_color_override("font_color", _mission_chip_color(earned, locked, is_next))
	top.add_child(chip)
	var title := Label.new()
	title.text = UiText.mission_name(str(cfg.get("title", id)))      # the kind of lesson is in the line below
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs((16 if compact else 18) - (3 if title.text.length() > 32 else 0)))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	top.add_child(title)

	var meta := Label.new()
	meta.text = _mission_meta(cfg)
	meta.clip_text = true
	meta.add_theme_font_size_override("font_size", UiText.fs(12))
	meta.add_theme_color_override("font_color", Color(0.70, 0.82, 0.94))
	info.add_child(meta)

	var story := Label.new()
	story.text = str(cfg.get("story_hook", ""))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.add_theme_font_size_override("font_size", UiText.fs(14))
	story.add_theme_color_override("font_color", Color(0.88, 0.88, 0.84))
	story.tooltip_text = story.text
	story.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(story)
	if compact:                   # in the hall: two lines of premise; the briefing has the rest
		story.max_lines_visible = 2
		story.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var focus := Label.new()
	focus.text = _mission_focus(cfg)
	focus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	focus.add_theme_font_size_override("font_size", UiText.fs(12))
	focus.add_theme_color_override("font_color", Color(0.66, 0.90, 0.78))
	info.add_child(focus)

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.custom_minimum_size = Vector2(124, 0)
	side.add_theme_constant_override("separation", 4)
	row.add_child(side)
	var action := Button.new()
	action.set_meta("mission", id)
	action.custom_minimum_size = Vector2(124, HubUi.TAP)
	action.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(action, is_next and not locked)
	if locked:
		action.text = "Locked"
		action.tooltip_text = "Click to see how to unlock this mission."
		action.pressed.connect(_open_locked_mission_notice.bind(id, cfg))
		var why := Label.new()
		why.text = "Earn the %s badge" % _badge_name(str(cfg.get("requires", "")))
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(124, 0)
		why.add_theme_font_size_override("font_size", UiText.fs(12))
		why.add_theme_color_override("font_color", Color(0.80, 0.84, 0.92))
		side.add_child(action)
		side.add_child(why)
	else:
		action.text = "Replay" if earned else "Start"
		action.pressed.connect(_open_mission_briefing.bind(id))
		side.add_child(action)
	return null if locked else action

func _mission_chip(earned: bool, locked: bool, is_next: bool) -> String:
	if earned:
		return "CLEARED"
	if locked:
		return "LOCKED"
	if is_next:
		return "NEXT"
	return "OPEN"

func _mission_chip_color(earned: bool, locked: bool, is_next: bool) -> Color:
	if earned:
		return Color(0.55, 0.92, 0.62)
	if locked:
		return Color(0.62, 0.68, 0.80)
	if is_next:
		return Color(0.98, 0.86, 0.42)
	return Color(0.62, 0.88, 0.95)

func _mission_meta(cfg: Dictionary) -> String:
	var mode := str(cfg.get("mode", "overworld"))
	var format := tr(str(cfg.get("format", "discussion")).replace("_", " ").capitalize())
	var roster: Array = cfg.get("roster", [])
	var seconds := int(load("res://scripts/Edition.gd").period(float(cfg.get("period_seconds", 0))))
	var time_text := "%d:%02d" % [seconds / 60, seconds % 60] if seconds > 0 else tr("boss")
	var badge := str(cfg.get("badge", ""))
	var badge_text := tr("Badge: %s") % _badge_name(badge) if badge != "" else tr("No badge")
	if mode == "gym":
		format = tr("Capstone")
	return "%s  |  %s  |  %d learners  |  %s" % [format, time_text, roster.size(), badge_text]

func _mission_focus(cfg: Dictionary) -> String:
	var objectives: Array = cfg.get("objectives", [])
	if objectives.is_empty():
		return "Focus: reach everyone without losing the room."
	var labels: Array = []
	for o in objectives.slice(0, 2):
		if typeof(o) == TYPE_DICTIONARY and str(o.get("label", "")) != "":
			labels.append(UiText.goal(o))
	return "Focus: " + "  |  ".join(labels)

func _mission_reward_text(badge: String, earned: bool) -> String:
	if badge == "":
		return "Reward: practice (no badge here)"
	var reward_bits := ["+%d XP" % GameState.badge_xp(badge)]
	var items: Dictionary = Items.BADGE_REWARDS.get(badge, {})
	for id in items.keys():
		reward_bits.append(tr("%s x%d") % [Items.short_name_for(str(id)), int(items[id])])
	return ("Collected: " if earned else "Reward: ") + ", ".join(reward_bits)

func _go_import() -> void:
	SceneRouter.change_scene("res://scenes/ui/ImportLesson.tscn")

func _open_upgrades_or_explain() -> void:
	_open_upgrades()           # also without a point: what you already have is on the shelves

func _open_locked_mission_notice(id: String, cfg: Dictionary) -> void:
	var required := str(cfg.get("requires", ""))
	_open_notice(
		"MISSION LOCKED",
		"%s opens after you earn the %s badge." % [str(cfg.get("title", id)), _badge_name(required)],
		"Clear the earlier mission first (the one where you %s)." % _badge_desc(required)
	)

func _open_notice(title_text: String, body_text: String, next_text: String) -> void:
	_close_all_overlays()
	var fd := GameState.ui_font_delta()
	var overlay := Control.new()
	overlay.name = "NoticeOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.70)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(210, 118)
	panel.size = Vector2(540, 284)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = title_text
	title.position = Vector2(242, 150)
	title.size = Vector2(476, 34)
	title.clip_text = true
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(14))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var body := Label.new()
	body.text = _wrap_words(body_text, 70)
	body.position = Vector2(242, 192)
	body.size = Vector2(476, 78)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", UiText.fs(13))
	body.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	overlay.add_child(body)

	var next := Label.new()
	next.text = _wrap_words(next_text, 70)
	next.position = Vector2(242, 276)
	next.size = Vector2(476, 44)
	next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next.add_theme_font_size_override("font_size", UiText.fs(12))
	next.add_theme_color_override("font_color", Color(0.72, 0.92, 0.78))
	overlay.add_child(next)

	var close := Button.new()
	close.text = "Got it"
	close.position = Vector2(242, 326)
	close.size = Vector2(476, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	HubUi.apply_button_style(close, true)
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.paper_page(overlay)
	close.grab_focus()

func _open_settings(stay := "") -> void:
	_close_all_overlays()
	var overlay := Control.new()
	overlay.name = "SettingsOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(108, 30)
	panel.size = Vector2(744, 480)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "SETTINGS"
	title.position = Vector2(148, 56)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(18))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var notice := Label.new()
	notice.position = Vector2(330, 50)
	notice.custom_minimum_size = Vector2(370, 0)
	notice.size = Vector2(370, 56)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_font_size_override("font_size", UiText.fs(12))
	notice.add_theme_color_override("font_color", Color(0.72, 0.82, 0.93))
	overlay.add_child(notice)
	notice.size = Vector2(370, 56)

	var options := [
		{"label": "Music", "key": "music_enabled", "on": "On", "off": "Off"},
		{"label": "Sound effects", "key": "audio_enabled", "on": "On", "off": "Off"},
		{"label": "Text size", "key": "large_text", "on": "Large", "off": "Normal"},
		{"label": "Motion, shake & flashes", "key": "reduced_motion", "on": "Reduced", "off": "Normal"},
		{"label": "Story cinematics", "key": "cinematics", "on": "On", "off": "Off"},
		{"label": "Classroom look", "key": "korean_classroom", "on": "Korea", "off": "US"},
		{"label": "Hands-on activities", "key": "hands_on", "on": "On", "off": "Off"},
	]
	var slot := 0
	for opt in options:
		var b := Button.new()
		b.position = _switch_at(slot)
		b.size = SWITCH
		if opt["key"] == Hands.KEY:
			Hands.unlogged(b)
		b.add_theme_font_size_override("font_size", UiText.fs(14))
		HubUi.apply_button_style(b)
		overlay.add_child(b)
		if str(opt["key"]) == stay:
			b.grab_focus.call_deferred()
		_refresh_setting_button(b, opt)
		b.size = SWITCH
		b.pressed.connect(func():
			var key := str(opt["key"])
			GameState.set_setting(key, not bool(GameState.get_setting(key, false)))
			_refresh_setting_button(b, opt)
			if key == "music_enabled":
				Music.apply_settings()
			if key == "large_text":
				UiText.apply_text_scale()
				for child in get_children():           # the page and the hall behind it take the new size at once
					child.queue_free()
				_build()
				_open_settings(key)
				return
			if key == "audio_enabled":
				notice.text = TTSClient.voice_status_detail()
		)
		slot += 1

	var lang := Button.new()
	lang.position = _switch_at(slot)
	lang.size = SWITCH
	lang.add_theme_font_size_override("font_size", UiText.fs(14))
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	HubUi.apply_button_style(lang)
	lang.text = "Language / 언어: %s" % ("한국어" if str(GameState.get_setting("language", "en")) == "ko" else "English")
	lang.pressed.connect(func():
		GameState.set_language("en" if str(GameState.get_setting("language", "en")) == "ko" else "ko")
		for child in get_children():
			child.queue_free()
		_build()
		_open_settings())
	_switch_face(lang, "dial")
	overlay.add_child(lang)
	lang.size = SWITCH
	slot += 1

	var voice := Button.new()
	voice.position = _switch_at(slot)
	voice.size = SWITCH
	voice.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(voice)
	voice.text = TTSClient.voice_status_label()
	voice.pressed.connect(func():
		notice.text = TTSClient.voice_status_detail()
	)
	_switch_face(voice, "dial")
	overlay.add_child(voice)
	voice.size = SWITCH
	slot += 1

	var reveal := Button.new()
	reveal.position = _switch_at(slot)
	reveal.size = SWITCH
	reveal.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(reveal)
	overlay.add_child(reveal)
	_refresh_reveal_button(reveal)
	reveal.size = SWITCH
	reveal.pressed.connect(func():
		var next := "instant" if str(GameState.get_setting("text_reveal", "typewriter")) == "typewriter" else "typewriter"
		GameState.set_setting("text_reveal", next)
		_refresh_reveal_button(reveal)
	)

	var close := Button.new()
	close.text = "Close"
	close.position = _switch_at(slot + 1) + Vector2((SWITCH.x + 340.0 - 200.0) * 0.5, 0)
	close.size = Vector2(200, SWITCH.y)
	close.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(close)
	close.pressed.connect(func():
		overlay.queue_free()
		for child in get_children():
			child.queue_free()
		_build()
	)
	overlay.add_child(close)
	HubUi.object_page(overlay, "panel")
	close.grab_focus()

const SWITCH := Vector2(328, 62)

## Two columns of switches on the wall panel.
func _switch_at(slot: int) -> Vector2:
	return Vector2(142 + (slot % 2) * 340, 112 + int(slot / 2.0) * 64)

## The lever or dial beside a setting. Words carry the state; the lever only repeats it.
func _switch_face(b: Button, face: String) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	var s: Sprite2D = b.get_node_or_null("Lever")
	if s == null:
		s = Sprite2D.new()
		s.name = "Lever"
		s.scale = Vector2(2, 2)
		s.position = Vector2(SWITCH.x - 40.0, SWITCH.y * 0.5 - 2.0)
		Crisp.on(s)
		b.add_child(s)
		for st in ["normal", "hover", "pressed"]:
			var box: StyleBoxTexture = b.get_theme_stylebox(st).duplicate()
			box.content_margin_left = 14
			box.content_margin_right = 72
			b.add_theme_stylebox_override(st, box)
	s.texture = load("res://assets/v3/ui/switch_%s.png" % face)
	UiKit.fit_text(b, SWITCH.x - 88.0, UiText.fs(14))

func _open_upgrades() -> void:
	_close_all_overlays()
	var overlay := Control.new()
	overlay.name = "UpgradeOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(150, 18)
	panel.size = Vector2(660, 500)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "LEVEL UP REWARDS"
	title.position = Vector2(196, 84)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(17))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var points := Label.new()
	points.text = "Upgrade Points: %d" % GameState.upgrade_points if GameState.upgrade_points > 0 else "No points right now. Clear a mission to level up and earn one."
	points.position = Vector2(196, 114)
	points.size = Vector2(440, 22)
	points.add_theme_font_size_override("font_size", UiText.fs(14))
	points.add_theme_color_override("font_color", Color(0.96, 0.86, 0.50))
	overlay.add_child(points)

	var y := 146.0
	for id in ["steady_presence", "wait_mastery", "relationship_sense"]:
		var def: Dictionary = GameState.UPGRADE_DEFS[id]
		var rank := GameState.upgrade_rank(id)
		var max_rank := int(def.get("max", 1))
		var b := Button.new()
		b.position = Vector2(196, y)
		b.size = Vector2(568, 68)
		b.add_theme_font_size_override("font_size", UiText.fs(13))
		b.text = tr("%s  Rank %d/%d\n%s") % [tr(str(def.get("name", id))), rank, max_rank, tr(str(def.get("desc", "")))]
		b.disabled = GameState.upgrade_points <= 0 or rank >= max_rank
		HubUi.shelf_item(b, id)
		b.pressed.connect(_choose_upgrade.bind(id, overlay))
		overlay.add_child(b)
		y += 92.0

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(380, 424)
	close.size = Vector2(200, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(14))
	HubUi.apply_button_style(close)
	close.pressed.connect(func():
		overlay.queue_free()
		for child in get_children():
			child.queue_free()
		_build()
	)
	overlay.add_child(close)
	HubUi.object_page(overlay, "case", false)
	close.grab_focus()

func _open_profile_picker() -> void:
	_close_all_overlays()
	var overlay := Control.new()
	overlay.name = "ProfileOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(120, 40)
	panel.size = Vector2(720, 460)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "TEACHER PROFILE"
	title.position = Vector2(154, 62)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(18))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var sub := Label.new()
	sub.text = "Choose how you start each lesson. Selecting a profile updates your default items."
	sub.position = Vector2(154, 92)
	sub.size = Vector2(652, 24)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", UiText.fs(12))
	sub.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	overlay.add_child(sub)

	var y := 126.0
	for raw_id in GameState.TEACHER_PROFILE_ORDER:
		var pid := str(raw_id)
		var def: Dictionary = GameState.TEACHER_PROFILE_DEFS.get(pid, {})
		var active := pid == GameState.teacher_profile_id
		var bonus_parts: Array = []
		var comp := int(round(float(def.get("composure_bonus", 0.0))))
		var wait_ms := int(def.get("wait_reduction_ms", 0))
		var rel := int(round(float(def.get("relationship_bonus", 0.0)) * 100.0))
		if comp > 0:
			bonus_parts.append("+%d Composure" % comp)
		if wait_ms > 0:
			bonus_parts.append("-%d ms wait" % wait_ms)
		if rel > 0:
			bonus_parts.append("+%d%% rapport" % rel)
		var bonus_txt := "Standard starting loadout" if bonus_parts.is_empty() else " | ".join(bonus_parts)

		var row_bg := ColorRect.new()
		row_bg.color = Color(0.24, 0.42, 0.34, 0.85) if active else Color(0.16, 0.20, 0.28, 0.72)
		row_bg.position = Vector2(154, y)
		row_bg.size = Vector2(652, 68)
		overlay.add_child(row_bg)

		var nm := Label.new()
		nm.text = "%s%s" % [tr(str(def.get("name", pid))), "  (Active)" if active else ""]
		nm.position = Vector2(168, y + 6)
		nm.size = Vector2(460, 22)
		nm.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
		nm.add_theme_font_size_override("font_size", UiText.fs(14))
		nm.add_theme_color_override("font_color", Color("ffd34e") if active else Color(0.97, 0.95, 0.86))
		overlay.add_child(nm)

		var desc := Label.new()
		desc.text = "%s  (%s)" % [tr(str(def.get("desc", ""))), bonus_txt]
		desc.position = Vector2(168, y + 30)
		desc.size = Vector2(460, 34)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", UiText.fs(12))
		desc.add_theme_color_override("font_color", Color(0.84, 0.90, 0.95))
		overlay.add_child(desc)

		var choose := Button.new()
		choose.text = "Active" if active else "Select"
		choose.disabled = active
		choose.position = Vector2(648, y + 10)
		choose.size = Vector2(142, 48)
		choose.add_theme_font_size_override("font_size", UiText.fs(13))
		HubUi.apply_button_style(choose, not active)
		choose.pressed.connect(func():
			GameState.set_teacher_profile(pid, true)
			for child in get_children():
				child.queue_free()
			_build()
			_show_id_card()
		)
		overlay.add_child(choose)
		y += 74.0

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(380, 428)
	close.size = Vector2(200, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	HubUi.apply_button_style(close)
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.paper_page(overlay)
	close.grab_focus()

## Your staff ID swings down for a moment so you can read the profile you just switched to.
func _show_id_card() -> void:
	var vp := get_viewport_rect().size
	var card := Control.new()
	card.name = "ProfileCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = Vector2(300, 232)
	card.position = Vector2(clampf(vp.x - 4.0 - TAG_STEP * 3.5 - 150.0, 8.0, vp.x - 308.0), 66)
	card.pivot_offset = Vector2(150, 0)
	add_child(card)
	var pic := Sprite2D.new()
	pic.texture = load("res://assets/v3/ui/obj_id.png")
	pic.centered = false
	pic.scale = Vector2(2, 2)
	Crisp.on(pic)
	card.add_child(pic)
	var me := Sprite2D.new()
	me.texture = Art.tex("res://assets/v3/cast/teacher_walk.png")
	me.region_enabled = true
	me.region_rect = Rect2(34, 2, 28, 42)
	me.centered = false
	me.scale = Vector2(2.4, 2.4)
	me.position = Vector2(22, 97)
	Crisp.on(me)
	card.add_child(me)
	for row in [["%s: %s" % [tr(str(GameState.teacher_profile().get("name", ""))), tr(str(GameState.teacher_profile().get("desc", "")))], 84.0, 62.0, "221a2c"], [GameState.teacher_profile_mechanic_text(), 150.0, 62.0, "1c5f69"]]:
		var l := Label.new()
		l.text = row[0]
		l.position = Vector2(106, row[1])
		l.custom_minimum_size = Vector2(182, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", -2)
		l.add_theme_font_size_override("font_size", UiText.fs(12))
		l.add_theme_color_override("font_color", Color(str(row[3])))
		card.add_child(l)
		l.size = Vector2(182, row[2])
	var tw := card.create_tween()
	if Juice.motion_ok():
		card.rotation = 0.22
		card.position.y = -180.0
		tw.tween_property(card, "position:y", 66.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "rotation", 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(4.5)
	tw.tween_property(card, "modulate:a", 0.0, 0.25)
	tw.tween_callback(card.queue_free)

func _choose_upgrade(id: String, overlay: Control) -> void:
	if GameState.spend_upgrade(id):
		if is_instance_valid(overlay):
			overlay.name = "Spent"            # the new page needs this one's name, or Escape can't find it
			overlay.queue_free()
		for child in get_children():
			child.queue_free()
		_build()
		_open_upgrades()       # stay, so the new rank is seen

func _open_evidence_journal() -> void:
	_close_all_overlays()
	var fd := GameState.ui_font_delta()
	var overlay := Control.new()
	overlay.name = "EvidenceJournalOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(56, 20)
	panel.size = Vector2(860, 500)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "SKILL NOTEBOOK"
	title.position = Vector2(112, 58)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(16))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var summary := Label.new()
	summary.text = "Every move you make nudges these bars. More moves, steadier numbers."
	summary.position = Vector2(112, 100)
	summary.custom_minimum_size = Vector2(326, 0)
	summary.size = Vector2(326, 60)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_font_size_override("font_size", UiText.fs(12))
	summary.add_theme_color_override("font_color", Color(0.72, 0.88, 0.96))
	overlay.add_child(summary)
	summary.size = Vector2(326, 60)      # again in the tree, or the line runs across the spine

	var anchors := _competency_anchors()
	var rows := Competency.summary()
	var target := Label.new()
	target.text = Game.evidence_practice_target(true)
	target.position = Vector2(112, 182)
	target.custom_minimum_size = Vector2(326, 0)
	target.size = Vector2(326, 132)
	target.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	target.clip_text = true
	target.add_theme_font_size_override("font_size", UiText.fs(11))
	target.add_theme_color_override("font_color", Color(0.72, 0.92, 0.78))
	overlay.add_child(target)
	target.size = Vector2(326, 132)

	var tried := rows.filter(func(r): return int(r["n"]) > 0)      # the skill named on the left is always in the list
	tried.sort_custom(func(a, b): return float(a["prob"]) < float(b["prob"]))
	if not tried.is_empty() and rows.find(tried[0]) >= 6:
		rows.insert(5, tried[0])
	var y := 58.0
	for i in range(mini(rows.size(), 6)):
		var row: Dictionary = rows[i]
		_add_evidence_row(overlay, row, str(anchors.get(str(row.get("skill", "")), "from your play")), y)
		y += 72.0

	var recent := Label.new()
	var recent_count := GameState.leaderboard_top(30).size()
	recent.text = (tr("RECENT RUNS: %d saved run. Open Board for more.") if recent_count == 1 else tr("RECENT RUNS: %d saved runs. Open Board for more.")) % recent_count
	recent.position = Vector2(112, 334)
	recent.custom_minimum_size = Vector2(264, 0)
	recent.size = Vector2(264, 48)
	recent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recent.add_theme_font_size_override("font_size", UiText.fs(11))
	recent.add_theme_color_override("font_color", Color(0.72, 0.92, 0.78))
	overlay.add_child(recent)
	recent.size = Vector2(264, 48)

	var download := Button.new()
	download.text = "Download transcript"
	download.position = Vector2(112, 422)
	download.size = Vector2(202, HubUi.TAP)
	download.add_theme_font_size_override("font_size", UiText.fs(12))
	download.disabled = Telemetry.conversation_count() <= 0
	download.tooltip_text = (
		"Save what you said and what the students said back, as Markdown."
		if not download.disabled
		else "Talk to a student first. Nothing to save yet."
	)
	HubUi.apply_button_style(download, true)
	download.pressed.connect(func():
		var result := Telemetry.download_conversation()
		if bool(result.get("ok", false)):
			download.text = "Transcript saved"
			download.tooltip_text = str(result.get("path", result.get("filename", "Transcript saved")))
		else:
			download.text = "Download failed"
			download.tooltip_text = str(result.get("error", "Could not save the transcript."))
	)
	overlay.add_child(download)

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(320, 422)
	close.size = Vector2(118, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.object_page(overlay, "notebook")
	close.grab_focus()

func _add_evidence_row(overlay: Control, row: Dictionary, anchor: String, y: float) -> void:
	var fd := GameState.ui_font_delta()
	var bg := ColorRect.new()
	bg.position = Vector2(516, y + 58)          # a pencil rule under each skill
	bg.size = Vector2(350, 2)
	bg.color = Color("cbb898")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(bg)

	var label := Label.new()
	label.text = str(row.get("label", row.get("skill", "")))
	label.tooltip_text = str(SKILL_GLOSS.get(str(row.get("skill", "")), ""))
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.position = Vector2(518, y)
	label.size = Vector2(170, 24)
	label.clip_text = true
	label.add_theme_font_size_override("font_size", UiText.fs(11))
	label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.90))
	overlay.add_child(label)

	var pct := int(round(float(row.get("prob", 0.5)) * 100.0))
	var n := int(row.get("n", 0))
	var unc := float(row.get("unc", 1.0))
	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(518, y + 34)
	bar_bg.size = Vector2(128, 12)
	bar_bg.color = Color("cdbd98")
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(bar_bg)
	var fill := ColorRect.new()
	fill.position = bar_bg.position
	fill.size = Vector2(128.0 * clampf(float(pct) / 100.0, 0.0, 1.0) if n > 0 else 0.0, 12)
	fill.color = _evidence_color(pct, n)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fill)

	var stat := Label.new()
	stat.text = tr("%d%%  ·  %d moves" if n != 1 else "%d%%  ·  %d move") % [pct, n] if n > 0 else tr("not tried yet")
	stat.tooltip_text = tr("%d%%  ·  %d moves  ·  ±%.2f") % [pct, n, unc]
	stat.mouse_filter = Control.MOUSE_FILTER_PASS
	stat.position = Vector2(692, y)
	stat.size = Vector2(174, 22)
	stat.add_theme_font_size_override("font_size", UiText.fs(10))
	stat.add_theme_color_override("font_color", Color(0.96, 0.86, 0.50))
	overlay.add_child(stat)

	var cite := Label.new()
	cite.text = _short_anchor(anchor)
	cite.position = Vector2(656, y + 29)
	cite.size = Vector2(210, 22)
	cite.clip_text = true
	cite.add_theme_font_size_override("font_size", UiText.fs(10))
	cite.add_theme_color_override("font_color", Color(0.68, 0.88, 0.96))
	overlay.add_child(cite)

## Plain-words gloss for the teaching terms behind the friendlier skill names.
const SKILL_GLOSS := {
	"behavior_mgmt": "Least-intrusive management: use the smallest move that stops it (a look, moving closer) before a word, and a word before calling it out.",
	"funds_of_knowledge": "Funds of knowledge: what a student already knows from home, family and their own interests, used as a way into the lesson.",
}

func _evidence_color(pct: int, n: int) -> Color:
	if n <= 0:
		return Color(0.50, 0.56, 0.66)
	if pct >= 70:
		return Color(0.35, 0.78, 0.42)
	if pct >= 50:
		return Color(0.95, 0.78, 0.30)
	return Color(0.90, 0.45, 0.55)

func _competency_anchors() -> Dictionary:
	var out: Dictionary = {}
	var path := "res://data/competency_model.json"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(d) == TYPE_DICTIONARY:
				for s in d.get("skills", []):
					if typeof(s) == TYPE_DICTIONARY:
						out[str(s.get("id", ""))] = str(s.get("anchor", ""))
	return out

func _short_anchor(anchor: String) -> String:
	var a := anchor.strip_edges()
	if a.find("Jacobs") != -1:
		return "Jacobs et al. 2010"
	if a.find("Rowe") != -1:
		return "Rowe 1986"
	if a.find("Simonsen") != -1:
		return "least-intrusive, Simonsen 2008"   # the term stays where players meet it
	if a.find("Moll") != -1:
		return "funds of knowledge, Moll"
	if a.find("Chapin") != -1 or a.find("O'Connor") != -1:
		return "Chapin/O'Connor moves"
	if a.find("Hattie") != -1:
		return "Hattie & Timperley 2007"
	if a.find("Reinke") != -1:
		return "Reinke et al. 2008"
	if a.find("formative") != -1:
		return "Formative checks"
	if a.length() <= 32:
		return a
	return "From your play"

func _recent_evidence_text() -> String:
	var rows := GameState.leaderboard_top(3)
	if rows.is_empty():
		return "No runs yet. Finish a lesson and it shows up here."
	var bits: Array = []
	for r in rows.slice(0, 2):
		var coach_next := str(r.get("coach_next", ""))
		var text := coach_next if coach_next != "" else str(r.get("detail", ""))
		bits.append("%s: %s" % [_truncate(str(r.get("title", "Run")), 22), _truncate(text, 46)])
	return "\n".join(bits)

func _open_leaderboard() -> void:
	_close_all_overlays()
	var overlay := Control.new()
	overlay.name = "LeaderboardOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(50, 16)
	panel.size = Vector2(860, 508)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "YOUR BEST RUNS"
	title.position = Vector2(100, 40)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(17))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var summary := Label.new()
	summary.text = "Level %d  |  XP %d  |  next upgrade in %d XP" % [
		GameState.teacher_level,
		GameState.teacher_xp,
		GameState.xp_to_next_level(),
	]
	summary.position = Vector2(500, 42)
	summary.size = Vector2(376, 24)
	summary.add_theme_font_size_override("font_size", UiText.fs(13))
	summary.add_theme_color_override("font_color", Color(0.96, 0.86, 0.50))
	overlay.add_child(summary)

	var header := Label.new()
	header.text = "Grade   Mission" if Edition.on() else "Rank   Score   Mission"
	header.position = Vector2(84, 68)
	header.size = Vector2(680, 22)
	header.add_theme_font_size_override("font_size", UiText.fs(12))
	header.add_theme_color_override("font_color", Color(0.62, 0.88, 0.95))
	overlay.add_child(header)

	var rows := GameState.leaderboard_top(8)
	header.visible = not rows.is_empty()
	_pin_paper(overlay, Rect2(72, 34, 816, 62), Color("fdf8ea"))
	overlay.move_child(overlay.get_child(-1), panel.get_index() + 1)
	var y := 102.0
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "Clear a lesson or encounter to post your first run."
		_pin_paper(overlay, Rect2(270, 200, 420, 84), Color("fff1bd"))
		empty.position = Vector2(286, 222)
		empty.custom_minimum_size = Vector2(388, 0)
		empty.size = Vector2(388, 44)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", UiText.fs(14))
		empty.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
		overlay.add_child(empty)
	else:
		for i in range(rows.size()):
			_add_leaderboard_row(overlay, rows[i], i + 1, y + (i if rows.size() <= 4 else int(i / 2.0)) * 86.0, rows.size() <= 4)

	# The class dashboard is for instructors only (learners and the public demo never see it).
	if Auth.is_instructor():
		var class_dash := _footer_button("Class", Vector2(140, 448), _open_class_dashboard)
		overlay.add_child(class_dash)
	# Internal QA reports stay available in the editor only; players never see them.
	if OS.has_feature("editor"):
		var quality := _footer_button("Quality", Vector2(278, 448), _open_quality_report)
		overlay.add_child(quality)
		var delta := _footer_button("TeacherSim", Vector2(416, 448), _open_teacher_sim_delta)
		overlay.add_child(delta)
		var cloud := _footer_button("Cloud Log", Vector2(554, 448), _open_cloud_log_check)
		overlay.add_child(cloud)
	var close := _footer_button("Close", Vector2(692, 448), func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.object_page(overlay, "cork")
	close.grab_focus()

func _footer_button(text: String, pos: Vector2, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(128, HubUi.TAP)
	b.add_theme_font_size_override("font_size", UiText.fs(11))
	HubUi.apply_button_style(b, text != "Close")
	b.pressed.connect(callback)
	return b

func _add_leaderboard_row(overlay: Control, rec: Dictionary, pos: int, y: float, wide := false) -> void:
	var x := 72.0 if pos % 2 == 1 or wide else 486.0
	var w := 816.0 if wide else 402.0       # a few runs get the whole width
	_pin_paper(overlay, Rect2(x, y, w, 80), Color("fdf8ea") if pos != 1 else Color("fff1bd"))

	var label := Label.new()
	label.text = tr("#%d  %s   %d points   %s") % [
		pos,
		str(rec.get("rank", "-")),
		int(rec.get("score", 0)),
		_truncate(UiText.mission_name(str(rec.get("title", "Lesson"))), 60 if wide else 28),
	]
	if str(rec.get("mode", "")) in ["Group", "1:1 Encounter"]:      # one table or one talk of a lesson, not the lesson
		label.text = tr("#%d  %s   %d points   One table: %s" if str(rec["mode"]) == "Group" else "#%d  %s   %d points   One talk: %s") % [pos, str(rec.get("rank", "-")), int(rec.get("score", 0)),
			_truncate(UiText.mission_name(str(rec.get("title", "Lesson"))), 50 if wide else 20)]
	if Edition.on():                       # points of a talk, a lecture and a room do not compare; grades do
		var kind := str(rec.get("mode", ""))
		var known := str(rec.get("scenario_id", ""))      # the name in today's language, not in the one it was played in
		var named := str(_load(known).get("title", "")) if known != "" and FileAccess.file_exists(Game.scenario_path(known)) else ""
		label.text = tr("%s   One table: %s" if kind == "Group" else "%s   One talk: %s" if kind == "1:1 Encounter" else "%s   %s") % [str(rec.get("rank", "-")),
			_truncate(UiText.mission_name(named if named != "" else str(rec.get("title", "Lesson"))), 60 if wide else 28)]
	label.position = Vector2(x + 14, y + 7)
	label.size = Vector2(w - 102, 24)
	label.clip_text = true
	label.add_theme_font_size_override("font_size", UiText.fs(12))
	label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.90))
	overlay.add_child(label)

	var detail := Label.new()
	var trace := str(rec.get("evidence_trace", ""))
	var focus := HubTraceText.practice(rec)
	detail.text = (tr("Leveled up.  ") if bool(rec.get("level_up", false)) else "") + (focus if focus != "" else str(rec.get("detail", "")))
	detail.position = Vector2(x + 14, y + 31)
	detail.custom_minimum_size = Vector2(w - 102, 0)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size = Vector2(w - 102, 48)
	detail.clip_text = true
	detail.add_theme_font_size_override("font_size", UiText.fs(11))
	detail.add_theme_color_override("font_color", Color(0.72, 0.92, 0.78))
	overlay.add_child(detail)
	detail.size = Vector2(w - 102, 48)
	var trace_steps = rec.get("evidence_trace_steps", [])
	if trace != "" or (typeof(trace_steps) == TYPE_ARRAY and not trace_steps.is_empty()):
		var trace_btn := Button.new()
		trace_btn.text = "Trace"
		trace_btn.position = Vector2(x + w - 80, y + 9)
		trace_btn.size = Vector2(72, HubUi.TAP)
		trace_btn.add_theme_font_size_override("font_size", UiText.fs(10))
		trace_btn.pressed.connect(_open_trace_detail.bind(rec))
		overlay.add_child(trace_btn)

## A card pinned to the board.
func _pin_paper(overlay: Control, at: Rect2, paper: Color) -> void:
	var card := Panel.new()
	card.position = at.position
	card.size = at.size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiKit.paper())
	card.self_modulate = paper.lerp(Color.WHITE, 0.3)
	card.set_meta("no_object", true)
	overlay.add_child(card)
	for px in ([14.0] if at.size.x < 500.0 else [14.0, at.size.x - 14.0]):
		var pin := Polygon2D.new()
		pin.polygon = PackedVector2Array([Vector2(-4, -6), Vector2(4, -6), Vector2(6, -4), Vector2(6, 4), Vector2(4, 6), Vector2(-4, 6), Vector2(-6, 4), Vector2(-6, -4)])
		pin.color = [Color("ec7c66"), Color("46a5a4"), Color("a072b5"), Color("4b64a4")][int(at.position.x + at.position.y) % 4]
		pin.position = Vector2(px, 3)
		card.add_child(pin)

func _open_trace_detail(rec: Dictionary) -> void:
	var existing := get_node_or_null("TraceDetailOverlay")
	if existing != null:
		existing.queue_free()
	var overlay := Control.new()
	overlay.name = "TraceDetailOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(108, 54)
	panel.size = Vector2(744, 426)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "MOVE BY MOVE"
	title.position = Vector2(138, 82)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(17))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.position = Vector2(140, 120)
	scroll.size = Vector2(680, 270)
	overlay.add_child(scroll)

	var body := RichTextLabel.new()
	body.name = "TraceDetailBody"
	body.text = _trace_detail_text(rec)
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size = Vector2(650, 520)
	body.add_theme_font_size_override("font_size", UiText.fs(11))
	body.add_theme_color_override("font_color", Color(0.82, 0.90, 0.96))
	scroll.add_child(body)

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(380, 404)
	close.size = Vector2(200, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.paper_page(overlay)
	close.grab_focus()

func _trace_detail_text(rec: Dictionary) -> String:
	return HubTraceText.trace_detail_text(rec)

func _open_quality_report() -> void:
	_open_text_report("COMMERCIAL READINESS", _quality_report_text(), "QualityReportOverlay")

func _quality_report_text() -> String:
	return HubReports.quality_report_text()

func _open_teacher_sim_delta() -> void:
	_open_text_report("TEACHERSIM DELTA", _teacher_sim_delta_text(), "TeacherSimDeltaOverlay")

func _teacher_sim_delta_text() -> String:
	return HubReports.teacher_sim_delta_text()

func _open_cloud_log_check() -> void:
	var body := _open_text_report("CLOUD LOG CHECK", _cloud_log_text("Checking current local/cloud status..."), "CloudLogOverlay")
	if Auth.signed_in():
		Auth.get_authed("/class_dashboard", func(ok: bool, data):
			if not is_instance_valid(body):
				return
			body.text = _cloud_log_text("D1 class dashboard reachable." if ok else "D1 check failed; local JSONL still captured.", data if typeof(data) == TYPE_DICTIONARY else {}))

func _cloud_log_text(status: String, data: Dictionary = {}) -> String:
	return HubReports.cloud_log_text(status, data)

func _open_text_report(title_text: String, body_text: String, node_name: String) -> RichTextLabel:
	var existing := get_node_or_null(node_name)
	if existing != null:
		existing.queue_free()
	var overlay := Control.new()
	overlay.name = node_name
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(108, 54)
	panel.size = Vector2(744, 426)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = title_text
	title.position = Vector2(138, 82)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(17))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.position = Vector2(140, 120)
	scroll.size = Vector2(680, 286)
	overlay.add_child(scroll)

	var body := RichTextLabel.new()
	body.name = "ReportBody"
	body.text = body_text
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size = Vector2(650, 620)
	body.add_theme_font_size_override("font_size", UiText.fs(11))
	body.add_theme_color_override("font_color", Color(0.82, 0.90, 0.96))
	scroll.add_child(body)

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(380, 408)
	close.size = Vector2(200, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	HubUi.apply_button_style(close, true)
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.paper_page(overlay)
	close.grab_focus()
	return body

func _open_class_dashboard() -> void:
	# Instructors only; the editor keeps it for content audits (never in an export).
	if not (Auth.is_instructor() or OS.has_feature("editor")):
		return
	_close_all_overlays()
	var overlay := Control.new()
	overlay.name = "ClassDashboardOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(108, 54)
	panel.size = Vector2(744, 426)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "INSTRUCTOR DASHBOARD"
	title.position = Vector2(138, 82)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(17))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.position = Vector2(140, 118)
	scroll.size = Vector2(680, 290)
	overlay.add_child(scroll)

	var body := RichTextLabel.new()
	body.name = "ClassDashboardBody"
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size = Vector2(650, 460)
	body.add_theme_font_size_override("font_size", UiText.fs(12))
	body.add_theme_color_override("font_color", Color(0.82, 0.90, 0.96))
	scroll.add_child(body)
	_populate_class_dashboard(body, {})
	if Auth.signed_in():
		body.text = "Loading cloud class dashboard..."
		Auth.get_authed("/class_dashboard", func(ok: bool, data):
			if not is_instance_valid(body):
				return
			if ok and typeof(data) == TYPE_DICTIONARY:
				_populate_class_dashboard(body, data)
			else:
				body.text = _local_class_dashboard_text("Cloud dashboard unavailable. Showing local learner snapshot."))

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(380, 408)
	close.size = Vector2(200, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	close.pressed.connect(func(): overlay.queue_free())
	overlay.add_child(close)
	HubUi.paper_page(overlay)
	close.grab_focus()

func _populate_class_dashboard(body: RichTextLabel, data: Dictionary) -> void:
	if data.is_empty():
		body.text = _local_class_dashboard_text("Sign in to load the cloud class dashboard.")
		return
	body.text = HubReports.class_dashboard_text(data)

func _local_class_dashboard_text(status: String) -> String:
	return HubReports.local_class_dashboard_text(status)

func _compact_skill_label_for_dashboard(skill: String) -> String:
	return HubReports.compact_skill_label(skill)

func _truncate(text: String, max_len: int) -> String:
	if text.length() <= max_len:
		return text
	return text.substr(0, maxi(0, max_len - 3)) + "..."

func _draw_equipped_items(pos: Vector2) -> void:
	var fd := GameState.ui_font_delta()
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", UiKit.plate())
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = pos + Vector2(-10, -6)
	back.size = Vector2(106.0 + 38.0 * maxi(1, GameState.equipped_item_ids().size()), 38)
	add_child(back)
	var label := Label.new()
	label.text = "Equipped"
	label.position = pos + Vector2(0, 4)
	label.size = Vector2(90, 18)
	label.add_theme_font_size_override("font_size", UiText.fs(11))
	label.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96))
	add_child(label)
	var x := pos.x + 92.0
	var equipped := GameState.equipped_item_ids()
	if equipped.is_empty():
		var empty := Label.new()
		empty.text = "None"
		empty.position = Vector2(x, pos.y)
		empty.size = Vector2(160, 18)
		empty.add_theme_font_size_override("font_size", UiText.fs(11))
		empty.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72))
		add_child(empty)
		return
	for id in equipped:
		var tex := Art.tex(Items.icon_for(str(id)))
		var slot := Panel.new()
		slot.position = Vector2(x, pos.y - 4)
		slot.size = Vector2(34, 34)
		slot.tooltip_text = tr("%s x%d") % [Items.name_for(str(id)), GameState.item_count(str(id))]
		add_child(slot)
		if tex != null:
			PixelUi.add_centered_icon(slot, tex, 3.0)
		x += 38.0

func _open_items() -> void:
	_close_all_overlays()
	GameState.ensure_item_defaults()
	var overlay := Control.new()
	overlay.name = "ItemsOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	HubUi.pop_in(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(60, 12)
	panel.size = Vector2(840, 516)
	overlay.add_child(panel)

	var title := Label.new()
	title.text = "ITEM LOADOUT"
	title.position = Vector2(212, 28)
	title.add_theme_font_override("font", load("res://ui/fonts/Galmuri11-Bold.ttf"))
	title.add_theme_font_size_override("font_size", UiText.fs(17))
	title.add_theme_color_override("font_color", Color(0.97, 0.95, 0.86))
	overlay.add_child(title)

	var ids := Items.all_ids()
	ids.sort()
	var help := Label.new()
	help.text = "Nothing here yet. You earn items by clearing missions." if not ids.any(func(i): return GameState.item_count(str(i)) > 0) else "Pick what to bring to class."
	help.position = Vector2(400, 30)
	help.size = Vector2(370, 24)
	help.autowrap_mode = TextServer.AUTOWRAP_OFF
	help.clip_text = true
	help.add_theme_font_size_override("font_size", UiText.fs(13))
	help.add_theme_color_override("font_color", Color(0.72, 0.82, 0.93))
	overlay.add_child(help)

	var n := 0
	for id in ids:
		_add_item_row(overlay, str(id), 206.0 + (n % 2) * 342.0, 72.0 + int(n / 2.0) * 92.0)
		n += 1

	var close := Button.new()
	close.text = "Close"
	close.position = Vector2(444, 450)
	close.size = Vector2(200, HubUi.TAP)
	close.add_theme_font_size_override("font_size", UiText.fs(13))
	HubUi.apply_button_style(close)
	close.pressed.connect(func():
		overlay.queue_free()
		for child in get_children():
			child.queue_free()
		_build()
	)
	overlay.add_child(close)
	HubUi.object_page(overlay, "locker", false)
	close.grab_focus()

func _add_item_row(overlay: Control, id: String, x: float, y: float) -> void:
	var count := GameState.item_count(id)
	var equipped := id in GameState.equipped_item_ids()
	var tex := Art.tex(Items.icon_for(id))
	if tex != null:
		var icon_slot := Control.new()
		icon_slot.position = Vector2(x + 2.0, y + 8.0)
		icon_slot.size = Vector2(52, 52)
		icon_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(icon_slot)
		PixelUi.add_centered_icon(icon_slot, tex, 3.0)
	var label := Label.new()
	label.text = tr("%s  x%d") % [Items.name_for(id), count]
	label.position = Vector2(x + 62, y + 4)
	label.size = Vector2(162, 58)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size", UiText.fs(12))
	label.add_theme_color_override("font_color", Color("ffd34e") if equipped else Color(0.95, 0.96, 0.90) if count > 0 else Color(0.62, 0.68, 0.72))
	overlay.add_child(label)
	var desc := Label.new()
	desc.text = _truncate(Items.desc_for(id), 44)
	desc.position = Vector2(x + 4, y + 61)
	desc.size = Vector2(326, 20)
	desc.add_theme_font_size_override("font_size", UiText.fs(11))
	desc.add_theme_color_override("font_color", Color(0.72, 0.82, 0.93))
	overlay.add_child(desc)
	var b := Button.new()
	b.position = Vector2(x + 230, y + 2)
	b.size = Vector2(100, HubUi.TAP)
	b.add_theme_font_size_override("font_size", UiText.fs(11))
	HubUi.apply_button_style(b)
	b.text = "Unequip" if equipped else "Equip"
	b.disabled = count <= 0 or (not equipped and GameState.equipped_item_ids().size() >= Items.MAX_EQUIPPED)
	b.pressed.connect(_toggle_item_equipped.bind(id, overlay))
	overlay.add_child(b)

func _toggle_item_equipped(id: String, overlay: Control) -> void:
	if id in GameState.equipped_item_ids():
		GameState.unequip_item(id)
	else:
		GameState.equip_item(id)
	if is_instance_valid(overlay):
		overlay.queue_free()
	_open_items()

func _refresh_setting_button(button: Button, opt: Dictionary) -> void:
	var on := bool(GameState.get_setting(str(opt["key"]), false))
	button.text = "%s: %s" % [tr(str(opt["label"])), tr(str(opt["on"] if on else opt["off"]))]
	_switch_face(button, "on" if on else "off")

func _refresh_profile_button(button: Button) -> void:
	var def: Dictionary = GameState.teacher_profile()
	button.text = "Profile: %s" % tr(str(def.get("short", "Steady")))

func _refresh_reveal_button(button: Button) -> void:
	var mode := str(GameState.get_setting("text_reveal", "typewriter"))
	button.text = tr("Dialogue text: %s") % tr("Instant" if mode == "instant" else "Typewriter")
	_switch_face(button, "dial")

func _badge_name(id: String) -> String:
	return tr(id.capitalize())

func _badge_desc(id: String) -> String:
	match id:
		"routine":
			return "manage pacing"
		"echo":
			return "get kids explaining"
		"balance":
			return "share the talking"
		"mirror":
			return "give useful feedback"
		"insight":
			return "handle the capstone"
		"bridge":
			return "connect to students"
	return "clear earlier lessons"
