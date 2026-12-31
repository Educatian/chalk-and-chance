extends Control
const NetGuard = preload("res://scripts/NetGuard.gd")
const Edition = preload("res://scripts/Edition.gd")
const Content = preload("res://scripts/Content.gd")
const Cast = preload("res://scripts/Cast.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const ClassRow = preload("res://scenes/encounter/LessonRow.gd")
const HubUi = preload("res://scenes/ui/HubUi.gd")
const UiText = preload("res://scripts/UiText.gd")
## Lecture (direct-instruction) mode: the rhythm of PRESENT vs CHECK-FOR-UNDERSTANDING.
## Students REACT (portrait affect swap + emote bubble + bob) to your pacing, questions, and
## whether they follow. See LECTURE_DESIGN.md.

const Art = preload("res://scripts/Art.gd")
const PixelUi = preload("res://scripts/PixelUi.gd")
const Narrative = preload("res://scripts/Narrative.gd")
const CoachCard = preload("res://scenes/ui/CoachCard.gd")
const Scaffold = preload("res://scripts/Scaffold.gd")
const ModeReview = preload("res://scripts/ModeReview.gd")
const LeavePrompt = preload("res://scenes/encounter/LeavePrompt.gd")
const CompactButtonStyle = preload("res://scenes/encounter/CompactButtonStyle.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const Hands = preload("res://scripts/Hands.gd")
const ChalkBar = preload("res://scenes/encounter/hands/ChalkBar.gd")
const TeacherTalk = preload("res://scripts/TeacherTalk.gd")
const TurnBeat = preload("res://scripts/TurnBeat.gd")
const UI_SCALE := 2.0
const ITEM_W := 33.0
const MOVES := [
	["Present", "present"], ["Question", "ask"], ["Wait", "wait"],
	["Repair", "reexplain"], ["Check", "poll"],
]
## Picture and one-line hint for each move, as in a one-to-one talk.
const MOVE_LOOK := {
	"present": ["res://assets/v3/ui/move_present.png", "add one small idea"],
	"ask": ["res://assets/v2/ui/move_elicit.png", "ask one student"],
	"wait": ["res://assets/v2/ui/move_wait.png", "give thinking time"],
	"reexplain": ["res://assets/v2/ui/move_redirect.png", "say it another way"],
	"poll": ["res://assets/v3/ui/move_check.png", "see who's with you"],
}

var scenario: Dictionary = {}
var students: Array = []          # {pid,name,comp,called,reacted, spr, emote, x,y}
var sel := 0
var progress := 0.0
var comprehension := 35.0
var attention := 100.0
var composure := 100.0
var consec_present := 0
var _ready_ms := 0
var _over := false
var _scenario_context: Dictionary = {}
var _lecture_history: Array = []
var _move_history: Array = []
var _llm_busy := false
var _next_input_mode := "menu"
var _next_free_text := ""
var _last_turn_payload: Dictionary = {}

var _http: HTTPRequest
var _layer: Control
var _row: Node2D            # the class itself (ClassRow)
var _follow: Control
var _title: Label
var _bars := {}            # key -> ColorRect fill
var _bar_vals := {}        # key -> Label showing numeric %
var _delta_labels := {}    # key -> active floating delta Label (replaced on rapid spam)
var _dialogue: Label
var _coach: Label
var _result: Label
var _wait_label: Label
var _wait_fill: ColorRect
var _wait_bg: ColorRect
var _scaffold := {"level": 3, "name": "Full", "reason": ""}
var _scaffold_badge: Label
## Evidence contract for lecture turns (Study 1 audit, 2026-09-13): every move is logged
## with an opportunity id/label, the productive-move judgement, rule version, attempt ids
## and before/after class state, so the widest sample can join the measurement model.
const EVIDENCE_RULE_VERSION := "lecture-rules-v2"
var _attempt_id := ""
var _scenario_attempt := 0
var _last_evidence: Dictionary = {}
var _buttons: Array = []
var _outcome_chip: Label = null
var _bars_live := false
var _text_input: LineEdit = null
var _send_btn: Button = null
var _mic_btn: Button = null
var _type_toggle: Button = null
var _type_mode := false
var _item_buttons: Array = []
var _wait_item_ready := false
var _chalk_btn: Button = null      # hands on: draw the next part yourself (see scripts/Hands.gd)
var _wipe_btn: Button = null
var _chalk: Control = null
var _chalk_ms := 0
var _chalk_hidden: Array = []
var _practice_goal_active := false
var _target_comprehension := 60.0

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 16.0
	add_child(_http)
	_http.request_completed.connect(_on_lecture_reply)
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
	_scenario_context = _build_scenario_context(-1)
	for entry in scenario.get("roster", []):
		students.append({"pid": str(entry.get("id", "")), "name": str(entry.get("name", "?")),
			"comp": 0.3, "called": false})
	_apply_adaptive_difficulty()
	_build_ui()
	_arm_turn()
	_refresh()
	_bars_live = true
	var sid := str(scenario.get("id", Game.current_scenario_id))
	_scenario_attempt = GameState.note_attempt("lecture:" + sid)
	_attempt_id = "%s-%d-%d" % [sid, int(Time.get_unix_time_from_system()), randi() % 100000]
	_scaffold = Scaffold.level_for(["elicit_reasoning", "wait_time", "formative_check", "restraint"])
	_apply_scaffold()
	CoachCard.show_focus_banner(self, str(scenario.get("id", Game.current_scenario_id)))

## Lecture supports fade with the measured pacing/check/wait skills.
func _apply_scaffold() -> void:
	var lvl := int(_scaffold["level"])
	if _scaffold_badge == null:
		_scaffold_badge = _label("", Vector2(404, 6), UiText.S_MICRO, Color.WHITE)
		_scaffold_badge.mouse_filter = Control.MOUSE_FILTER_PASS
		PixelUi.scale_tree(_scaffold_badge, UI_SCALE)
	_scaffold_badge.text = Scaffold.badge_text(lvl, false)
	_scaffold_badge.tooltip_text = str(_scaffold.get("reason", ""))
	_scaffold_badge.add_theme_color_override("font_color", Scaffold.badge_color(lvl, false))
	if _result != null:
		_result.text = "Present, wait, then Question or Check. Repair if they fall behind." if lvl == Scaffold.FULL else ""
	if _wait_label != null:
		_wait_label.visible = lvl >= Scaffold.PARTIAL
	if _wait_fill != null:
		_wait_fill.visible = lvl >= Scaffold.LIGHT
		_wait_bg.visible = lvl >= Scaffold.LIGHT

func _apply_adaptive_difficulty() -> void:
	var d := Game.adaptive_difficulty(["formative_check", "wait_time", "restraint"])
	var level := str(d.get("level", "standard"))
	if level == "scaffold":
		comprehension = clampf(comprehension + 6.0, 0.0, 100.0)
		attention = clampf(attention + 4.0, 0.0, 100.0)
		_target_comprehension = 55.0
	elif level == "challenge":
		comprehension = clampf(comprehension - 5.0, 0.0, 100.0)
		attention = clampf(attention - 7.0, 0.0, 100.0)
		_target_comprehension = 68.0
	else:
		_target_comprehension = 60.0

func _build_scenario_context(selected_index: int) -> Dictionary:
	var objective_labels: Array = []
	for o in scenario.get("objectives", []):
		if typeof(o) == TYPE_DICTIONARY and str(o.get("label", "")) != "":
			objective_labels.append(str(o.get("label", "")))
	var roster_briefs: Array = []
	for entry in scenario.get("roster", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var pid := str(entry.get("id", ""))
		var base := _read_persona(pid)
		roster_briefs.append({
			"persona_id": pid,
			"role_id": str(base.get("role_id", "")),
			"name": str(entry.get("name", base.get("display_name", "Student"))),
			"target_label": str(base.get("target_label", "")),
			"opening_line": str(base.get("opening_line", "")),
		})
	var active := {}
	if selected_index >= 0 and selected_index < students.size():
		var s: Dictionary = students[selected_index]
		var base2 := _read_persona(str(s.get("pid", "")))
		active = {
			"persona_id": str(s.get("pid", "")),
			"role_id": str(base2.get("role_id", "")),
			"name": str(s.get("name", "Student")),
			"target_label": str(base2.get("target_label", "")),
			"opening_line": str(base2.get("opening_line", "")),
		}
	return {
		"id": str(scenario.get("id", Game.current_scenario_id)),
		"title": str(scenario.get("title", "Current lecture")),
		"format": str(scenario.get("format", "lecture")),
		"arrangement": str(scenario.get("arrangement", "rows")),
		"objectives": objective_labels,
		"backdrop": str(scenario.get("backdrop", "")),
		"story_hook": str(scenario.get("story_hook", "")),
		"lecture_focus": scenario.get("lecture_focus", {}),
		"roster": roster_briefs,
		"active_student": active,
	}

func _read_persona(pid: String) -> Dictionary:
	return Cast.persona(scenario, pid)

# --- UI ----------------------------------------------------------------------

func _build_ui() -> void:
	_plate("plate", Rect2(4, 2, 472, 17))
	_plate("plate", Rect2(4, 21, 472, 25))
	_plate("plate", Rect2(383, 19, 91, 36))        # the two buttons are taller than the bar: their own piece of it
	_plate("speech", Rect2(6, 164, 468, 42))
	_plate("plate", Rect2(6, 207, 468, 20))
	_title = _label(UiText.mission_name(str(scenario.get("title", "Lesson"))), Vector2(10, 4), UiText.S_TITLE, Color(0.97, 0.93, 0.85))
	_title.size = Vector2(388, 12)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_override("font", UiKit.pixel_font())

	_make_bar("progress", "Progress", 0, Color("5fbf6a"))
	_make_bar("comp", "Comprehension", 1, Color("5b9be0"))
	_make_bar("attn", "Attention", 2, Color("f0bd4a"))
	_make_bar("composure", "Composure", 3, Color("ec7c86"))

	_wait_label = _label(_wait_label_text(false), Vector2(296, 24), UiText.S_CAPTION, Color(0.8, 0.85, 0.95))
	var wbg := ColorRect.new()
	_wait_bg = wbg
	wbg.position = Vector2(296, 36)
	wbg.size = Vector2(90, 6)
	wbg.color = Color(0, 0, 0, 0.5)
	wbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(wbg)
	_wait_fill = ColorRect.new()
	_wait_fill.position = Vector2(296, 36)
	_wait_fill.size = Vector2(0, 6)
	_wait_fill.color = Color(0.55, 0.56, 0.62)
	_wait_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_wait_fill)

	# Student row, reactive portraits.
	var n := students.size()
	var slot := 460.0 / float(max(1, n))
	_row = ClassRow.new()
	add_child(_row)
	move_child(_row, _layer.get_index())
	_row.build("lecture", students.map(func(s): return s["pid"]), Rect2(20, 92, 920, 232), "lesson")
	UiText.keep_centered(_row)
	_row.enter()
	_follow = Control.new()              # names and tap areas move with the class when the view does
	_follow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_follow)
	_layer.move_child(_follow, 0)
	_row.follow = _follow
	_build_chalk_button()
	for i in range(n):
		var foot := float(_row.spots[i]["foot"]) / UI_SCALE
		var btn := Button.new()
		btn.flat = true
		btn.position = Vector2(10.0 + i * slot, foot - 74)
		btn.size = Vector2(slot - 2, 74)
		btn.pressed.connect(_select.bind(i))
		_follow.add_child(btn)
		var nm := _label(students[i]["name"], Vector2(10.0 + i * slot, foot - 13), UiText.S_BODY, Color("2a2030"))
		nm.size = Vector2(slot, 10)
		nm.clip_text = true
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.reparent(_follow, false)

	var dialogue_box := Rect2(Vector2(8, 165), Vector2(464, 41))
	var dialogue_text := Rect2(Vector2(16, 169), Vector2(448, 26))
	var dbg := ColorRect.new()
	dbg.name = "DialogueBubble"
	dbg.position = dialogue_box.position
	dbg.size = dialogue_box.size
	dbg.color = Color(0, 0, 0, 0)   # the chalkboard panel behind provides the box
	dbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(dbg)
	_dialogue = _label("The class looks up at you. Start with one small idea.", dialogue_text.position, 9, Color("221a2c"))
	_dialogue.name = "DialogueText"
	_dialogue.size = dialogue_text.size
	_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue.set_meta("qa_container_rect", dialogue_box)
	_dialogue.set_meta("qa_text_rect", dialogue_text)
	_dialogue.set_meta("qa_min_padding", 4.0)
	_outcome_chip = Juice.make_outcome_chip(_layer, Vector2(12, 212), Vector2(52, 9), 5)
	_result = _label("Present, wait, then Question or Check. Repair if they fall behind.", Vector2(12, 212), UiText.S_CAPTION, Color(0.96, 0.86, 0.50))
	_result.size = Vector2(456, 9)
	_outcome_chip.set_meta("shift_labels", [_result])
	_result.clip_text = true
	_coach = _label("Coach Vee: if you're ahead of them, Repair. If not, Check.", Vector2(12, 224), UiText.S_MICRO, Color(0.72, 0.92, 0.78))
	_coach.size = Vector2(456, 8)
	_coach.clip_text = true
	_coach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coach.visible = false

	# Every target is at least 31 units (44 px on an 844x390 phone). Equipped items sit on the
	# teacher's side of the same row, and the moves share what is left.
	var bags := mini(GameState.equipped_item_ids().size(), Items.MAX_EQUIPPED)
	var room := 468.0 - bags * (ITEM_W + 2.0)
	var move_w := floorf((room - 8.0) / 5.0)
	for i in range(MOVES.size()):
		var b := Button.new()
		b.text = MOVES[i][0]
		b.position = Vector2(6.0 + i * (move_w + 2.0), 229)
		b.size = Vector2(move_w, 32)
		b.clip_text = true
		var look: Array = MOVE_LOOK[str(MOVES[i][1])]
		UiKit.style_move_button(b, UiText.S_CAPTION, look[0], look[1] if move_w >= 88.0 else "", UiText.S_TINY, move_w - 8.0)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.get_theme_stylebox(st).content_margin_bottom = 12          # these are a little lower than in a talk
		if move_w < 88.0:
			UiKit.name_only(b)
		InputFeel.add_hotkey_badge(b, i, UiText.S_TINY)
		b.set_meta("sfx_press", "commit")
		b.pressed.connect(_pressed.bind(str(MOVES[i][1])))
		_layer.add_child(b)
		b.size = Vector2(move_w, 32)   # re-apply once themed fonts resolve in the tree
		_buttons.append(b)
	if not _buttons.is_empty():
		_buttons[0].grab_focus.call_deferred()

	_text_input = LineEdit.new()
	_text_input.keep_editing_on_text_submit = true      # the next sentence can be typed at once
	_text_input.position = Vector2(6, 229)
	_text_input.size = Vector2(room - 98.0, 32)
	_text_input.placeholder_text = "Type what you'd say to the class."
	_text_input.add_theme_font_size_override("font_size", 8)
	_text_input.visible = false
	_text_input.text_submitted.connect(func(_t): _on_type_submit())
	_layer.add_child(_text_input)

	_mic_btn = Button.new()
	_mic_btn.text = "Mic"
	_mic_btn.position = Vector2(room - 90.0, 229)
	_mic_btn.size = Vector2(46, 32)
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
	_mic_btn.size = Vector2(46, 32)

	_send_btn = Button.new()
	_send_btn.text = "Say"
	_send_btn.position = Vector2(room - 42.0, 229)
	_send_btn.size = Vector2(46, 32)
	_send_btn.clip_text = true
	CompactButtonStyle.apply(_send_btn, UiText.S_CAPTION)
	_send_btn.visible = false
	_send_btn.pressed.connect(_on_type_submit)
	_layer.add_child(_send_btn)
	_send_btn.size = Vector2(46, 32)

	_type_toggle = Button.new()
	_type_toggle.text = "Type"
	_type_toggle.position = Vector2(429, 21)
	_type_toggle.size = Vector2(41, 32)
	CompactButtonStyle.apply(_type_toggle, UiText.S_CAPTION, true)
	_type_toggle.pressed.connect(_toggle_input_mode)
	_layer.add_child(_type_toggle)
	_type_toggle.size = Vector2(41, 32)
	_layer.add_child(LeavePrompt.button(self, Rect2(386, 21, 41, 32), func(): return not _over))

	_build_item_row()
	PixelUi.scale_tree(_layer, UI_SCALE)
	for tool in ([[_chalk_btn, "Draw"], [_wipe_btn, "Redraw"]] if _chalk_btn != null else []):
		_name_tool(tool[0], tool[1])
	UiText.keep_centered(_layer)

# --- hands on: draw it yourself (optional, unscored) ---------------------------------------------

## A stick of chalk (a marker in the US room) on one side of the board and the eraser on the other.
## Chalk makes the ordinary Present move, the eraser the ordinary Repair move. Both sit there from
## the start; until something is on the board there is nothing for the eraser to do.
func _build_chalk_button() -> void:
	if not Hands.on() or not _row.board.fractions:
		return
	_chalk_btn = _board_tool("Chalk", 125.0, "chalk" if _row.style() == "kr" else "marker", 8)
	_chalk_btn.pressed.connect(_open_chalk.bind(false))
	_wipe_btn = _board_tool("Eraser", 356.0, "eraser", 7)
	_wipe_btn.pressed.connect(_open_chalk.bind(true))
	_wipe_btn.disabled = true

func _board_tool(what: String, x: float, icon: String, key: int) -> Button:
	var b := Hands.unlogged(Button.new())
	b.name = what
	b.position = Vector2(x, 47)
	b.size = Vector2(32, 32)
	CompactButtonStyle.apply(b, UiText.S_CAPTION)
	PixelUi.add_centered_icon(b, Art.tex("res://assets/v3/ui/%s.png" % icon), 3.0)
	InputFeel.add_hotkey_badge(b, key, UiText.S_TINY)
	_follow.add_child(b)
	return b

## What a board tool does, on a small plate under it (final pixels: made after the page is scaled).
func _name_tool(b: Button, what: String) -> void:
	var l := Label.new()
	l.text = what
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("fdf8ea"))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("221a2c")
	l.add_theme_stylebox_override("normal", plate)
	b.add_child(l)
	l.position = Vector2(-2, b.size.y - 2)
	l.size = Vector2(b.size.x + 4, 18)

func _open_chalk(again: bool) -> void:
	if _over or _chalk != null or _type_mode or _chalk_btn == null or (again and _row.board.parts == 0):
		return
	Juice.skip_beats(self)
	_chalk = ChalkBar.new()
	if again:
		_chalk.setup(_row.board.current(), _row.style() == "kr", _row.board.bar_ink(), _row.board.snapshot(), _row.board.other_way())
	else:
		_chalk.setup(_row.board.upcoming(), _row.style() == "kr", _row.board.bar_ink())
	_chalk.closed.connect(_close_chalk)
	_chalk.cell_done.connect(func(): _row.watch())
	_chalk.drawn.connect(func(cells: Array):
		_row.board.by_hand = cells
		_on_move("reexplain" if again else "present"))
	_layer.add_child(_chalk)
	_chalk.position = Vector2(16, 326)
	_chalk_ms = Time.get_ticks_msec()
	_chalk_hidden = []
	for b in _buttons + _item_buttons + [_type_toggle, _chalk_btn, _wipe_btn]:
		if (b as Control).visible:
			(b as Control).visible = false
			_chalk_hidden.append(b)
	Sfx.play("lift")
	_chalk.grab_focus()
	if Juice.motion_ok():
		_chalk.position.y = 548.0
		_chalk.create_tween().tween_property(_chalk, "position:y", 326.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _close_chalk() -> void:
	if _chalk == null:
		return
	_hold_wait_clock()
	_chalk.queue_free()
	_chalk = null
	for b in _chalk_hidden:
		(b as Control).visible = true
	_chalk_hidden = []
	_buttons[0].grab_focus()

## The wait clock stands still while you draw, so drawing neither earns wait time nor costs it.
func _hold_wait_clock() -> void:
	if _chalk == null:
		return
	var now := Time.get_ticks_msec()
	_ready_ms += now - _chalk_ms
	_chalk_ms = now

func _build_item_row() -> void:
	var x := 474.0 - mini(GameState.equipped_item_ids().size(), Items.MAX_EQUIPPED) * (ITEM_W + 2.0) + 2.0
	var y := 229.0
	for id in GameState.equipped_item_ids():
		var item_id := str(id)
		var b := Button.new()
		b.position = Vector2(x, y)
		b.size = Vector2(ITEM_W, 32)
		b.set_meta("item_id", item_id)
		b.tooltip_text = tr("%s x%d\n%s") % [Items.name_for(item_id), GameState.item_count(item_id), Items.desc_for(item_id)]
		b.disabled = not GameState.can_use_item(item_id, "lecture")
		CompactButtonStyle.apply(b, UiText.S_CAPTION)
		b.pressed.connect(_use_item.bind(item_id))
		var tex := Art.tex(Items.icon_for(item_id))
		if tex != null:
			PixelUi.add_centered_icon(b, tex, 7.0)
		else:
			b.text = Items.short_name_for(item_id)
			b.add_theme_font_size_override("font_size", 6)
		_layer.add_child(b)
		_item_buttons.append(b)
		x += ITEM_W + 2.0

func _refresh_item_buttons() -> void:
	for b in _item_buttons:
		var id := str(b.get_meta("item_id", ""))
		if id != "":
			b.disabled = not GameState.can_use_item(id, "lecture") or _over
			b.tooltip_text = tr("%s x%d\n%s") % [Items.name_for(id), GameState.item_count(id), Items.desc_for(id)]

func _use_item(id: String) -> void:
	if _over:
		return
	var result := GameState.use_item(id, "lecture", {"scenario_id": str(Game.current_scenario_id), "selected": sel})
	Telemetry.log_event({"event": "item_used" if bool(result.get("ok", false)) else "item_blocked",
		"item_id": id, "scope": "lecture", "selected": sel, "remaining": int(result.get("remaining", GameState.item_count(id)))})
	if not bool(result.get("ok", false)):
		_result.text = "You can't use that right now."
		return
	match id:
		"breathing_reset":
			var gain := 22.0 if GameState.teacher_profile_id == "steady" else 18.0
			composure = clampf(composure + gain, 0.0, GameState.max_composure())
			_result.text = "Breathing Reset  |  Composure +%d%s" % [int(gain), " profile bonus" if gain > 18.0 else ""]
			_coach.text = "Coach Vee: good reset. Next, something small that shows you what they know."
		"quiet_signal":
			var signal_gain := 22.0 if GameState.teacher_profile_id == "steady" else 18.0
			attention = clampf(attention + signal_gain, 0.0, 100.0)
			_result.text = "Quiet Signal  |  Attention +%d%s" % [int(signal_gain), " profile bonus" if signal_gain > 18.0 else ""]
			_coach.text = "Coach Vee: they know that signal. Room's back, and nobody had to get loud."
			_react_many("thinking", "dots", students.size())
		"noticing_lens":
			var s: Dictionary = students[sel] if sel >= 0 and sel < students.size() else {}
			_result.text = "Noticing Lens  |  check the highlighted student"
			_coach.text = "Coach Vee: look at %s. If you've gotten ahead of them, re-explain before you ask anything harder." % str(s.get("name", "the highlighted student"))
		"equity_snapshot":
			for i in range(students.size()):
				if not bool(students[i].get("called", false)):
					_select(i)
					break
			var equity_gain := 6.0 if GameState.teacher_profile_id == "equity" else 0.0
			attention = clampf(attention + equity_gain, 0.0, 100.0)
			_result.text = "Equity Snapshot  |  marked someone who hasn't talked yet%s" % ("  |  Attention +6" if equity_gain > 0.0 else "")
			_coach.text = "Coach Vee: they haven't said a word yet. Ask them next."
		"wait_meter_pin":
			_wait_item_ready = true
			_result.text = "Wait Meter Pin  |  next move counts as a full pause"
			_coach.text = "Coach Vee: pause before you ask. More of them get a chance to think."
		"lesson_map":
			comprehension = clampf(comprehension + 5.0, 0.0, 100.0)
			composure = clampf(composure + 3.0, 0.0, GameState.max_composure())
			_result.text = "Lesson Map  |  Comprehension +5  |  Composure +3"
			_coach.text = "Coach Vee: back on the goal. Check before you go on."
		"practice_goal_card":
			_practice_goal_active = true
			_result.text = "Practice Goal set  |  finish this lecture for bonus XP"
			_coach.text = "Coach Vee: goal. Check in before you present two more chunks."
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

const BAR_W := 64.0
const BAR_H := 6.0

func _make_bar(key: String, name_txt: String, col: int, c: Color) -> void:
	var x := 10.0 + col * 71.0
	var l := _label(name_txt, Vector2(x, 24), UiText.S_CAPTION, Color("e6e2d2"))
	l.size = Vector2(44, 10)
	l.clip_text = true
	var px: int = l.get_theme_font_size("font_size")
	while px > 5 and l.get_theme_default_font().get_string_size(tr(name_txt), HORIZONTAL_ALIGNMENT_LEFT, -1, px * int(UI_SCALE)).x > 42.0 * UI_SCALE:
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	var val := _label("", Vector2(x + 41.0, 24), UiText.S_MICRO, Color("fdf8ea"))
	val.size = Vector2(24, 10)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bar_vals[key] = val
	var trough := Panel.new()
	trough.add_theme_stylebox_override("panel", UiKit.trough())
	trough.position = Vector2(x - 1, 35); trough.size = Vector2(BAR_W + 2, BAR_H + 2)
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(trough)
	var fill := ColorRect.new()
	fill.position = Vector2(x, 36); fill.size = Vector2(BAR_W, BAR_H)
	fill.color = c; fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(fill)
	_bars[key] = fill
	# Draw goal tick mark on Attention / Composure bars when a minimum threshold goal exists.
	var goal_pct := _bar_goal_pct(key)
	if goal_pct > 0.0:
		var tick := ColorRect.new()
		tick.position = Vector2(x + BAR_W * clampf(goal_pct / 100.0, 0.0, 1.0) - 0.5, 34)
		tick.size = Vector2(1.0, BAR_H + 4.0)
		tick.color = Color(1.0, 0.98, 0.86, 0.9)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.z_index = 2
		_layer.add_child(tick)

func _bar_goal_pct(key: String) -> float:
	var metric := "attention_min" if key == "attn" else "composure_min" if key == "composure" else ""
	if metric == "":
		return 0.0
	for o in scenario.get("objectives", []):
		if typeof(o) == TYPE_DICTIONARY and str(o.get("metric", "")) == metric:
			return float(o.get("target", 0.0))
	return 70.0 if key == "attn" else 60.0

# --- reactions ---------------------------------------------------------------

func _react(i: int, affect: String, emote_key: String) -> void:
	if _row != null:
		_row.react(i, affect, emote_key)

# --- turn logic --------------------------------------------------------------

func _arm_turn() -> void:
	_ready_ms = Time.get_ticks_msec()
	_refresh_item_buttons()

func _process(_delta: float) -> void:
	if _over:
		return
	_hold_wait_clock()
	var elapsed := float(Time.get_ticks_msec() - _ready_ms)
	var frac := clampf(elapsed / float(GameState.wait_threshold_ms()), 0.0, 1.0)
	if _wait_fill != null:
		_wait_fill.size = Vector2(90.0 * UI_SCALE * frac, 6.0 * UI_SCALE)
		_wait_fill.color = Color(0.30, 0.80, 0.40) if frac >= 1.0 else Color(0.55, 0.56, 0.62)
	if _wait_label != null:
		_wait_label.text = _wait_label_text(frac >= 1.0)

func _wait_label_text(ready: bool) -> String:
	var seconds := String.num(float(GameState.wait_threshold_ms()) / 1000.0, 2).trim_suffix(".0")
	return ("Wait %ss: READY" if ready else "Wait %ss, then ask") % seconds

func _select(i: int) -> void:
	if _over and Edition.on():
		return                               # a press beside the results card is not a new question
	sel = i
	_refresh()
	if _type_mode and Edition.on() and _text_input != null:
		_text_input.grab_focus.call_deferred()      # you were typing: keep typing, now to them

func _toggle_input_mode() -> void:
	_type_mode = not _type_mode
	if _type_toggle != null:
		_type_toggle.text = "Menu" if _type_mode else "Type"
	for b in _buttons + ([_chalk_btn, _wipe_btn] if _chalk_btn != null else []):
		b.visible = not _type_mode
	if _text_input != null:
		_text_input.visible = _type_mode
	if _send_btn != null:
		_send_btn.visible = _type_mode
	if _mic_btn != null:
		_mic_btn.visible = _type_mode
	if _type_mode:
		_result.text = "Type what you'd say. The game picks the closest lecture move."
		_outcome_chip.visible = false          # the last verdict is not about these words
		_text_input.grab_focus()
	elif not _buttons.is_empty():
		_buttons[0].grab_focus()
	if not _type_mode and Edition.on():
		_result.text = "Pick a move."
		_outcome_chip.visible = false

func _start_voice_input() -> void:
	if _text_input == null:
		return
	if Edition.on():
		_outcome_chip.visible = false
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
	var odd := not TeacherTalk.makes_sense(line, students.map(func(s): return s["name"]))
	var hurt := TeacherTalk.hurts(line)
	var nice: bool = Edition.on() and TeacherTalk.praises(line)
	var off: bool = Edition.on() and _row.board.fractions and not odd and not hurt and not nice and not TeacherTalk.on_topic(line, students.map(func(s): return s["name"]))
	var wrong := TeacherTalk.wrong_math(line)
	if odd or hurt or wrong or nice or off or Edition.on() and TeacherTalk.settles(line) and not line.contains("?"):      # no turn is spent on it
		_result.text = "That's not about fractions. Ask or tell them something about the board." if off else "They didn't catch that. Say it as you would in class." if odd else "That would hurt them. Say it another way." if hurt else "Check the math in that before you say it to them." if wrong \
			else "Kind words. They cost no turn here. Now teach, ask, wait or check." if nice else "This lesson has no move for that. Teach, ask, wait or check."
		_outcome_chip.visible = false
		Sfx.play("bump", -6.0)
		_text_input.select_all()
		return
	_text_input.clear()
	_next_input_mode = "free_text"
	_next_free_text = line
	var named := _named_in(line)
	if named >= 0:
		_select(named)
	_on_move(_classify_lecture_text(line))

var _pauses := 0                   # moves made after a full pause
var _checked_all := false          # one Check hears everybody
var _drew := false                 # the last move was drawn by hand
var _why_said := false
var _asked := ""                   # what you typed, so the answer fits it

## What a student who follows says about the figure that is on the board right now.
func _answer(who: String) -> String:
	var asked := _asked.to_lower()
	if _row.board.fractions and _row.board.parts == 0 and Edition.on():
		var empty_frac := _other_fraction(asked, [])
		if not empty_frac.is_empty():
			return tr("%s: \"Nothing's on the board yet, but for %d/%d I'd cut a strip into %d equal parts and shade %d.\"") % [who, empty_frac[0], empty_frac[1], empty_frac[1], empty_frac[0]]
		if asked.contains("bottom") or asked.contains("denominator") or asked.contains("분모"):
			return tr("%s: \"Nothing's drawn yet, but the bottom number tells how many equal parts make one whole.\"") % who
		return tr("%s: \"Put a fraction on the board first and I'll walk through it with you.\"") % who
	if not _row.board.fractions or _row.board.parts == 0 or not Edition.on():
		return "%s answers. They're with you." % who
	var f: Array = _row.board.current()
	var n := students.filter(func(s): return s.get("called", false)).size()
	if asked.contains("bottom") or asked.contains("denominator") or asked.contains("분모") or asked.contains("아래"):
		return tr("%s: \"The bottom number? That's how many equal parts there are: %d.\"") % [who, f[1]]
	if ["smaller", "bigger", "larger", "greater", "less than", "more than", "작", "크", "큰", "커"].any(func(w): return asked.contains(w)):
		return tr("%s: \"When you cut it into more parts, each part gets smaller.\"") % who
	var other := _other_fraction(asked, f)
	if not other.is_empty():
		return tr("%s: \"%d/%d? Cut it in %d equal parts and take %d.\"") % [who, other[0], other[1], other[1], other[0]]
	if asked.contains("why") or asked.contains("왜") or asked.contains("explain"):
		_why_said = not _why_said
		if not _why_said:
			return tr("%s: \"All %d parts are the same size, and %d of them count. So %d/%d.\"") % [who, f[1], f[0], f[0], f[1]]
		return tr("%s: \"I think %d/%d. The parts are all the same size.\"") % [who, f[0], f[1]]
	for m in RegEx.create_from_string("[0-9]+").search_all(asked):      # numbers that are not on the board: a question of your own
		if not int(m.get_string()) in f:
			return tr("%s: \"Let me draw that one first... okay, now I see it.\"") % who
	var form: String = _row.board.form()
	if form == "line":
		return tr("%s: \"That's %d/%d. Cut it in %d and count %d from the left.\"") % [who, f[0], f[1], f[1], f[0]]
	if asked.contains("top number") or asked.contains("numerator") or asked.contains("분자"):
		n = 2
	return [tr("%s: \"That's %d/%d. %d shaded, and %d parts in all.\"") % [who, f[0], f[1], f[0], f[1]],
		tr("%s: \"%d/%d. The top number counts the shaded parts.\"") % [who, f[0], f[1]],
		tr("%s: \"I think %d/%d. The parts are all the same size.\"") % [who, f[0], f[1]]][(n - 1) % 3]

## You asked about a fraction that is not the one on the board: [top, bottom], or nothing.
func _other_fraction(asked: String, on_board: Array) -> Array:
	var m := RegEx.create_from_string("([1-9]) ?/ ?([1-9][0-2]?)").search(asked)
	var got: Array = [int(m.get_string(1)), int(m.get_string(2))] if m != null else []
	if got.is_empty():
		m = RegEx.create_from_string("(one|two|three|four|five|six|seven|a) (half|third|fourth|quarter|fifth|sixth|eighth)").search(asked)
		if m != null:
			got = [{"a": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7}[m.get_string(1)],
				{"half": 2, "third": 3, "fourth": 4, "quarter": 4, "fifth": 5, "sixth": 6, "eighth": 8}[m.get_string(2)]]
	if got.is_empty():
		m = RegEx.create_from_string("([1-9][0-2]?) ?분의 ?([1-9])").search(asked)
		got = [int(m.get_string(2)), int(m.get_string(1))] if m != null else []
	return got if not got.is_empty() and got != on_board and got[0] <= got[1] else []

## "Diego, how did you get that?" asks Diego, whoever was highlighted before.
func _named_in(line: String) -> int:
	if Edition.on():
		var at := {}
		for i in range(students.size()):
			var p := _where_named(line, str(students[i]["name"]))
			if p >= 0:
				at[p] = i
		var spots := at.keys()
		spots.sort()
		for k in range(spots.size() - 1, -1, -1):      # "Nice, Talia. Diego, why?" asks Diego: the last one called by name
			if line.substr(spots[k] + str(students[at[spots[k]]]["name"]).length()).strip_edges().begins_with(","):
				return at[spots[k]]
		return at[spots[0]] if not spots.is_empty() else -1
	for i in range(students.size()):
		var who := str(students[i]["name"])
		var re := RegEx.create_from_string("(?i)(^|[^\\p{L}])" + who + ("" if who.unicode_at(0) > 0x7f else "($|[^\\p{L}])"))
		if re != null and re.search(line) != null:
			return i
	return -1

## Where a name stands on its own in the line, or -1.
func _where_named(line: String, who: String) -> int:
	var re := RegEx.create_from_string("(?i)(?:^|[^\\p{L}])(" + who + ")" + ("" if who.unicode_at(0) > 0x7f else "(?:$|[^\\p{L}])"))
	var m := re.search(line) if re != null else null
	return m.get_start(1) if m != null else -1

func _classify_lecture_text(text: String) -> String:
	if Edition.on():
		return load("res://scripts/ReadTalk.gd").lecture(text)
	var t := text.to_lower()
	if t.find("?") >= 0 or t.find("who can") >= 0 or t.find("what do you") >= 0 or t.find("why") >= 0 or t.find("show me") >= 0:
		return "ask"
	if t.find("wait") >= 0 or t.find("take a moment") >= 0 or t.find("think time") >= 0 or t.find("pause") >= 0:
		return "wait"
	if t.find("thumb") >= 0 or t.find("poll") >= 0 or t.find("everyone") >= 0 or t.find("show your") >= 0:
		return "poll"
	if t.find("another way") >= 0 or t.find("let me try again") >= 0 or t.find("different way") >= 0 or t.find("re-explain") >= 0:
		return "reexplain"
	return "present"

## One tap too many on the story is no move.
func _pressed(tag: String) -> void:
	if not (Edition.on() and _move_history.is_empty() and Time.get_ticks_msec() - _ready_ms < 500):
		_on_move(tag)

func _on_move(tag: String) -> void:
	Juice.skip_beats(self)   # a new move lands the previous beat first
	if _over:
		return
	_close_chalk()
	if Edition.on():
		_outcome_chip.visible = false            # until this move has its own verdict
	var before := [progress, comprehension, attention, composure]
	var input_mode := _next_input_mode
	var free_text := _next_free_text
	_asked = free_text
	_next_input_mode = "menu"
	_next_free_text = ""
	var raw_wait_ms := Time.get_ticks_msec() - _ready_ms
	var wait_ms := GameState.effective_wait_ms(raw_wait_ms)
	var wait_ok := raw_wait_ms >= GameState.wait_threshold_ms()
	if _wait_item_ready:
		wait_ms = max(wait_ms, GameState.wait_threshold_ms())
		wait_ok = true
		_wait_item_ready = false
	if wait_ok:
		_pauses += 1
	if tag == "poll":
		_checked_all = true
	var drawn: bool = _row.board.by_hand.size() > 0
	var gap := progress - comprehension
	var heard: bool = tag == "ask" and sel >= 0 and sel < students.size() and bool(students[sel].get("called", false))
	var state_before := _lecture_state()
	var opportunity := _lecture_opportunity(gap)
	_row.call({"present": "present", "wait": "hush", "reexplain": "repair"}.get(tag, "_begin"))
	match tag:
		"present":
			var old_attention := attention
			progress = clampf(progress + 12.0, 0.0, 100.0)
			consec_present += 1
			attention = clampf(attention - (5.0 + 4.0 * float(consec_present)), 0.0, 100.0)
			_dialogue.text = "You present the next part of the lesson."
			_result.text = "Progress +12  |  Attention %s" % _signed(int(round(attention - old_attention)))
			if gap > 28.0:
				attention = clampf(attention - 8.0, 0.0, 100.0)
				composure = clampf(composure - 3.0, 0.0, GameState.max_composure())
				_result.text = "Progress +12  |  Attention %s" % _signed(int(round(attention - old_attention)))
				_coach.text = "Coach Vee: you're getting ahead of them. Stop and check."
				_react_many("confused", "question", 3)
			elif consec_present >= 3:
				_coach.text = "Coach Vee: that's a lot of talking. They're drifting. Ask something."
				_react_many("withdrawn", "dots", 3)
			else:
				_coach.text = "Coach Vee: good chunk. Now check in."
				_react_many("neutral", "dots", 2)
		"ask":
			if sel < 0 or sel >= students.size():
				consec_present = 0
				_result.text = "Nobody's highlighted to call on."
				_coach.text = "Coach Vee: nobody's highlighted. Do a whole-class Check."
				_refresh()
				_arm_turn()
				return
			consec_present = 0
			var old_comp := comprehension
			var old_attn := attention
			attention = clampf(attention + 14.0, 0.0, 100.0)
			var s: Dictionary = students[sel]
			if s.get("called", false):
				comprehension = clampf(comprehension + 2.0, 0.0, 100.0)
				_dialogue.text = "%s answers again. The others just listen." % s["name"]
				if Edition.on() and gap <= 25.0 and _row.board.fractions and _row.board.parts > 0:
					_dialogue.text = _answer(str(s["name"]))
				_result.text = "Question, %s  |  Comprehension +2  |  asked again" % s["name"]
				_coach.text = "Coach Vee: you've already heard from %s. Spread it to the back rows." % s["name"]
			else:
				s["called"] = true
				var bonus := 0.0
				if wait_ok:
					bonus = 4.0
				comprehension = clampf(comprehension + 6.0 + bonus, 0.0, 100.0)
				_result.text = "Question, %s  |  Comprehension %s  |  Attention %s" % [s["name"], _gain(old_comp), _signed(int(round(attention - old_attn)))]
				if gap > 25.0:
					_dialogue.text = "%s: \"Wait... I'm not sure I followed that part.\"" % s["name"]
					_coach.text = "Coach Vee: %s is behind. Re-explain before pressing on." % s["name"]
					_react(sel, "confused", "question")
				else:
					_dialogue.text = _answer(str(s["name"]))
					_coach.text = "Coach Vee: nice check%s." % (" (and you waited)" if wait_ok else "")
					_react(sel, "excited", "exclaim")
		"wait":
			attention = clampf(attention + 3.0, 0.0, 100.0)
			_dialogue.text = "You pause and give them a few seconds."
			_result.text = "Pause done. Ask your question."
			_coach.text = "Coach Vee: more of them are thinking now. Ask."
			if not wait_ok:      # it is marked "not yet", so the words must not say it is done
				_dialogue.text = "You pause, but not for long."
				_result.text = "Too short. Let the wait bar fill, then press Wait."
				_coach.text = "Coach Vee: give them the whole pause. The bar shows when."
		"reexplain":
			var old_comp2 := comprehension
			consec_present = 0
			comprehension = clampf(comprehension + 12.0, 0.0, 100.0)
			attention = clampf(attention + 6.0, 0.0, 100.0)
			composure = clampf(composure + 2.0, 0.0, GameState.max_composure())
			_dialogue.text = "You re-explain the tricky step a different way."
			_result.text = "Comprehension %s  |  you caught it" % _gain(old_comp2)
			_coach.text = "Coach Vee: you saw they were lost and fixed it."
			if Edition.on() and not _lecture_move_productive(tag, wait_ok, gap):      # marked "not yet": say why
				_result.text = "Comprehension %s  |  most of them had it already" % _gain(old_comp2)
				_coach.text = "Coach Vee: most of them had it. Keep this for when they look lost."
			_react_many("excited", "exclaim", 3)
		"poll":
			var old_comp3 := comprehension
			consec_present = 0
			comprehension = clampf(comprehension + 16.0, 0.0, 100.0)
			attention = clampf(attention + 20.0, 0.0, 100.0)
			var got_count := 0
			var unsure_count := 0
			var poll_states: Array = []
			for i in range(students.size()):
				var st_key := _poll_state_for(i)
				poll_states.append(st_key)
				if st_key == "got":
					got_count += 1
					_react(i, "excited", "exclaim")
				elif st_key == "unsure":
					unsure_count += 1
					_react(i, "confused", "question")
				else:
					_react(i, "thinking", "dots")
			set_meta("_last_poll_states", poll_states)
			_dialogue.text = tr("Whole-class check: %d got it, %d still working, %d unsure.") % [got_count, students.size() - got_count - unsure_count, unsure_count]
			_result.text = "Whole-class check  |  Comprehension %s  |  %d/%d got it" % [_gain(old_comp3), got_count, students.size()]
			_coach.text = "Coach Vee: now you can see who's with you and who needs a check-in."
	# New edition: the same check or pause twice in a row finds out nothing new.
	var spent := Edition.on() and tag in ["wait", "poll", "reexplain"] and not _move_history.is_empty() and str(_move_history[-1]["tag"]) == tag \
		and (tag != "wait" or bool(_move_history[-1]["targets"])) \
		and not (drawn and not _drew)      # a pause cut short may be done again, properly; words, then a drawing, are two ways
	_drew = drawn
	if spent:
		comprehension = before[1]
		attention = before[2]
		composure = before[3]
		_result.text = "The same move again did nothing new. Try another one."
		_coach.text = "Coach Vee: you just did that. Teach the next part, or ask someone."
	if tag == "ask":
		_row.ask(sel)
	elif tag == "poll":
		_row.show_answers(comprehension, get_meta("_last_poll_states", []))
	if not spent:
		_observe_lecture_competency(tag, wait_ok, gap)
	var productive := _lecture_move_productive(tag, wait_ok, gap) and not spent
	_move_history.append({"turn": _move_history.size() + 1, "tag": tag, "targets": productive,
		"construct": _lecture_construct(tag), "reaction": _dialogue.text, "meter": _result.text,
		"student": str(students[sel]["name"]) if tag == "ask" and sel >= 0 and sel < students.size() else "",
		"note": "" if productive else "the same move again right away, so nothing new happened" if spent else _lecture_miss_note(tag, wait_ok, gap), "scaffold": int(_scaffold["level"])})
	_last_evidence = {
		"attempt_id": _attempt_id,
		"scenario_attempt": _scenario_attempt,
		"turn_index": _move_history.size(),
		"opportunity_id": "%s:t%d" % [_attempt_id, _move_history.size()],
		"opportunity_present": opportunity != "none",
		"opportunity_type": opportunity,
		"productive_move": productive,
		"miss_reason": "" if productive else "repeated" if spent else _lecture_miss_note(tag, wait_ok, gap),
		"evidence_rule_version": EVIDENCE_RULE_VERSION,
		"state_before": state_before,
		"state_after": _lecture_state(),
		"scaffold_level": int(_scaffold["level"]),
		"target_student": str(students[sel]["pid"]) if tag == "ask" and sel >= 0 and sel < students.size() else "",
		"target_role_id": Cast.role_id(scenario, str(students[sel]["pid"])) if tag == "ask" and sel >= 0 and sel < students.size() else "",
	}
	var ev := {
		"event": "lecture_move",
		"scenario_id": str(Game.current_scenario_id),
		"construct_id": _lecture_construct(tag),
		"move": {"tag": tag, "input_mode": input_mode, "text": free_text, "wait_ms": wait_ms},
		"wait_ok": wait_ok,
		"class_state": {"progress": progress, "comprehension": comprehension, "attention": attention, "composure": composure},
	}
	ev.merge(_last_evidence)
	Telemetry.log_event(ev)
	if free_text != "" and tag != "ask":      # shown only: what you typed stays out of the record's reaction line
		_dialogue.text = tr("You say: \"%s\"") % free_text
	_refresh()
	_check_end()
	if not _over:
		_request_lecture_turn(tag, wait_ms, wait_ok, input_mode, free_text)
		_play_turn_beat(TurnBeat.NEUTRAL if productive and heard and Edition.on() else TurnBeat.RIGHT if productive else TurnBeat.WRONG, _bar_deltas(before))
	_arm_turn()

func _observe_lecture_competency(tag: String, wait_ok: bool, gap_before: float) -> void:
	match tag:
		"ask":
			Competency.observe_skill("elicit_reasoning", "lecture::ask", comprehension >= 55.0 or gap_before <= 25.0)
			if wait_ok:
				Competency.observe_skill("wait_time", "lecture::ask_wait", true)
		"wait":
			Competency.observe_skill("wait_time", "lecture::wait", wait_ok)
		"reexplain":
			Competency.observe_skill("formative_check", "lecture::repair", gap_before >= 18.0 or comprehension >= 60.0)
		"poll":
			Competency.observe_skill("formative_check", "lecture::poll", true)
		"present":
			Competency.observe_skill("restraint", "lecture::present_pacing", consec_present <= 2 and gap_before <= 28.0)

func _lecture_construct(tag: String) -> String:
	match tag:
		"ask":
			return "elicit_reasoning"
		"wait":
			return "wait_time"
		"reexplain", "poll":
			return "formative_check"
		"present":
			return "restraint"
	return ""

func _lecture_state() -> Dictionary:
	return {"progress": progress, "comprehension": comprehension, "attention": attention,
		"composure": composure, "consecutive_present": consec_present, "gap": progress - comprehension}

## What teaching opportunity the class state presented BEFORE the move (rule v2):
## confusion_gap (content ran ahead of understanding), monologue (2+ Presents in a row),
## attention_dip, or none. Thresholds mirror _lecture_move_productive().
func _lecture_opportunity(gap: float) -> String:
	if gap >= 18.0:
		return "confusion_gap"
	if consec_present >= 2:
		return "monologue"
	if attention < 60.0:
		return "attention_dip"
	return "none"

## Short, concrete reason a lecture move missed, for Coach Vee's "try instead" line.
func _lecture_miss_note(tag: String, wait_ok: bool, gap_before: float) -> String:
	match tag:
		"present":
			if consec_present > 2:
				return "that was Present #%d in a row" % consec_present
			return "the confusion gap was already %d points" % int(gap_before)
		"ask":
			return "comprehension was only %d%%" % int(comprehension)
		"wait":
			return "you picked before the 3-second ring filled" if not wait_ok else ""
		"reexplain":
			return "the room was mostly with you (gap %d)" % int(gap_before)
	return ""

func _lecture_move_productive(tag: String, wait_ok: bool, gap_before: float) -> bool:
	match tag:
		"ask":
			return comprehension >= 55.0 or gap_before <= 25.0
		"wait":
			return wait_ok
		"reexplain":
			return gap_before >= 18.0 or comprehension >= 60.0
		"poll":
			return true
		"present":
			return consec_present <= 2 and gap_before <= 28.0
	return false

func _request_lecture_turn(tag: String, wait_ms: int, wait_ok: bool, input_mode: String, free_text: String) -> void:
	if _http == null or _llm_busy:
		return
	if LLMClient.use_stub:
		return
	_scenario_context = _build_scenario_context(sel)
	_lecture_history.append({"speaker": "Teacher", "text": _lecture_move_gloss(tag, input_mode, free_text)})
	var active: Dictionary = _scenario_context.get("active_student", {})
	var payload := {
		"scenario_id": str(Game.current_scenario_id),
		"scenario_context": _scenario_context,
		"selected_student": active,
		"class_state": {
			"progress": progress,
			"comprehension": comprehension,
			"attention": attention,
			"composure": composure,
			"consecutive_present": consec_present,
			"wait_ms": wait_ms,
			"wait_ok": wait_ok,
		},
		"teacher_move": {"input_mode": input_mode, "menu_tag": tag, "text": free_text, "wait_time_ms": wait_ms},
		"dialogue_tail": _lecture_history.slice(maxi(0, _lecture_history.size() - 6)),
		"model_profile": "openrouter_gemini",
		"locale": LLMClient.locale(),
	}
	_last_turn_payload = payload
	var ep := LLMClient.endpoint.replace("/turn", "/lecture_turn")
	var err := ERR_UNAVAILABLE if not NetGuard.allowed(ep) else _http.request(ep, LLMClient.request_headers(),
		HTTPClient.METHOD_POST, JSON.stringify(LLMClient.stamp_ids(payload)))
	if err != OK:
		return
	_llm_busy = true

func _on_lecture_reply(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_llm_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var resp = JSON.parse_string(body.get_string_from_utf8())
	if typeof(resp) != TYPE_DICTIONARY:
		return
	var reaction: Dictionary = resp.get("reaction", {})
	var speaker := str(reaction.get("speaker", "Class"))
	var text := str(reaction.get("text", ""))
	if text != "":
		_dialogue.text = "%s: \"%s\"" % [speaker, tr(text)]
		_lecture_history.append({"speaker": speaker, "text": text})
	var tip := str(resp.get("coach_tip", ""))
	if tip != "":
		_coach.text = "Coach Vee: " + tip
	var emotion := str(reaction.get("emotion_shown", "thinking"))
	if str(reaction.get("scope", "class")) == "student" and sel >= 0 and sel < students.size():
		_react(sel, _lecture_affect(emotion), _lecture_emote(emotion))
	var speaker_pid := _persona_id_for_speaker(speaker)
	if speaker_pid != "" and text != "":
		TTSClient.speak(speaker_pid, text, emotion)
	var turn_ev := {
		"event": "lecture_turn",
		"scenario_id": str(Game.current_scenario_id),
		"move": _last_turn_payload.get("teacher_move", {}),
		"selected_student": _last_turn_payload.get("selected_student", {}),
		"class_state": _last_turn_payload.get("class_state", {}),
		"reaction": reaction,
		"coach_tip": tip,
	}
	turn_ev.merge(_last_evidence)
	Telemetry.log_event(turn_ev)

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
		b.disabled = disabled or not GameState.can_use_item(str(b.get_meta("item_id", "")), "lecture")

func _lecture_move_gloss(tag: String, input_mode: String = "menu", free_text: String = "") -> String:
	if input_mode == "free_text" and free_text.strip_edges() != "":
		return free_text
	match tag:
		"present":
			return "I present the next part of the lesson."
		"ask":
			return "I ask the highlighted student to show their thinking."
		"wait":
			return "I pause and give the class think time."
		"reexplain":
			return "I re-explain the tricky step another way."
		"poll":
			return "I run a whole-class check."
	return "I continue the lecture."

func _lecture_affect(emotion: String) -> String:
	match emotion.strip_edges().to_lower():
		"excited":
			return "excited"
		"engaged":
			return "thinking"
		"withdrawn":
			return "withdrawn"
		"confused":
			return "confused"
	return "thinking"

func _lecture_emote(emotion: String) -> String:
	match emotion.strip_edges().to_lower():
		"excited":
			return "exclaim"
		"confused":
			return "question"
		"withdrawn":
			return "dots"
	return "dots"

func _persona_id_for_speaker(speaker: String) -> String:
	var clean := speaker.strip_edges().to_lower()
	if clean == "" or clean == "class":
		return ""
	for s in students:
		if str(s.get("name", "")).strip_edges().to_lower() == clean:
			return str(s.get("pid", ""))
	if sel >= 0 and sel < students.size():
		var sel_name := str(students[sel].get("name", "")).to_lower()
		if sel_name != "" and clean.find(sel_name) >= 0:
			return str(students[sel].get("pid", ""))
	return ""

func _react_many(affect: String, emote_key: String, count: int) -> void:
	var done := 0
	for i in range(students.size()):
		if done >= count:
			break
		_react(i, affect, emote_key)
		done += 1

func _check_end() -> void:
	if progress >= 100.0:
		_finish(comprehension >= _target_comprehension and attention >= 25.0)
	elif attention <= 0.0 or composure <= 0.0:
		_finish(false)

func _finish(won: bool) -> void:
	_over = true
	if Edition.on():
		_outcome_chip.visible = false            # it may be about an earlier move
	for b in _buttons:
		b.disabled = true
	Telemetry.log_event({"event": "lecture_resolve", "scenario_id": str(Game.current_scenario_id),
		"won": won, "progress": progress, "comprehension": comprehension, "attention": attention})
	Telemetry.upload_competency()
	Telemetry.flush()
	if won:
		var badge := str(scenario.get("badge", ""))
		var reward := {}
		var cleared := not Edition.on() or Edition.clears(GameState._rank_for_score(int(round(comprehension + attention + composure * 0.5 + progress * 0.5))))
		if badge != "" and cleared:
			reward = GameState.award_badge(badge)
			GameState.note_cleared(str(Game.current_scenario_id))
			if bool(reward.get("level_up", false)):
				_result.text = "Level %d reached. Upgrade point earned." % int(reward.get("level_after", GameState.teacher_level))
		if _practice_goal_active:
			GameState.add_teacher_xp(35, "practice_goal:%s" % str(Game.current_scenario_id))
		var score := int(round(comprehension + attention + composure * 0.5 + progress * 0.5))
		var run_record := GameState.record_leaderboard({
			"scenario_id": str(Game.current_scenario_id),
			"title": str(scenario.get("title", "Lecture")),
			"mode": "Lecture",
			"badge": badge,
			"score": score,
			"detail": "Comp %d%%  Attention %d%%  Progress %d%%" % [int(comprehension), int(attention), int(progress)],
			"cap": "B" if attention < _attention_goal() else "A" if not _short_of().is_empty() else "",
			"level_up": bool(reward.get("level_up", false)),
			"trace": Game.evidence_trace_from_moves(_move_history),
			"trace_steps": Game.evidence_trace_steps_from_moves(_move_history),
		})
		Sfx.play("win")
		_coach.text = "Coach Vee: you got through it and kept them with you. Comprehension %d%%. Good pacing." % int(comprehension)
		for i in range(students.size()):
			_react(i, "excited", "exclaim")
		if not cleared:
			_coach.text = "Coach Vee: you finished, but a D doesn't clear the mission. Check in with them more on the next try."
		_show_complete_panel(cleared, reward, run_record)
	else:
		Sfx.play("turn_wrong")
		if attention <= 0.0:
			_coach.text = "Coach Vee: you lost the room. Present in smaller chunks and check more often."
		else:
			_coach.text = "Coach Vee: you finished, but comprehension was only %d%%. Check in as you go." % int(comprehension)
		_show_complete_panel(false, {}, {})

## New edition: the other goals on this lesson's list that were not met. An S needs them all.
func _short_of() -> Array:
	var out: Array = []
	if not Edition.on():
		return out
	for o in scenario.get("objectives", []):
		var need := int(o.get("target", 0))
		match str(o.get("metric", "")):
			"composure_min":
				if composure < need:
					out.append(tr("composure"))
			"engaged_min":
				if not _checked_all and students.filter(func(s): return s.get("called", false)).size() < mini(need, students.size()):
					out.append(tr("hear or check every student"))
			"waittime_min":
				if _pauses < need:
					out.append(tr("pause 3 seconds, %d times") % need)
	return out

## New edition: the attention this lesson asks for on its own list of goals.
func _attention_goal() -> float:
	if Edition.on():
		for o in scenario.get("objectives", []):
			if str(o.get("metric", "")) == "attention_min":
				return float(o["target"])
	return 0.0

func _show_complete_panel(won: bool, reward: Dictionary, run_record: Dictionary) -> void:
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
	ModeReview.lecture(self, won, run_record, reward, {"title": UiText.mission_name(str(scenario.get("title", "Lecture"))), "badge": str(scenario.get("badge", "")),
		"score": int(round(comprehension + attention + composure * 0.5 + progress * 0.5)),
		"comprehension": comprehension, "attention": attention, "progress": progress, "attention_goal": _attention_goal(), "short_of": _short_of()}, _move_history, [
		{"label": "Return to hub", "cb": hub},
		# Coached rehearsal loop: talk it through with Coach Vee, then re-run immediately.
		{"label": "Coach Vee  >", "primary": true, "cb": func():
			CoachCard.open(self, _move_history, str(scenario.get("id", Game.current_scenario_id)),
				func(): SceneRouter.change_scene("res://scenes/encounter/LectureScene.tscn", {"scenario": scenario}), hub)}])

# --- view --------------------------------------------------------------------

func _refresh() -> void:
	_set_fill("progress", progress / 100.0)
	_set_fill("comp", comprehension / 100.0)
	_set_fill("attn", attention / 100.0)
	_set_fill("composure", composure / GameState.max_composure())
	_set_bar_pct("progress", progress, 100.0)
	_set_bar_pct("comp", comprehension, 100.0)
	_set_bar_pct("attn", attention, 100.0)
	_set_bar_pct("composure", composure, GameState.max_composure())
	_row.posture(attention)
	if _wipe_btn != null:
		_wipe_btn.disabled = _row.board.parts == 0 or _over
	if sel >= 0 and sel < students.size():
		var s: Dictionary = students[sel]
		_row.select(sel)
		_title.text = tr(("%s   Next question: %s (asked before)" if Edition.on() else "%s   Already asked: %s") if s.get("called", false) else "%s   Next question: %s") % [UiText.mission_name(str(scenario.get("title", "Lesson"))), s["name"]]

func _set_bar_pct(key: String, value: float, max_val: float) -> void:
	var lbl: Label = _bar_vals.get(key, null)
	if lbl == null:
		return
	var pct := int(roundf(clampf(value / maxf(1.0, max_val), 0.0, 1.0) * 100.0))
	lbl.text = "%d%%" % pct
	var goal := _bar_goal_pct(key)
	if goal > 0.0:
		lbl.add_theme_color_override("font_color", Color("a8f0b0") if pct >= int(goal) else Color("ffd380"))

func _poll_state_for(idx: int) -> String:
	var score := comprehension / 100.0
	if idx < students.size() and bool(students[idx].get("called", false)):
		score += 0.14
	var spread := fposmod(float(idx * 37 + _move_history.size() * 13), 100.0) / 100.0
	var adjusted := score - (spread - 0.5) * 0.55
	if adjusted >= 0.58:
		return "got"
	if adjusted >= 0.34:
		return "partial"
	return "unsure"

func _set_fill(key: String, frac: float) -> void:
	var fill: ColorRect = _bars.get(key, null)
	if fill == null:
		return
	var target := Vector2(BAR_W * UI_SCALE * clampf(frac, 0.0, 1.0), BAR_H * UI_SCALE)
	if _bars_live:
		Juice.bar_to(fill, target, 0.35, 0.10)
	else:
		fill.size = target

## [text, position, colour] for each bar that moved this turn.
func _bar_deltas(before: Array) -> Array:
	var out: Array = []
	var now := [progress, comprehension, attention, composure]
	var keys := ["progress", "comp", "attn", "composure"]
	for i in range(keys.size()):
		var d := int(round(float(now[i]) - float(before[i])))
		var fill: ColorRect = _bars.get(keys[i], null)
		if d == 0 or fill == null:
			continue
		var col := Color(0.55, 0.95, 0.60) if d > 0 else Color(1.0, 0.62, 0.52)
		# Keep each floating delta anchored inside its own bar column so neighbouring bars never overlap.
		var col_x := fill.position.x + BAR_W * UI_SCALE * 0.5 - 18.0
		var col_y := fill.position.y + BAR_H * UI_SCALE + 2.0
		out.append([_signed(d), Vector2(col_x, col_y), col, keys[i]])
	return out

# --- turn-resolution beat ------------------------------------------------------

## Outcome cue + chip + bars easing + floating deltas, then control comes back.
## Judgment and logging already happened; any press skips to the end.
func _play_turn_beat(kind: String, deltas: Array) -> void:
	var helped := deltas.any(func(d): return d[3] == "comp" and str(d[0]).begins_with("+"))
	var beat := TurnBeat.new()
	beat.at(0.10, func():
		Sfx.play(TurnBeat.cue(kind))
		# "Not yet", but understanding still went up: a tap, not a miss, so the room does not contradict itself.
		_row.hit("neutral" if kind == TurnBeat.WRONG and helped else kind, -1)
		Juice.show_outcome(_outcome_chip, kind)
		for d in deltas:
			var key := str(d[3])
			var old = _delta_labels.get(key, null)
			if old != null and is_instance_valid(old):
				old.queue_free()
			_delta_labels[key] = Juice.float_text(_layer, d[0], d[1], d[2], int(7 * UI_SCALE)))
	Juice.play_beat(self, beat)

## Any press finishes a running beat first (and is not also used as a click).
func _input(event: InputEvent) -> void:
	if InputFeel.is_skip_press(event) and Juice.skip_beats(self):
		get_viewport().set_input_as_handled()

func _signed(n: int) -> String:
	return "+%d" % n if n > 0 else str(n)

## "Comprehension 0" reads like a failure when there is nothing left to gain.
func _gain(old: float) -> String:
	var n := int(round(comprehension - old))
	if Edition.on() and n == 0 and comprehension >= 99.5:
		return tr("full")
	return _signed(n)

## Number keys choose a move directly (menu mode only).
func _unhandled_key_input(event: InputEvent) -> void:
	if LeavePrompt.key(self, event, not _over and _chalk == null):
		get_viewport().set_input_as_handled()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if _over or _type_mode or (_text_input != null and _text_input.visible) or focused is LineEdit or focused is TextEdit or LeavePrompt.open_on(self) != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and _chalk_btn != null:
		if event.keycode in [KEY_9, KEY_KP_9, KEY_8, KEY_KP_8]:
			if _chalk != null:
				_close_chalk()
			else:
				_open_chalk(event.keycode in [KEY_8, KEY_KP_8])
			get_viewport().set_input_as_handled()
			return
		var i := InputFeel.hotkey_index(event)
		if _chalk != null and i >= 0 and i < _buttons.size():      # a move by number still works
			_close_chalk()
			_buttons[i].pressed.emit()
			get_viewport().set_input_as_handled()
			return
	if InputFeel.press_hotkey(_buttons, event):
		get_viewport().set_input_as_handled()
