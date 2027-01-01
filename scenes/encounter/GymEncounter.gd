extends Control
const NetGuard = preload("res://scripts/NetGuard.gd")
const Edition = preload("res://scripts/Edition.gd")
const RoleTalk = preload("res://scripts/RoleTalk.gd")
const Content = preload("res://scripts/Content.gd")
const Cast = preload("res://scripts/Cast.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const CrisisStage = preload("res://scenes/encounter/CrisisStage.gd")
const HubUi = preload("res://scenes/ui/HubUi.gd")
const UiText = preload("res://scripts/UiText.gd")
## Gym (boss) encounter: several students at once. Pick a TARGET student, then a move.
## Helping one student calms them but the others grow restless (orchestration under load).
## Resolve every student before your Composure runs out. Reuses persona win_moves + lines.
## See GAME_ROADMAP.md #13.

const Art = preload("res://scripts/Art.gd")
const PixelUi = preload("res://scripts/PixelUi.gd")
const Narrative = preload("res://scripts/Narrative.gd")
const CoachCard = preload("res://scenes/ui/CoachCard.gd")
const PathJudge = preload("res://scripts/PathJudge.gd")
const Scaffold = preload("res://scripts/Scaffold.gd")
const ModeReview = preload("res://scripts/ModeReview.gd")
const LeavePrompt = preload("res://scenes/encounter/LeavePrompt.gd")
const CompactButtonStyle = preload("res://scenes/encounter/CompactButtonStyle.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const TurnBeat = preload("res://scripts/TurnBeat.gd")
const WholeLines = preload("res://scripts/WholeLines.gd")
const UI_SCALE := 2.0
const WIN_U := 0.80
const MOVES := [
	["Elicit", "elicit"], ["Extend", "extend"], ["Revoice", "revoice"],
	["Tell", "tell"], ["Praise", "praise"], ["Redirect", "redirect"], ["Wait", "wait"],
]

var scenario: Dictionary = {}
var students: Array = []      # per-student runtime dicts
var sel: int = 0
var composure := 100.0
var order := 100.0
var _ready_ms := 0
var _over := false
var _outcome_chip: Label = null
var _bars_live := false
var _llm_busy := false
var _turns := 0
var _dialogue_tail: Array = []
var _move_history: Array = []
var _next_input_mode := "menu"
var _next_free_text := ""
var _last_turn_payload: Dictionary = {}
var _last_targets := false
var _last_wait_ok := false
var _last_student: Dictionary = {}

var _board := {}            # the plates and words under the scene (WholeLines)
var _board_seen: Array = []
var _http: HTTPRequest
var _layer: Control
var _row: Node2D            # the room and the four of them (CrisisStage)
var _follow: Control
var _ending_ms := 0
var _ending := false         # the closing scene is on; the debrief waits behind it
var _title: Label
var _comp_fill: ColorRect
var _order_fill: ColorRect
var _dialogue: Label
var _coach: Label
var _result: Label
var _scaffold := {"level": 3, "name": "Full", "reason": ""}
var _miss_streak := 0
var _stepped_in := false
var _scaffold_badge: Label
var _buttons: Array = []
var _text_input: LineEdit = null
var _send_btn: Button = null
var _mic_btn: Button = null
var _type_toggle: Button = null
var _type_mode := false
var _item_buttons: Array = []
var _wait_item_ready := false
var _practice_goal_active := false
var _win_u := WIN_U

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 16.0
	add_child(_http)
	_http.request_completed.connect(_on_llm_reply)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.09, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_layer = Control.new()
	_layer.scale = Vector2.ONE
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)

func setup(data: Dictionary) -> void:
	scenario = data.get("scenario", {})
	composure = GameState.max_composure()
	GameState.last_lesson = str(scenario.get("id", Game.current_scenario_id))
	_load_students()
	if students.is_empty():
		push_warning("Gym scenario '%s' has an empty roster; returning to hub." % str(Game.current_scenario_id))
		SceneRouter.change_scene("res://scenes/ui/Hub.tscn")
		return
	_apply_adaptive_difficulty()
	_build_ui()
	_arm_turn()
	_refresh()
	# Open on the selected student's own words, not an empty dialogue panel.
	var s0: Dictionary = students[sel]
	if _dialogue != null and _dialogue.text == "" and str(s0.get("opening_line", "")) != "":
		_dialogue.text = "%s: \"%s\"" % [s0["name"], tr(str(s0["opening_line"]))]
	_bars_live = true
	var all_moves: Array = []
	for st in students:
		for m in st.get("win_moves", []):
			if not all_moves.has(m):
				all_moves.append(m)
	_scaffold = Scaffold.level_for(Scaffold.skills_for_moves(all_moves))
	_apply_scaffold()
	CoachCard.show_focus_banner(self, str(scenario.get("id", Game.current_scenario_id)))

# --- data --------------------------------------------------------------------

func _load_students() -> void:
	for entry in scenario.get("roster", []):
		var pid: String = str(entry.get("id", ""))
		var base := Cast.persona(scenario, pid)      # the child in this mission's role
		var legacy_wm: Array = base.get("win_moves", ["elicit", "extend"])
		var pj = PathJudge.for_persona(base, legacy_wm)
		pj.strict = Edition.on()
		students.append({
			"pj": pj,
			"pid": pid,
			"role_id": str(base.get("role_id", "")),
			"name": str(entry.get("name", base.get("display_name", "Student"))),
			"u": 0.15, "resolved": false, "restless": 0.0,
			"win_moves": pj.all_moves() if base.has("paths") else legacy_wm,
			"win_line": str(base.get("win_line", "Oh! Okay, I get it.")),
			"target_label": str(base.get("target_label", "")),
			"opening_line": str(base.get("opening_line", "")),
		})

func _apply_adaptive_difficulty() -> void:
	var d := Game.adaptive_difficulty(["elicit_reasoning", "extend_thinking", "revoicing", "behavior_mgmt", "wait_time"])
	var level := str(d.get("level", "standard"))
	if level == "scaffold":
		composure = clampf(composure + 6.0, 0.0, GameState.max_composure())
		order = clampf(order + 4.0, 0.0, 100.0)
		_win_u = 0.75
		for s in students:
			s["u"] = clampf(float(s.get("u", 0.0)) + 0.04, 0.0, 1.0)
	elif level == "challenge":
		composure = clampf(composure - 6.0, 0.0, GameState.max_composure())
		order = clampf(order - 5.0, 0.0, 100.0)
		_win_u = 0.85
		for s in students:
			s["restless"] = clampf(float(s.get("restless", 0.0)) + 0.08, 0.0, 1.0)
	else:
		_win_u = WIN_U

func _read_json(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var d = Content.localize(path, JSON.parse_string(f.get_as_text()))
			f.close()
			if typeof(d) == TYPE_DICTIONARY:
				return d
	return {}

# --- UI ----------------------------------------------------------------------

func _build_ui() -> void:
	_plate("plate", Rect2(4, 2, 472, 17))
	_plate("plate", Rect2(4, 19, 472, 34))
	var talk_plate := _plate("speech", Rect2(6, 164, 468, 40))
	var strip_plate := _plate("plate", Rect2(6, 204, 468, 24))
	_title = _label("GYM: %s" % str(scenario.get("title", "Capstone")), Vector2(10, 4), UiText.S_TITLE, Color(0.97, 0.93, 0.85))
	_title.size = Vector2(388, 12)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_override("font", UiKit.pixel_font())

	_label("Composure", Vector2(10, 25), UiText.S_CAPTION, Color("e6e2d2"))
	_comp_fill = _bar(Vector2(11, 38), Color("ec7c86"))
	_label("Class Order", Vector2(126, 25), UiText.S_CAPTION, Color("e6e2d2"))
	_order_fill = _bar(Vector2(127, 38), Color("5b9be0"))

	# Student panels with select buttons + understanding/restless bars + portrait.
	var n := students.size()
	var pw := 101.0 if n == 4 else 460.0 / float(max(1, n))
	_row = CrisisStage.new()
	add_child(_row)
	move_child(_row, _layer.get_index())
	_row.build("crisis", students.map(func(s): return s["pid"]), Rect2(20, 104, 920, 222))
	UiText.keep_centered(_row)
	_row.enter()
	_follow = Control.new()              # names, bars and tap areas stay on the tables when the view moves
	_follow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_follow)
	_layer.move_child(_follow, 0)
	_row.follow = _follow
	var lift := 3.5 if GameState.ui_font_delta() > 0 else 0.0      # larger names must not sit on the bars
	for i in range(n):
		var px := CrisisStage.seat_x(i, n) / UI_SCALE - pw * 0.5
		var btn := Button.new()
		btn.flat = true
		btn.position = Vector2(px, 53)
		btn.size = Vector2(pw - 1, 110)
		btn.pressed.connect(_select.bind(i))
		_follow.add_child(btn)
		# Name and both readings are on the front of their desk.
		var dx := px + pw * 0.5 - 46.0
		var up := 5.0 if CrisisStage._inner(i, n) else 0.0
		var nm := _label(students[i]["name"], Vector2(dx, 138 - up - lift), UiText.S_BODY, Color("2a2030"))
		nm.size = Vector2(92, 10)
		nm.clip_text = true
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.reparent(_follow, false)
		students[i]["ufill"] = _bar_at(Vector2(dx, 150 - up), 92.0, Color("4fae5c"), 4.0, _follow)
		students[i]["rfill"] = _bar_at(Vector2(dx, 156 - up), 92.0, Color("e0564a"), 4.0, _follow)

	# Dialogue + coach
	var dbg := ColorRect.new()
	var dialogue_box := Rect2(Vector2(8, 165), Vector2(464, 41))
	var dialogue_text := Rect2(Vector2(16, 169), Vector2(448, 26))
	dbg.name = "DialogueBubble"
	dbg.position = dialogue_box.position; dbg.size = dialogue_box.size
	dbg.color = Color(0, 0, 0, 0)   # the chalkboard panel behind provides the box; dbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(dbg)
	_dialogue = _label("", dialogue_text.position, 9, Color("221a2c"))
	_dialogue.name = "DialogueText"
	_dialogue.size = dialogue_text.size
	_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue.set_meta("qa_container_rect", dialogue_box)
	_dialogue.set_meta("qa_text_rect", dialogue_text)
	_dialogue.set_meta("qa_min_padding", 4.0)
	_outcome_chip = Juice.make_outcome_chip(_layer, Vector2(12, 206), Vector2(52, 9), 5)
	_result = _label(_opening_line(), Vector2(12, 206), UiText.S_CAPTION, Color(0.96, 0.86, 0.50))
	_result.size = Vector2(448, 9)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coach = _label(_opening_coach(), Vector2(12, 215), UiText.S_CAPTION, Color(0.72, 0.92, 0.78))
	_coach.size = Vector2(448, 12)
	_coach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome_chip.set_meta("shift_labels", [_result, _coach])

	# Move menu
	var button_widths := [58.0, 71.0, 77.0, 52.0, 67.0, 66.0, 65.0]
	var button_x := [6.0, 66.0, 139.0, 218.0, 272.0, 341.0, 409.0]
	for i in range(MOVES.size()):
		var b := Button.new()
		b.text = MOVES[i][0]
		b.position = Vector2(button_x[i], 229)
		b.size = Vector2(button_widths[i], 32)
		b.clip_text = true
		UiKit.style_move_button(b, UiText.S_CAPTION, "res://assets/v2/ui/move_%s.png" % MOVES[i][1], "", UiText.S_TINY)
		UiKit.name_only(b)
		InputFeel.add_hotkey_badge(b, i, UiText.S_TINY)
		b.set_meta("sfx_press", "commit")
		b.pressed.connect(_on_move.bind(str(MOVES[i][1])))
		_layer.add_child(b)
		b.size = Vector2(button_widths[i], 32)   # re-apply once themed fonts resolve in the tree
		_buttons.append(b)
	if not _buttons.is_empty():
		_buttons[0].grab_focus.call_deferred()

	_text_input = LineEdit.new()
	_text_input.keep_editing_on_text_submit = true      # the next sentence can be typed at once
	_text_input.position = Vector2(6, 229)
	_text_input.size = Vector2(366, 32)
	_text_input.placeholder_text = "Type what you'd say to this student."
	_text_input.add_theme_font_size_override("font_size", 8)
	_text_input.visible = false
	_text_input.text_submitted.connect(func(_t): _on_type_submit())
	_layer.add_child(_text_input)

	_mic_btn = Button.new()
	_mic_btn.text = "Mic"
	_mic_btn.position = Vector2(374, 229)
	_mic_btn.size = Vector2(48, 32)
	CompactButtonStyle.apply(_mic_btn, UiText.S_CAPTION)
	_mic_btn.visible = false
	_mic_btn.disabled = not VoiceInput.is_supported()
	_mic_btn.tooltip_text = "Speak with browser mic (separate from demo student voice)" if VoiceInput.is_supported() else "Voice input is not supported in this browser."
	_mic_btn.pressed.connect(_start_voice_input)
	if not VoiceInput.voice_error.is_connected(_on_voice_error):
		VoiceInput.voice_error.connect(_on_voice_error)
	if not VoiceInput.listening_finished.is_connected(_on_voice_finished):
		VoiceInput.listening_finished.connect(_on_voice_finished)
	_layer.add_child(_mic_btn)
	_mic_btn.size = Vector2(48, 32)

	_send_btn = Button.new()
	_send_btn.text = "Say"
	_send_btn.position = Vector2(424, 229)
	_send_btn.size = Vector2(50, 32)
	_send_btn.clip_text = true
	CompactButtonStyle.apply(_send_btn, UiText.S_CAPTION)
	_send_btn.visible = false
	_send_btn.pressed.connect(_on_type_submit)
	_layer.add_child(_send_btn)
	_send_btn.size = Vector2(50, 32)

	_type_toggle = Button.new()
	_type_toggle.text = "Type"
	_type_toggle.position = Vector2(433, 20)
	_type_toggle.size = Vector2(41, 32)
	CompactButtonStyle.apply(_type_toggle, UiText.S_CAPTION, true)
	_type_toggle.pressed.connect(_toggle_input_mode)
	_layer.add_child(_type_toggle)
	_type_toggle.size = Vector2(41, 32)
	_layer.add_child(LeavePrompt.button(self, Rect2(390, 20, 41, 32), func(): return not _over))

	_build_item_row()
	PixelUi.scale_tree(_layer, UI_SCALE)
	UiText.keep_centered(_layer)
	_board = {"talk": talk_plate, "bubble": dbg, "strip": strip_plate, "dialogue": _dialogue, "result": _result, "coach": _coach, "chip": _outcome_chip}

func _build_item_row() -> void:
	var x := 240.0
	var y := 20.0
	for id in GameState.equipped_item_ids():
		var item_id := str(id)
		var b := Button.new()
		b.position = Vector2(x, y)
		b.size = Vector2(36, 32)            # four fit before "Leave" at 390
		b.set_meta("item_id", item_id)
		b.tooltip_text = tr("%s x%d\n%s") % [Items.name_for(item_id), GameState.item_count(item_id), Items.desc_for(item_id)]
		b.disabled = not GameState.can_use_item(item_id, "gym")
		CompactButtonStyle.apply(b, UiText.S_CAPTION)
		b.pressed.connect(_use_item.bind(item_id))
		var tex := Art.tex(Items.icon_for(item_id))
		if tex != null:
			PixelUi.add_centered_icon(b, tex, 7.0)
		else:
			b.text = Items.short_name_for(item_id)
			CompactButtonStyle.apply(b, UiText.S_MICRO)
		_layer.add_child(b)
		_item_buttons.append(b)
		x += 37.0

func _refresh_item_buttons() -> void:
	for b in _item_buttons:
		var id := str(b.get_meta("item_id", ""))
		if id != "":
			b.disabled = not GameState.can_use_item(id, "gym") or _over
			b.tooltip_text = tr("%s x%d\n%s") % [Items.name_for(id), GameState.item_count(id), Items.desc_for(id)]

func _use_item(id: String) -> void:
	if _over:
		return
	var result := GameState.use_item(id, "gym", {"scenario_id": str(Game.current_scenario_id), "selected": sel, "turn": _turns})
	Telemetry.log_event({"event": "item_used" if bool(result.get("ok", false)) else "item_blocked",
		"item_id": id, "scope": "gym", "selected": sel, "turn": _turns,
		"remaining": int(result.get("remaining", GameState.item_count(id)))})
	if not bool(result.get("ok", false)):
		_result.text = "You can't use that right now."
		return
	match id:
		"breathing_reset":
			var gain := 22.0 if GameState.teacher_profile_id == "steady" else 18.0
			composure = clampf(composure + gain, 0.0, GameState.max_composure())
			_result.text = "Breathing Reset  |  Composure +%d%s" % [int(gain), " profile bonus" if gain > 18.0 else ""]
			_coach.text = "Coach Vee: good, you breathed. Now, who needs you most?"
		"quiet_signal":
			var signal_gain := 22.0 if GameState.teacher_profile_id == "steady" else 18.0
			order = clampf(order + signal_gain, 0.0, 100.0)
			for s in students:
				s["restless"] = maxf(0.0, float(s.get("restless", 0.0)) - 0.12)
			_result.text = "Quiet Signal  |  Order +%d%s" % [int(signal_gain), " profile bonus" if signal_gain > 18.0 else ""]
			_coach.text = "Coach Vee: they know that signal. Quieter, and nobody got called out."
		"student_profile_card":
			var s0: Dictionary = students[sel] if sel >= 0 and sel < students.size() else {}
			var listener_gain := 0.04 if GameState.teacher_profile_id == "listener" else 0.0
			if listener_gain > 0.0 and sel >= 0 and sel < students.size():
				students[sel]["u"] = clampf(float(students[sel].get("u", 0.0)) + listener_gain, 0.0, 1.0)
			_result.text = "Student Profile Card  |  you know what %s needs%s" % [str(s0.get("name", "Student")), "  |  Understanding +4" if listener_gain > 0.0 else ""]
			var ways: Array = []
			for p in s0["pj"].paths:
				ways.append(str(p.get("label", "")))
			_coach.text = "Coach Vee: %s needs %s. Ways in: %s." % [str(s0.get("name", "Student")), str(s0.get("target_label", "")), " / ".join(ways)]
			if Edition.on():
				_result.text = "Student Profile Card  |  ways in with %s" % str(s0.get("name", "Student"))
				_coach.text = "Coach Vee: ways in with %s: %s." % [str(s0.get("name", "Student")), " / ".join(ways)]
		"noticing_lens":
			var s1: Dictionary = students[sel] if sel >= 0 and sel < students.size() else {}
			_result.text = "Noticing Lens  |  look closer at them"
			_coach.text = "Coach Vee: %s is about %d%% there and %d%% restless. Pick a move for that." % [str(s1.get("name", "Student")), int(float(s1.get("u", 0.0)) * 100.0), int(float(s1.get("restless", 0.0)) * 100.0)]
		"equity_snapshot":
			var best := sel
			var best_score := -1.0
			for i in range(students.size()):
				if bool(students[i].get("resolved", false)):
					continue
				var score := float(students[i].get("restless", 0.0)) - float(students[i].get("u", 0.0))
				if score > best_score:
					best_score = score
					best = i
			_select(best)
			var equity_gain := 5.0 if GameState.teacher_profile_id == "equity" else 0.0
			order = clampf(order + equity_gain, 0.0, 100.0)
			_result.text = "Equity Snapshot  |  marked who you haven't reached%s" % ("  |  Order +5" if equity_gain > 0.0 else "")
			_coach.text = "Coach Vee: check who you've missed before the room drifts."
		"wait_meter_pin":
			_wait_item_ready = true
			_result.text = "Wait Meter Pin  |  next move counts as a full pause"
			_coach.text = "Coach Vee: use that pause before you push someone who's struggling."
		"lesson_map":
			for s2 in students:
				s2["restless"] = maxf(0.0, float(s2.get("restless", 0.0)) - 0.08)
			composure = clampf(composure + 3.0, 0.0, GameState.max_composure())
			_result.text = "Lesson Map  |  the room settles a bit"
			_coach.text = "Coach Vee: the task's clear again. Now pick one student and go to them."
		"practice_goal_card":
			_practice_goal_active = true
			_result.text = "Practice Goal set  |  finish the capstone for bonus XP"
			_coach.text = "Coach Vee: goal. Reach everyone, and go easy on Tell."
	_refresh()
	_refresh_item_buttons()

func _plate(kind: String, r: Rect2) -> Panel:
	var p := UiKit.panel(kind)
	p.position = r.position
	p.size = r.size
	_layer.add_child(p)
	return p

func _label(t: String, pos: Vector2, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t; l.position = pos
	l.add_theme_font_size_override("font_size", fs + GameState.ui_font_delta())
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(l)
	return l

func _bar(pos: Vector2, c: Color) -> ColorRect:
	return _bar_at(pos, 104.0, c)

func _bar_at(pos: Vector2, w: float, c: Color, h: float = 6.0, on: Control = null) -> ColorRect:
	var host := on if on != null else _layer
	var trough := Panel.new()
	trough.add_theme_stylebox_override("panel", UiKit.trough())
	trough.position = pos - Vector2(1, 1); trough.size = Vector2(w + 2, h + 2)
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(trough)
	var fill := ColorRect.new()
	fill.position = pos; fill.size = Vector2(w, h)
	fill.color = c; fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.set_meta("w", w)
	host.add_child(fill)
	return fill

func _process(_delta: float) -> void:
	if not _board.is_empty() and WholeLines.changed([_dialogue, _result, _coach], _board_seen):
		WholeLines.board(_board)

# --- turn logic --------------------------------------------------------------

func _support_level() -> int:
	return Scaffold.FULL if _stepped_in else int(_scaffold["level"])

## The new edition keeps each student's need for the debrief; the usual one shows it as you play.
func _need_shown() -> bool:
	return _support_level() >= Scaffold.PARTIAL and not Edition.on()

func _opening_line() -> String:
	return "Pick the student who needs you most. Listen first, then choose your move." if Edition.on() else "Pick the student who needs you most, then use the move on their Need line. Tell only if stuck."

func _opening_coach() -> String:
	return "Coach Vee: ask before you explain. Green shows what they understand, red shows how restless they are." if Edition.on() else "Coach Vee: the Need line tells you which button. Not sure? Use a Profile or Noticing item."

func _apply_scaffold() -> void:
	var lvl := _support_level()
	if _scaffold_badge == null:
		_scaffold_badge = _label("", Vector2(404, 6), UiText.S_MICRO, Color.WHITE)
		_scaffold_badge.mouse_filter = Control.MOUSE_FILTER_PASS
		PixelUi.scale_tree(_scaffold_badge, UI_SCALE)
	_scaffold_badge.text = Scaffold.badge_text(int(_scaffold["level"]), _stepped_in)
	_scaffold_badge.tooltip_text = str(_scaffold.get("reason", ""))
	_scaffold_badge.add_theme_color_override("font_color", Scaffold.badge_color(int(_scaffold["level"]), _stepped_in))
	if _stepped_in:
		return
	if _result != null:
		_result.text = ["", "", "Pick a student, then a move.", _opening_line()][lvl]
	if _coach != null:
		_coach.text = _opening_coach() if lvl == Scaffold.FULL else ""
	_refresh()

func _update_contingency(targets: bool, s: Dictionary) -> void:
	if targets:
		_miss_streak = 0
		if _stepped_in:
			_stepped_in = false
			_apply_scaffold()
		return
	_miss_streak += 1
	if _miss_streak >= Scaffold.STEP_IN_AFTER and not _stepped_in and int(_scaffold["level"]) < Scaffold.FULL:
		_stepped_in = true
		_apply_scaffold()
		var p: Dictionary = s["pj"].paths[0]
		_coach.text = "Coach Vee steps in: %s needs %s. One way in: %s (start with %s)." % [
			s["name"], str(s.get("target_label", "")).to_lower(), str(p.get("label", "")), str((p["steps"] as Array)[0][0]).capitalize()]
		if Edition.on():
			_coach.text = "Coach Vee steps in with %s. One way in: %s (start with %s)." % [s["name"], str(p.get("label", "")), str((p["steps"] as Array)[0][0]).capitalize()]
		_refresh()
		Telemetry.log_event({"event": "scaffold_step_in", "scenario_id": str(Game.current_scenario_id), "persona_id": str(s.get("pid", "")), "level": int(_scaffold["level"])})

func _arm_turn() -> void:
	_ready_ms = Time.get_ticks_msec()
	_refresh_item_buttons()

func _select(i: int) -> void:
	if _over and Edition.on():
		return
	var other := sel != i
	sel = i
	_refresh()
	if other and Edition.on() and _dialogue != null and i >= 0 and i < students.size():      # the last student's words are not this one's
		var said := str(students[i].get("said", ""))
		if said == "" and str(students[i].get("opening_line", "")) != "":
			said = "%s: \"%s\"" % [students[i]["name"], tr(str(students[i]["opening_line"]))]
		_dialogue.text = said
		_coach.text = "Coach Vee: %s now. Read their face, then choose." % students[i]["name"]
		if _outcome_chip != null:
			_outcome_chip.visible = false
	if _result != null and sel >= 0 and sel < students.size():
		var s: Dictionary = students[sel]
		_result.text = ("With %s. Need: %s." % [s["name"], s.get("target_label", "")]) if _need_shown() else "With %s. Watch them first." % s["name"]

func _toggle_input_mode() -> void:
	_type_mode = not _type_mode
	if _type_toggle != null:
		_type_toggle.text = "Menu" if _type_mode else "Type"
	for b in _buttons:
		b.visible = not _type_mode
	if _text_input != null:
		_text_input.visible = _type_mode
	if _send_btn != null:
		_send_btn.visible = _type_mode
	if _mic_btn != null:
		_mic_btn.visible = _type_mode
	if _type_mode:
		_result.text = "Type what you'd say to this student."
		if Edition.on():
			_outcome_chip.visible = false
		_text_input.grab_focus()
	elif not _buttons.is_empty():
		_buttons[0].grab_focus()
	if not _type_mode and Edition.on():
		_result.text = "Pick a move."
		_outcome_chip.visible = false

func _start_voice_input() -> void:
	if _text_input == null:
		return
	if VoiceInput.start_for_line_edit(_text_input):
		_result.text = "Listening... speak now, or type instead."
		if _mic_btn != null:
			_mic_btn.text = "..."
	else:
		_result.text = "Mic isn't available in this browser. Type what you'd say instead."

func _on_voice_error(msg: String) -> void:
	if _mic_btn != null:
		_mic_btn.text = "Mic"
	if _result != null and _type_mode:
		var reason := msg.to_lower()
		if reason.contains("not-allowed") or reason.contains("denied") or reason.contains("audio-capture"):
			_result.text = "Mic permission denied or unavailable. Type what you'd say instead."
		elif reason.contains("no-speech") or reason.contains("timeout"):
			_result.text = "Didn't hear anything. Try again or type what you'd say."
		else:
			_result.text = "Mic stopped (%s). Type what you'd say instead." % msg

func _on_voice_finished() -> void:
	if _mic_btn != null:
		_mic_btn.text = "Mic"
	if _result != null and _type_mode and _result.text.begins_with("Listening..."):
		if _text_input != null and _text_input.text.strip_edges() != "":
			_result.text = "Heard you! Review the line and press Say."
		else:
			_result.text = "Mic stopped without hearing speech. Type what you'd say instead."

func _exit_tree() -> void:
	if VoiceInput.voice_error.is_connected(_on_voice_error):
		VoiceInput.voice_error.disconnect(_on_voice_error)
	if VoiceInput.listening_finished.is_connected(_on_voice_finished):
		VoiceInput.listening_finished.disconnect(_on_voice_finished)

func _on_type_submit() -> void:
	if _over or _text_input == null:
		return
	var line := _text_input.text.strip_edges()
	if line == "":
		return
	var talk := load("res://scripts/TeacherTalk.gd")
	if talk.hurts(line) or talk.wrong_math(line) or not talk.makes_sense(line, students.map(func(s): return str(s.get("name", "?")))):      # no turn is spent on it
		_result.text = "That would hurt them. Say it another way." if talk.hurts(line) else "Check the math in that before you say it to them." if talk.wrong_math(line) else "They didn't catch that. Say it as you would in class."
		if Edition.on():
			_outcome_chip.visible = false
		Sfx.play("bump", -6.0)
		return
	_text_input.clear()
	_next_input_mode = "free_text"
	_next_free_text = line
	_on_move(_classify_gym_text(line))

func _classify_gym_text(text: String) -> String:
	if Edition.on():
		var read: String = load("res://scripts/ReadTalk.gd").move(text)
		return "elicit" if read == "connect" else read        # there is no Connect here
	var t := text.to_lower()
	if t.find("walk me through") >= 0 or t.find("how did") >= 0 or t.find("how are you thinking") >= 0 or t.find("why do you") >= 0:
		return "elicit"
	if t.find("what if") >= 0 or t.find("what happens") >= 0 or t.find("push") >= 0 or t.find("another way") >= 0:
		return "extend"
	if t.find("so you") >= 0 or t.find("what i hear") >= 0 or t.find("you are saying") >= 0 or t.find("sounds like") >= 0:
		return "revoice"
	if t.find("good") >= 0 or t.find("nice") >= 0 or t.find("i like") >= 0 or t.find("you did") >= 0:
		return "praise"
	if t.find("focus") >= 0 or t.find("back to") >= 0 or t.find("eyes") >= 0 or t.find("voice") >= 0:
		return "redirect"
	if t.find("wait") >= 0 or t.find("take your time") >= 0 or t.find("think") >= 0:
		return "wait"
	if t.find("answer is") >= 0 or t.find("let me show") >= 0 or t.find("actually") >= 0:
		return "tell"
	return "elicit"

func _on_move(tag: String) -> void:
	Juice.skip_beats(self)   # a new move lands the previous beat first
	if _over:
		return
	if Edition.on() and _outcome_chip != null:
		_outcome_chip.visible = false            # until this move has its own verdict
	var input_mode := _next_input_mode
	var free_text := _next_free_text
	_next_input_mode = "menu"
	_next_free_text = ""
	_turns += 1
	var s: Dictionary = students[sel]
	if s.get("resolved", false):
		if Edition.on():
			_turns -= 1                       # nothing was said, so it is no turn
		_result.text = "%s is already with you. Pick someone else." % s["name"]
		if Edition.on():
			_outcome_chip.visible = false
		_coach.text = "Coach Vee: %s is fine. Who else needs you?" % s["name"]
		return
	var raw_wait_ms := Time.get_ticks_msec() - _ready_ms
	var wait_ms := GameState.effective_wait_ms(raw_wait_ms)
	var wait_ok := raw_wait_ms >= GameState.wait_threshold_ms()
	if _wait_item_ready:
		wait_ms = max(wait_ms, GameState.wait_threshold_ms())
		wait_ok = true
		_wait_item_ready = false
	# Multi-path judge: right move at the right moment for THIS student.
	var fit: Dictionary = s["pj"].evaluate(tag, wait_ok)
	var targets := str(fit["fit"]) == "advance"
	var kind := TurnBeat.outcome(targets, str(fit["fit"]))
	if Edition.on() and tag == "wait" and kind == TurnBeat.WRONG and wait_ok:
		kind = TurnBeat.PAUSE
	var before := [composure, order]
	s["last_fit"] = fit
	s["scaffold"] = _support_level()

	# Effect on the targeted student.
	if targets:
		var old_u := float(s["u"])
		s["u"] = clampf(float(s["u"]) + float(fit["credit"]) * 1.5, 0.0, 1.0)
		s["restless"] = maxf(0.0, float(s["restless"]) - 0.35)
		composure = clampf(composure + 1.0, 0.0, GameState.max_composure())
		var own: Array = RoleTalk.lines(str(s.get("role_id", "")), tag) if Edition.on() else []
		_dialogue.text = "%s: \"%s\"" % [s["name"], own[_turns % own.size()]] if not own.is_empty() else ("%s: " + ["\"...okay, that helps.\"", "\"Oh. So that's how it goes.\"", "\"Wait, I can do that part.\"", "\"Okay. Let me try it that way.\"",
			"\"Yeah... I see what you mean.\"", "\"Oh, I skipped that. Hang on.\"", "\"That makes more sense.\"", "\"Okay. I'm still with you.\""][_turns % 8 if Edition.on() else 0]) % s["name"]
		_result.text = "%s +%d understanding  |  %s" % [s["name"], int(round((float(s["u"]) - old_u) * 100.0)), str(fit["path_label"])]
		if str(fit["note"]) != "":
			_result.text += "  |  " + str(fit["note"])
		_coach.text = "Coach Vee: that works for %s. Stay with it." % s["name"]
	elif str(fit["fit"]) == "early":
		s["u"] = clampf(float(s["u"]) + 0.04, 0.0, 1.0)
		_dialogue.text = "%s: \"Hm... wait, I don't get it yet.\"" % s["name"]
		_result.text = "%s  |  right idea, too early" % s["name"]
		_coach.text = tr("Coach Vee: %s is the right idea for %s, just not yet. Try %s first.") % [tr(tag.capitalize()), s["name"], PathJudge.first_moves(str(fit["note"]), MOVES.map(func(m): return str(m[1])))]
	elif tag == "tell":
		s["restless"] = minf(1.0, float(s["restless"]) + 0.1)
		composure = clampf(composure - 4.0, 0.0, GameState.max_composure())
		_dialogue.text = "%s: \"Oh... okay, I guess.\"" % s["name"]
		_result.text = "Composure -4  |  you told %s instead of asking" % s["name"]
		_coach.text = "Coach Vee: you did the thinking for %s." % s["name"]
	elif kind == TurnBeat.PAUSE:              # marked a good pause: it costs nothing
		_dialogue.text = "%s: \"...\"" % s["name"]
		_result.text = "%s had time to think  |  now try another move" % s["name"]
		_coach.text = "Coach Vee: good pause. %s needs a different kind of move now." % s["name"]
	else:
		composure = clampf(composure - 2.0, 0.0, GameState.max_composure())
		_dialogue.text = "%s: \"...\"" % s["name"]
		_result.text = "Composure -2  |  not the move %s needs yet" % s["name"]
		_coach.text = "Coach Vee: not what %s needs. Try %s." % [s["name"], s.get("target_label", "")] if not Edition.on() else "Coach Vee: that didn't move %s. Try another kind of move." % s["name"]

	if kind != TurnBeat.PAUSE:
		_update_contingency(targets, s)
	# Resolve?
	if float(s["u"]) >= _win_u and targets:
		s["resolved"] = true
		s["restless"] = 0.0
		_dialogue.text = "%s: \"%s\"" % [s["name"], s["win_line"]]
		TTSClient.speak(str(s.get("pid", "")), str(s.get("win_line", "")), "excited")

	# Everyone else drifts while you attend to one (orchestration cost).
	for j in range(students.size()):
		if j == sel or students[j].get("resolved", false):
			continue
		students[j]["restless"] = minf(1.0, float(students[j]["restless"]) + 0.12)
		if float(students[j]["restless"]) >= 1.0:
			order = clampf(order - 8.0, 0.0, 100.0)
			composure = clampf(composure - 3.0, 0.0, GameState.max_composure())
			students[j]["restless"] = 0.55
			_row.boil(j)

	s["said"] = _dialogue.text
	_row.attend(sel, _turns)
	_refresh()
	# The face changes only when the rules say this student got there; before that the capstone
	# keeps its original cues (bars, chip, words) and the pictures add no judgment of their own.
	if _row != null and bool(s["resolved"]):
		_row.react(sel, "excited", "exclaim")
		Sfx.play("open_mind")
	_last_one = {"turn": _turns, "tag": tag, "targets": targets, "construct": Competency.TAG_SKILL.get(tag, ""), "reaction": _dialogue.text, "meter": "Order %d%% | Composure %d%%" % [int(order), int(composure)]}
	_check_end()
	if not _over:
		_play_turn_beat(kind, _bar_deltas(before))
	_arm_turn()
	if not _over and not bool(s.get("resolved", false)):
		_request_llm_turn(tag, wait_ms, wait_ok, targets, s, input_mode, free_text)
	else:
		_heard.append(_dialogue.text)
		_move_history.append({"turn": _turns, "tag": tag, "targets": targets, "construct": Competency.TAG_SKILL.get(tag, ""),
			"student": str(s.get("name", "")), "fit": str(s.get("last_fit", {}).get("fit", "")), "path": str(s.get("last_fit", {}).get("path_label", "")), "note": str(s.get("last_fit", {}).get("note", "")), "scaffold": int(s.get("scaffold", 3)), "reaction": str(s.get("name", "Student")) + " shifts with the room.", "meter": "Order %d%% | Composure %d%%" % [int(order), int(composure)]})
		_log_gym_turn(tag, input_mode, free_text, wait_ms, wait_ok, targets, s, {}, "")

func _request_llm_turn(tag: String, wait_ms: int, wait_ok: bool, targets: bool, student: Dictionary, input_mode: String, free_text: String) -> void:
	if _http == null or _llm_busy:
		# A move taken while a request is already in flight (or HTTP is unavailable)
		# still needs to be recorded so the turn is not silently dropped.
		_log_gym_turn(tag, input_mode, free_text, wait_ms, wait_ok, targets, student, {}, "")
		return
	_dialogue_tail.append({"speaker": "Teacher", "text": _move_gloss(tag, input_mode, free_text)})
	_heard.append(_dialogue.text)
	_move_history.append({"turn": _turns, "tag": tag, "targets": targets, "construct": Competency.TAG_SKILL.get(tag, ""),
		"student": str(student.get("name", "")), "fit": str(student.get("last_fit", {}).get("fit", "")), "path": str(student.get("last_fit", {}).get("path_label", "")), "note": str(student.get("last_fit", {}).get("note", "")), "scaffold": int(student.get("scaffold", 3)), "reaction": str(student.get("name", "Student")) + " considers the move.", "meter": "Order %d%% | Composure %d%%" % [int(order), int(composure)]})
	if LLMClient.use_stub:
		_log_gym_turn(tag, input_mode, free_text, wait_ms, wait_ok, targets, student, {}, "")
		return
	var payload := {
		"locale": LLMClient.locale(),
		"scenario_id": str(Game.current_scenario_id),
		"scenario_context": _gym_scenario_context(student),
		"target_behavior": str(student.get("target_label", "")),
		"active_persona_id": str(student.get("pid", "")),
		"role_id": str(student.get("role_id", "")),
		"runtime_state": {
			"understanding": float(student.get("u", 0.0)),
			"engagement": 1.0 - float(student.get("restless", 0.0)),
			"trust_in_teacher": composure / GameState.max_composure(),
			"misconception_resolved": bool(student.get("resolved", false)),
			"turns_elapsed": _turns,
		},
		"teacher_move": {"input_mode": input_mode, "menu_tag": tag, "text": free_text, "wait_time_ms": wait_ms},
		"win_moves": student.get("win_moves", []),
		"dialogue_tail": _dialogue_tail.slice(maxi(0, _dialogue_tail.size() - 6)),
		"move_history": _move_history.slice(maxi(0, _move_history.size() - 6)),
		"model_profile": "openrouter_gemini",
	}
	_last_turn_payload = payload
	_last_targets = targets
	_last_wait_ok = wait_ok
	_last_student = student
	var err := ERR_UNAVAILABLE if not NetGuard.allowed(LLMClient.endpoint) else _http.request(LLMClient.endpoint, LLMClient.request_headers(),
		HTTPClient.METHOD_POST, JSON.stringify(LLMClient.stamp_ids(payload)))
	if err != OK:
		return
	_llm_busy = true

func _on_llm_reply(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_llm_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var resp = JSON.parse_string(body.get_string_from_utf8())
	if typeof(resp) != TYPE_DICTIONARY:
		return
	var utter: Dictionary = resp.get("student_utterance", {})
	var text := str(utter.get("text", ""))
	var speaker := str(utter.get("speaker", _last_student.get("name", "Student")))
	if text != "":
		_dialogue.text = "%s: \"%s\"" % [speaker, tr(text)]
		_last_student["said"] = _dialogue.text
		if not _heard.is_empty():
			_heard[-1] = _dialogue.text
		_dialogue_tail.append({"speaker": speaker, "text": text})
	var tip := str(resp.get("coach_tip", ""))
	if tip != "":
		_coach.text = "Coach Vee: " + tip
	if not _last_student.is_empty():
		TTSClient.speak(str(_last_student.get("pid", "")), text, str(utter.get("emotion_shown", "thinking")))
		var move: Dictionary = _last_turn_payload.get("teacher_move", {})
		_log_gym_turn(
			str(move.get("menu_tag", "")),
			str(move.get("input_mode", "menu")),
			str(move.get("text", "")),
			int(move.get("wait_time_ms", 0)),
			_last_wait_ok,
			_last_targets,
			_last_student,
			resp,
			text
		)

func _log_gym_turn(tag: String, input_mode: String, free_text: String, wait_ms: int, wait_ok: bool, targets: bool, student: Dictionary, resp: Dictionary, student_text: String) -> void:
	Competency.observe(tag, str(student.get("role_id", "")), student.get("win_moves", []),
		{"targets": targets, "wait_ok": wait_ok},
		{"order": 1.0 if targets else -1.0, "trust": 1.0 if targets else -1.0})
	Telemetry.log_event({
		"event": "gym_turn",
		"scenario_id": str(Game.current_scenario_id),
		"construct_id": Competency.TAG_SKILL.get(tag, ""),
		"persona_id": str(student.get("pid", "")),
		"turn": _turns,
		"move": {"tag": tag, "input_mode": input_mode, "text": free_text, "wait_ms": wait_ms},
		"judge": {"targets": targets, "wait_ok": wait_ok},
		"student_state": {
			"understanding": float(student.get("u", 0.0)),
			"restless": float(student.get("restless", 0.0)),
			"resolved": bool(student.get("resolved", false)),
			"target_label": str(student.get("target_label", "")),
		},
		"room_state": {"composure": composure, "order": order},
		"student_text": student_text,
		"llm_response": resp,
	})

func _gym_scenario_context(active_student: Dictionary) -> Dictionary:
	var objective_labels: Array = []
	for o in scenario.get("objectives", []):
		if typeof(o) == TYPE_DICTIONARY and str(o.get("label", "")) != "":
			objective_labels.append(str(o.get("label", "")))
	var targets: Array = []
	for s in students:
		targets.append({
			"persona_id": str(s.get("pid", "")),
			"name": str(s.get("name", "Student")),
			"target_label": str(s.get("target_label", "")),
			"opening_line": str(s.get("opening_line", "")),
			"win_moves": s.get("win_moves", []),
			"resolved": bool(s.get("resolved", false)),
			"understanding": float(s.get("u", 0.0)),
			"restless": float(s.get("restless", 0.0)),
		})
	return {
		"id": str(scenario.get("id", Game.current_scenario_id)),
		"title": str(scenario.get("title", "Current capstone")),
		"format": str(scenario.get("format", "discussion")),
		"arrangement": str(scenario.get("arrangement", "")),
		"objectives": objective_labels,
		"backdrop": str(scenario.get("backdrop", "")),
		"story_hook": str(scenario.get("story_hook", "")),
		"pod_targets": targets,
		"active_student": {
			"persona_id": str(active_student.get("pid", "")),
			"name": str(active_student.get("name", "Student")),
			"target_label": str(active_student.get("target_label", "")),
			"opening_line": str(active_student.get("opening_line", "")),
			"win_moves": active_student.get("win_moves", []),
			"understanding": float(active_student.get("u", 0.0)),
			"restless": float(active_student.get("restless", 0.0)),
		},
	}

func _move_gloss(tag: String, input_mode: String = "menu", free_text: String = "") -> String:
	if input_mode == "free_text" and free_text.strip_edges() != "":
		return free_text
	match tag:
		"elicit":
			return "Can you walk me through how you are thinking?"
		"extend":
			return "What if you take that one step further?"
		"revoice":
			return "So what I hear you saying is..."
		"tell":
			return "Here, let me just show you."
		"praise":
			return "I like how you explained that step."
		"redirect":
			return "Okay, eyes back on the task."
		"wait":
			return "(waits quietly)"
	return "I address the student."

func _set_move_buttons_disabled(disabled: bool) -> void:
	for b in _buttons:
		b.disabled = disabled
	if _send_btn != null:
		_send_btn.disabled = disabled
	if _mic_btn != null:
		_mic_btn.disabled = disabled or not VoiceInput.is_supported()
	if _text_input != null:
		_text_input.editable = not disabled
	if _type_toggle != null:
		_type_toggle.disabled = disabled
	for b in _item_buttons:
		b.disabled = disabled or not GameState.can_use_item(str(b.get_meta("item_id", "")), "gym")

## New edition: the moves for the Trace, with what each student really said and with the move that ended it.
var _heard: Array = []
var _last_one := {}
func _told() -> Array:
	if not Edition.on():
		return _move_history
	var all := _move_history.duplicate(true)
	for i in mini(all.size(), _heard.size()):
		all[i]["reaction"] = _heard[i]
	return all + ([_last_one] if not _last_one.is_empty() else [])

func _check_end() -> void:
	var all_resolved := true
	for s in students:
		if not s.get("resolved", false):
			all_resolved = false
	if all_resolved:
		_finish(true)
	elif composure <= 0.0 or order <= 0.0:
		_finish(false)

func _finish(won: bool) -> void:
	_over = true
	if Edition.on():
		_outcome_chip.visible = false            # it may be about an earlier move
	for b in _buttons:
		b.disabled = true
	var resolved := 0
	for s in students:
		if s.get("resolved", false):
			resolved += 1
	Telemetry.log_event({"event": "gym_resolve", "scenario_id": str(Game.current_scenario_id),
		"won": won, "resolved": resolved, "total": students.size(), "order": order, "composure": composure})
	Telemetry.upload_competency()
	Telemetry.flush()
	if won:
		var badge := str(scenario.get("badge", ""))
		var reward := {}
		var cleared := not Edition.on() or Edition.clears(GameState._rank_for_score(resolved * 60 + int(round(composure + order))))
		if badge != "" and cleared:
			reward = GameState.award_badge(badge)
			GameState.note_cleared(str(Game.current_scenario_id))
			if bool(reward.get("level_up", false)):
				_result.text = "Level %d reached. Upgrade point earned." % int(reward.get("level_after", GameState.teacher_level))
		if _practice_goal_active:
			GameState.add_teacher_xp(50, "practice_goal:%s" % str(Game.current_scenario_id))
		var score := resolved * 60 + int(round(composure + order))
		var run_record := GameState.record_leaderboard({
			"scenario_id": str(Game.current_scenario_id),
			"title": str(scenario.get("title", "Capstone")),
			"mode": "Gym",
			"badge": badge,
			"score": score,
			"detail": "%d/%d reached  Order %d%%  Composure %d%%" % [resolved, students.size(), int(order), int(composure)],
			"level_up": bool(reward.get("level_up", false)),
			"trace": Game.evidence_trace_from_moves(_told()),
			"trace_steps": Game.evidence_trace_steps_from_moves(_told()),
		})
		Sfx.play("win")
		_coach.text = "Coach Vee: you kept the whole room and got to every kid. That's the capstone."
		if not cleared:
			_coach.text = "Coach Vee: you finished, but a D doesn't clear the mission. Try it again."
		_show_complete_panel(cleared, resolved, reward, run_record)
	else:
		_coach.text = "Coach Vee: the room got away from you. %d of %d reached. Move around faster." % [resolved, students.size()]
		_show_complete_panel(false, resolved, {}, {})

func _show_complete_panel(won: bool, resolved: int, reward: Dictionary, run_record: Dictionary) -> void:
	for b in _buttons:
		b.visible = false
	for b in _item_buttons:
		b.visible = false
	if _text_input != null:
		_text_input.visible = false
	if _send_btn != null:
		_send_btn.visible = false
	if _mic_btn != null:
		_mic_btn.visible = false
	if _type_toggle != null:
		_type_toggle.visible = false
	if _dialogue != null:
		_dialogue.visible = false
	if _result != null:
		_result.visible = false
	if _coach != null:
		_coach.visible = false
	(_layer.get_node("Leave") as Button).visible = false
	var hub := func(): Narrative.go_hub_with_outro(scenario, won)
	var foot := [{"label": "Return to hub", "cb": hub},
		# Coached rehearsal loop: talk it through with Coach Vee, then re-run immediately.
		{"label": "Coach Vee  >", "primary": true, "cb": func():
			CoachCard.open(self, _move_history, str(scenario.get("id", Game.current_scenario_id)),
				func(): SceneRouter.change_scene("res://scenes/encounter/GymEncounter.tscn", {"scenario": scenario}), hub)}]
	if Edition.on():
		foot.push_front({"label": "What they needed", "cb": func(): load("res://scenes/new_edition/NeedsList.gd").open(get_node("GymComplete"),
			students.map(func(s): return {"name": s["name"], "need": s["target_label"], "reached": s["resolved"]}))})
	var page := ModeReview.crisis(self, won, run_record, reward, {"title": UiText.mission_name(str(scenario.get("title", "Capstone"))), "badge": str(scenario.get("badge", "")),
		"score": resolved * 60 + int(round(composure + order)), "reached": resolved, "of": students.size(),
		"order": order, "composure": composure / GameState.max_composure() * 100.0}, _move_history, foot)
	_play_ending(won, page)

## The capstone closes on its own scene before the debrief. The result is already decided, saved
## and logged; any key or tap goes straight to the debrief.
func _play_ending(won: bool, overlay: Control) -> void:
	_ending = true
	_ending_ms = Time.get_ticks_msec()
	overlay.process_mode = Node.PROCESS_MODE_DISABLED     # its stamp starts when it is seen
	overlay.modulate.a = 0.0
	_layer.modulate.a = 0.0
	_row.ended.connect(func():
		_ending = false
		overlay.process_mode = Node.PROCESS_MODE_INHERIT
		overlay.modulate.a = 1.0
		(overlay.get_meta("card").get_meta("focus") as Button).grab_focus()
		if Juice.motion_ok():
			_layer.create_tween().tween_property(_layer, "modulate:a", 1.0, 0.25)
		else:
			_layer.modulate.a = 1.0, CONNECT_ONE_SHOT)
	_row.play_finale(won, students.map(func(s): return str(s["win_line"])))

# --- view --------------------------------------------------------------------

func _refresh() -> void:
	_set_fill(_comp_fill, composure / GameState.max_composure())
	_set_fill(_order_fill, order / 100.0)
	_row.set_state(order / 100.0, composure / GameState.max_composure(), students.map(func(s): return s["restless"]), students.map(func(s): return s["resolved"]))
	for s in students:
		_set_fill(s["ufill"], float(s["u"]))
		_set_fill(s["rfill"], float(s["restless"]))
	if sel >= 0 and sel < students.size():
		var s2: Dictionary = students[sel]
		_row.select(sel)
		_title.text = (tr("Talking with %s  (%s)") % [s2["name"], s2.get("target_label", "")]) if _need_shown() else tr("Talking with %s") % s2["name"]

func _set_fill(fill: ColorRect, frac: float) -> void:
	if fill == null:
		return
	var w: float = fill.get_meta("w", 150.0)
	var target := Vector2(w * UI_SCALE * clampf(frac, 0.0, 1.0), fill.size.y)
	if _bars_live:
		Juice.bar_to(fill, target, 0.35, 0.10)
	else:
		fill.size = target

## [text, position, colour] for the class bars that moved this turn.
func _bar_deltas(before: Array) -> Array:
	var out: Array = []
	var now := [composure, order]
	var fills := [_comp_fill, _order_fill]
	for i in range(fills.size()):
		var d := int(round(float(now[i]) - float(before[i])))
		var fill: ColorRect = fills[i]
		if d == 0 or fill == null:
			continue
		var col := Color(0.55, 0.95, 0.60) if d > 0 else Color(1.0, 0.62, 0.52)
		var w: float = fill.get_meta("w", 150.0)
		out.append([_signed(d), fill.position + Vector2((w + 4.0) * UI_SCALE, -4.0 * UI_SCALE), col])
	return out

# --- turn-resolution beat ------------------------------------------------------

## Outcome cue + chip + bars easing + floating deltas, then control comes back.
## Judgment and logging already happened; any press skips to the end.
func _play_turn_beat(kind: String, deltas: Array) -> void:
	var beat := TurnBeat.new()
	beat.at(0.10, func():
		Sfx.play(TurnBeat.cue(kind))
		_row.hit(kind, sel)
		Juice.show_outcome(_outcome_chip, kind)
		for d in deltas:
			Juice.float_text(_layer, d[0], d[1], d[2], int(7 * UI_SCALE)))
	Juice.play_beat(self, beat)

## Any press finishes a running beat first (and is not also used as a click).
func _input(event: InputEvent) -> void:
	if _ending:
		if InputFeel.is_skip_press(event) and Time.get_ticks_msec() - _ending_ms > 1200:   # not the press meant for the last move
			_row.skip_finale()
		get_viewport().set_input_as_handled()
		return
	if InputFeel.is_skip_press(event) and Juice.skip_beats(self):
		get_viewport().set_input_as_handled()

## Number keys choose a move directly (menu mode only).
func _unhandled_key_input(event: InputEvent) -> void:
	if LeavePrompt.key(self, event, not _over):
		get_viewport().set_input_as_handled()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if _over or _type_mode or (_text_input != null and _text_input.visible) or focused is LineEdit or focused is TextEdit or LeavePrompt.open_on(self) != null:
		return
	if InputFeel.press_hotkey(_buttons, event):
		get_viewport().set_input_as_handled()

func _signed(n: int) -> String:
	return "+%d" % n if n > 0 else str(n)
