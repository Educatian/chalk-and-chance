extends Node2D
const BadgeMoment = preload("res://scenes/ui/BadgeMoment.gd")
const Content = preload("res://scripts/Content.gd")
const Cast = preload("res://scripts/Cast.gd")
const CoachFeedback = preload("res://scripts/CoachFeedback.gd")
const Edition = preload("res://scripts/Edition.gd")
## Top-down classroom (US-style rows of individual desks; students seated facing the
## viewer with a desk in front). Exposes walkability + NPC lookup for the grid-moving
## Player. See GAME_CONCEPT.md sections 3.1 and 9.1.

const Art = preload("res://scripts/Art.gd")
const Seating = preload("res://scripts/Seating.gd")
const Narrative = preload("res://scripts/Narrative.gd")
const UiText = preload("res://scripts/UiText.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const Hands = preload("res://scripts/Hands.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const CoachCard = preload("res://scenes/ui/CoachCard.gd")
const ResultsCard = preload("res://scripts/ResultsCard.gd")
const Scaffold = preload("res://scripts/Scaffold.gd")
const Tuning = preload("res://scripts/Tuning.gd")
const RoomStage = preload("res://scenes/overworld/RoomStage.gd")
const RoomAmbience = preload("res://scenes/overworld/RoomAmbience.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const Examine = preload("res://scenes/overworld/Examine.gd")
# Character-to-environment ratio: TILE 40 with a 24x13 room fills the 960x540 viewport
# while keeping the whole class visible (needed for the management/withitness layer).
# Student 1.35 tiles ~= 54px (~10% of screen height); teacher 1.7 tiles ~= 68px. This is
# ~2.5x larger relative to before (was 32px tiles in a sparse 30x17 room).
const TILE := 32   # 16-texel v2 tiles drawn at 2 px per texel
const COLS := 24
const ROWS := 13
const STUDENT_TILES_TALL := 1.35   # fallback placeholder height only
## One texel density for the whole room. Tiles, furniture and character sheets are all
## authored at 32 texels per tile, so everything is drawn at TILE/32 screen px per texel
## (1.25 at TILE 40). Characters are no longer normalised to a "tiles tall" target, which
## had put floor, students and teacher at three different densities.
const PX_PER_TEXEL := TILE / 16.0
const V2 := "res://assets/v2/"
## The room is a stage inside the 960x540 design frame: HUD bands above and below,
## the front wall (one extra tile tall) above row 0, gutters left and right.
const DESIGN := Vector2(960, 540)
const ROOM_ORIGIN := Vector2(96, 78)
const SEAT_FEET_Y := TILE - 1.0   # seated student's feet: bottom of the seat tile, behind the desk
const FLOOR_TILE := "res://assets/tiles/floor.png"
const DESK_TILE := "res://assets/tiles/desk.png"
const V2_DESK := "res://assets/v2/furniture/student_desk.png"
const V2_TEACHER_DESK := "res://assets/v2/furniture/teacher_desk.png"
const SEAT_FEET := 0.60    # student feet position within the seat tile (fraction of TILE)
const DESK_SCALE := 1.35   # desk width relative to a tile (overhangs a little)
const DESK_Y := 0.30       # desk top within the tile (fraction of TILE)

# Seating, roster, period and objectives are defined per scenario (data/scenarios/*.json);
# the arrangement comes from Seating.seats_for() (SEATING_ARRANGEMENTS.md, SCENES_AND_MISSIONS.md).

# Live classroom-management layer (proximity control + withitness). Teaches the teacher to
# circulate and scan rather than camp in one spot (orchestration / Kounin withitness).
const PROX_TILES := 3            # within this Manhattan distance = proximity control
const OFFTASK_RISE := 7.0        # base drift per second
const OFFTASK_AWAY_MULT := 2.2   # faster drift while the teacher faces the board (back to class)
const OFFTASK_RECOVER := 26.0    # per second while the teacher is near a student
const WITHIT_RECOVER := 5.0      # per second class-wide while the teacher faces the class

# Lesson ecology: a period clock and interrupt events the teacher must triage while
# managing the room (orchestration under competing demands).
const PERIOD_SECONDS := 150.0
const INTERRUPT_MIN := 11.0
const INTERRUPT_MAX := 20.0

# Each interrupt offers options; the least-intrusive/proactive choice usually costs the
# least Composure and adds the least off-task ("noise"). dcomp = Composure delta,
# dnoise = added to every student's off-task, ddis = disruptions added.
var INTERRUPTS := [
	{
		"text": "The intercom crackles. \"Attendance to the office, please.\"",
		"options": [
			{"label": "Give them a 30-second task, then do it", "dcomp": -6.0, "dnoise": 4.0, "ddis": 0,
			 "coach": "Good. They had something to do while you dealt with it."},
			{"label": "Stop teaching and do it now", "dcomp": -12.0, "dnoise": 16.0, "ddis": 0,
			 "coach": "Dead time. The class drifted while you stopped everything."},
		],
	},
	{
		"text": "Knock at the door. Another teacher needs a quick word.",
		"options": [
			{"label": "Set a task, go to the door, keep facing in", "dcomp": -7.0, "dnoise": 6.0, "ddis": 0,
			 "coach": "You could still see the whole room from the door. That's the move."},
			{"label": "Step out into the hall", "dcomp": -8.0, "dnoise": 22.0, "ddis": 1,
			 "coach": "The second you left, they were off. Stay where you can see them."},
		],
	},
	{
		"text": "A student walks in late, mid-lesson.",
		"ladder": true,
		"options": [
			{"label": "Nod at an open seat, keep going", "dcomp": -3.0, "dnoise": 5.0, "ddis": 0, "tier": 2, "works": true,
			 "coach": "Just a nod. The lesson never stopped."},
			{"label": "Walk them to a seat while you keep talking", "dcomp": -4.0, "dnoise": 8.0, "ddis": 0, "tier": 1, "works": false,
			 "coach": "You left the board for that. A nod from where you stood would have done it."},
			{"label": "Say quietly: \"Grab a seat, we're on page 4\"", "dcomp": -4.0, "dnoise": 7.0, "ddis": 0, "tier": 3, "works": true,
			 "coach": "Fine, but a nod would have done it without a word."},
			{"label": "Stop and question them in front of everyone", "dcomp": -10.0, "dnoise": 14.0, "ddis": 1, "tier": 4, "works": true,
			 "coach": "Doing that in front of everyone cost you, and them. Talk to them after class."},
		],
	},
	{
		"text": "Two students start a loud side conversation.",
		"ladder": true,
		"pair": true,
		"options": [
			{"label": "Walk toward them, keep talking", "dcomp": -2.0, "dnoise": -10.0, "ddis": 0, "tier": 1, "works": true,
			 "coach": "You walked over and they stopped. Can't get quieter than that."},
			{"label": "Catch their eye and pause", "dcomp": -3.0, "dnoise": -4.0, "ddis": 0, "tier": 2, "works": true,
			 "coach": "The look worked. Walking over would have cost you nothing, though."},
			{"label": "Say their names quietly, keep teaching", "dcomp": -4.0, "dnoise": 0.0, "ddis": 0, "tier": 3, "works": true,
			 "coach": "It worked. You didn't need words, though. Walking closer would have done it."},
			{"label": "Call them out across the room", "dcomp": -9.0, "dnoise": 12.0, "ddis": 1, "tier": 4, "works": true,
			 "coach": "Yelling across the room just pulled everybody else off task too."},
		],
	},
	{
		"text": "Two students start arguing over a shared calculator, voices rising.",
		"ladder": true,
		"pair": true,
		"options": [
			{"label": "Move toward them, keep talking", "dcomp": -5.0, "dnoise": 10.0, "ddis": 1, "tier": 1, "works": false,
			 "coach": "Standing close won't stop a fight that's already going. They needed a quick word."},
			{"label": "Give them a stern look", "dcomp": -5.0, "dnoise": 8.0, "ddis": 1, "tier": 2, "works": false,
			 "coach": "A look won't settle who gets the calculator. Tell them how to share it, quick."},
			{"label": "Say: \"One calculator, take turns, {a} first\"", "dcomp": -3.0, "dnoise": -6.0, "ddis": 0, "tier": 3, "works": true,
			 "coach": "That's it. Smallest thing that actually fixed it."},
			{"label": "Stop the class and lecture both about sharing", "dcomp": -10.0, "dnoise": 14.0, "ddis": 1, "tier": 4, "works": true,
			 "coach": "Stopped the argument. Stopped the lesson too. A quick quiet word would have done it."},
		],
	},
]

## New edition: every seat is taken there, so nobody walks in late. These come instead.
const MORE_INTERRUPTS := [
	{
		"text": "A phone buzzes in somebody's bag. Heads turn.",
		"ladder": true,
		"options": [
			{"label": "Walk past the bag, keep talking", "dcomp": -2.0, "dnoise": -6.0, "ddis": 0, "tier": 1, "works": true,
			 "coach": "You walked past and the phone went quiet. The lesson never stopped."},
			{"label": "Look at the bag, then go on", "dcomp": -3.0, "dnoise": -2.0, "ddis": 0, "tier": 2, "works": true,
			 "coach": "The look was enough. Walking past would have been quieter still."},
			{"label": "Say quietly: \"Phones away, please\"", "dcomp": -4.0, "dnoise": 2.0, "ddis": 0, "tier": 3, "works": true,
			 "coach": "It worked. You could have done it without a word, though."},
			{"label": "Stop and ask whose phone it is", "dcomp": -10.0, "dnoise": 14.0, "ddis": 1, "tier": 4, "works": true,
			 "coach": "Now everyone is talking about the phone. Keep teaching and settle it after class."},
		],
	},
	{
		"text": "The projector goes dark, and the task was on it.",
		"options": [
			{"label": "Write the task on the board and keep going", "dcomp": -6.0, "dnoise": 4.0, "ddis": 0,
			 "coach": "Good. The lesson was never in the projector."},
			{"label": "Stop and fix the projector", "dcomp": -11.0, "dnoise": 16.0, "ddis": 0,
			 "coach": "They waited while you pushed buttons. Next time, write it up and fix it later."},
		],
	},
	{
		"text": "Rain starts hammering on the windows. Everybody looks outside.",
		"options": [
			{"label": "Let them look for ten seconds, then ask a question", "dcomp": -5.0, "dnoise": 3.0, "ddis": 0,
			 "coach": "They had their look, and your question brought them back."},
			{"label": "Talk louder over the rain", "dcomp": -10.0, "dnoise": 14.0, "ddis": 0,
			 "coach": "You can't out-shout the rain. Give them a moment, then bring them back."},
		],
	},
]

const COLOR_BG := Color(0.10, 0.09, 0.12)
const COLOR_FLOOR := Color(0.46, 0.37, 0.28)
const COLOR_WALL := Color(0.20, 0.22, 0.30)
const COLOR_DESK := Color(0.55, 0.40, 0.22)

# Which seat (col index, row index into SEAT_COLS/SEAT_ROWS) each student occupies.
var _seats: Array = []        # seat tiles for the loaded arrangement
var _format: String = ""      # scenario format (discussion/group_work/...) -> idle animation
var _objectives: Array = []   # scenario objectives, scored at debrief
var _offtask_rise := OFFTASK_RISE
var _attempt := 1
var _scenario_title := "Lesson"
var _badge := ""
var _scenario_cfg: Dictionary = {}
var _lesson_won := false
var _last_moves: Array = []
var _last_group_moves := 0

var _walls: Dictionary = {}   # Vector2i -> true
var _npcs: Dictionary = {}    # Vector2i -> { persona_id, display_name, node, offtask, fill }
var _player: Node2D = null

# HUD for the live classroom state.
var _attention_fill: ColorRect = null
var _disrupt_label: Label = null
var _equity_label: Label = null
var _objective_label: RichTextLabel = null   # BBCode table: wrapped lines keep their indent
var _objective_toggle: Button = null
var _hud: Node2D = null
var _objective_plate: Panel = null
var _objectives_open := false
var _objectives_shut := false     # the player closed them, so they stay closed
var _objective_toast_left := 0.0
var _objective_quiet_left := 0.0
var _coach_hold_left := 0.0       # an interrupt's coaching line stays up this long before room hints resume   # after the player toggles the panel, no auto-open toasts
var _last_objectives_met := -1
var _room_cue := ""
var _interact_label: Label = null
var _coach_hint: Label = null
var _disruptions := 0

# Lesson ecology state.
var input_locked := false        # Player checks this to freeze movement during overlays
var _composure := 100.0
var _composure_fill: ColorRect = null
var _clock_label: Label = null
var _period_left := PERIOD_SECONDS
var _next_interrupt := 9.0
var _interrupt_clock_left := 0.0   # B4: seconds the clock still runs while a card is open
var _lesson_over := false
var _overlay: Control = null
var _leave_btn: Button                # touch only: there is no Esc on a phone
var _met_all := [-9999, 0.0]     # when every goal was last met, and the attention then
var _room_note := ""        # the first missed goal, for the talk with Coach Vee
var _pending_card := {}   # results card data, shown after the reflection step
var _ambience: Node2D = null
var _cam := Vector2.ZERO        # small camera lean toward the player (the whole class stays in frame)
var _back_secs := 0.0      # time spent facing the board (A5: the cause behind attention)
var _room_support := 3     # B5: Scaffold level for room management (behavior_mgmt estimate)

func _ready() -> void:
	var cfg := _load_scenario(Game.current_scenario_id)
	if Edition.on():        # talks take class time there, so the period is longer
		cfg = cfg.duplicate()
		cfg["period_seconds"] = Edition.period(float(cfg.get("period_seconds", PERIOD_SECONDS)))
		INTERRUPTS = INTERRUPTS.filter(func(ev): return not str(ev["text"]).contains("walks in late")) + MORE_INTERRUPTS
	_scenario_cfg = cfg
	_scenario_title = str(cfg.get("title", "Lesson"))
	_room_support = int(Scaffold.level_for(["behavior_mgmt"])["level"])
	_format = str(cfg.get("format", ""))
	_offtask_rise = float(cfg.get("offtask_rise", OFFTASK_RISE))
	# Resume the in-progress period (returning from an encounter) or start a fresh one.
	if Game.lesson_active(Game.current_scenario_id):
		_period_left = float(Game.lesson.get("period_left", cfg.get("period_seconds", PERIOD_SECONDS)))
		_composure = float(Game.lesson.get("composure", GameState.max_composure()))
		_disruptions = int(Game.lesson.get("disruptions", 0))
		_objectives_shut = bool(Game.lesson.get("goals_shut", false))
	else:
		Game.start_lesson(Game.current_scenario_id, float(cfg.get("period_seconds", PERIOD_SECONDS)))
		_period_left = float(cfg.get("period_seconds", PERIOD_SECONDS))
		_composure = GameState.max_composure()
		GameState.note_attempt(Game.current_scenario_id)
	_objectives = cfg.get("objectives", [])
	if str(Game.retry_focus.get("scenario_id", "")) == str(Game.current_scenario_id):
		_objectives = apply_retry_focus(_objectives, str(Game.retry_focus.get("metric", "")))
	_badge = str(cfg.get("badge", ""))
	_seats = Seating.seats_for(str(cfg.get("arrangement", "ushape")))
	# Deliberate-practice fade: each replay makes the room drift faster.
	_attempt = GameState.attempt_count(Game.current_scenario_id)
	_offtask_rise *= 1.0 + 0.12 * float(min(_attempt - 1, 4))

	# Characters and furniture share one draw layer and are ordered by row (y-sort), so a
	# student behind a desk, the desk, and the teacher walking past overlap correctly.
	y_sort_enabled = true
	_build_room()
	var occupied: Dictionary = {}
	for entry in cfg.get("roster", []):
		var idx: int = int(entry.get("seat", 0))
		if idx >= 0 and idx < _seats.size():
			var tile: Vector2i = _seats[idx]
			if occupied.has(tile):
				continue  # duplicate/colliding seat in roster; skip to avoid orphaned, unscored sprite
			occupied[tile] = true
			_spawn_npc(tile, str(entry.get("id", "")), str(entry.get("name", "Student")))
	# Restore each student's off-task level if resuming the period.
	var ot_saved: Dictionary = Game.lesson.get("offtask", {})
	for st in _npcs.keys():
		_npcs[st]["offtask"] = float(ot_saved.get(_npcs[st]["persona_id"], 0.0))
	_build_seating(occupied)
	_spawn_player(Game.lesson.get("teacher_at", Vector2i(11, 2)))
	_add_badge_strip()
	_build_hud()
	UiText.keep_centered(self, DESIGN, ROOM_ORIGIN)
	get_viewport().size_changed.connect(_reset_camera)
	if (Game.lesson.get("moves", []) as Array).is_empty() and Game.lesson.get("disruptions", 0) == 0:
		CoachCard.show_focus_banner(self, str(Game.current_scenario_id))
	Telemetry.log_event({
		"event": "classroom_start", "scenario_id": str(Game.current_scenario_id),
		"title": _scenario_title, "format": _format, "attempt": _attempt,
		"objectives": _objectives.size(), "students": _npcs.size(),
		"composure": _composure, "resumed": Game.lesson_active(Game.current_scenario_id),
	})

func setup(_data: Dictionary) -> void:
	pass

func _load_scenario(id: String) -> Dictionary:
	var path := Game.scenario_path(id)
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var d = Content.localize(path, JSON.parse_string(f.get_as_text()))
			f.close()
			if typeof(d) == TYPE_DICTIONARY:
				return d
	return {"title": "Lesson", "arrangement": "ushape", "period_seconds": PERIOD_SECONDS,
			"roster": [], "objectives": []}

## Placeholder color for a student before their art is generated (from persona "color").
func _persona_color(id: String) -> Color:
	var path := "res://data/persona_library/%s.json" % id
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(d) == TYPE_DICTIONARY and d.has("color"):
				var c = d["color"]
				if c is Array and c.size() >= 3:
					return Color(float(c[0]), float(c[1]), float(c[2]))
	return Color(0.80, 0.28, 0.30)

# --- world geometry ----------------------------------------------------------

func _build_room() -> void:
	_add_rect(Vector2(0, -TILE), Vector2(COLS * TILE, (ROWS + 1) * TILE), COLOR_BG, -20)
	if RoomStage.available():
		_build_stage()
		return
	if Art.tex(V2 + "tiles/floor_0.png") == null:
		_build_room_legacy()
		return
	# Modern classroom (docs/ui-design-plan.md 5.1). US is the default; the "Classroom
	# look" setting switches to the Korean variant. Same grid, seats and walls either way.
	var st := _room_style()
	var room := V2 + "room_%s/" % st
	var common := V2 + "room_common/"
	for x in range(1, COLS - 1):
		for y in range(1, ROWS - 1):
			_v2_sprite(room + "floor_%d.png" % (absi(hash(Vector2i(x, y))) % 4), Vector2(x * TILE, y * TILE), -19)
	# Front of the room: carpet area (US) / play mat (KR) in front of the board.
	for x in range(9, 15):
		for y in range(1, 3):
			var piece := ("t" if y == 1 else "b")
			if x == 9:
				piece += "l"
			elif x == 14:
				piece += "r"
			_v2_sprite(room + "rug_%s.png" % piece, Vector2(x * TILE, y * TILE), -18)
	# Front wall, drawn one tile above the room over row 0.
	var front := {1: room + "front_door.png", 20: common + "front_clock.png"}
	if st == "us":
		front.merge({3: common + "anchor_0.png", 5: common + "anchor_1.png", 7: common + "anchor_3.png",
			16: common + "anchor_2.png", 18: common + "anchor_4.png"})
	else:
		front.merge({4: common + "anchor_3.png", 17: common + "anchor_1.png"})
	for x in range(COLS):
		_walls[Vector2i(x, 0)] = true
		var path: String = front.get(x, common + "front_plain.png")
		if x >= 9 and x <= 14:
			path = room + "board_%d.png" % (x - 9)
		_v2_sprite(path, Vector2(x * TILE, -TILE), -10)
	# Windows along one side, displays and storage along the other, storage at the back.
	var left_wall: Array
	var right_wall: Array
	var back_wall: Array
	var ww := "windowwall_%s" if st == "us" else "windowwall_kr_%s"
	# Left: one continuous window wall in two long runs, plain wall between and at the ends.
	left_wall = ["wall_cap", ww % "top", ww % "mid", ww % "mid", ww % "bottom", "wall_cap",
		ww % "top", ww % "mid", ww % "mid", ww % "bottom", "wall_cap"]
	if st == "us":
		# Right: a display zone near the front, plain wall, a reading corner at the back.
		right_wall = ["wall_cap", "bulletin_0", "bulletin_1", "wall_cap", "purifier", "wall_cap", "wall_cap",
			"plant", "bookshelf_0", "bookshelf_1", "bookshelf_2"]
		# Back: a cubby bank and a supply station; plain wall elsewhere.
		back_wall = ["wall_cap", "wall_cap", "wall_cap", "bins_0", "bins_1", "bins_2", "bins_0", "bins_1",
			"wall_cap", "wall_cap", "wall_cap", "wall_cap", "wall_cap", "wall_cap", "wall_cap", "wall_cap",
			"wall_cap", "sink", "bins_2", "plant", "wall_cap", "wall_cap", "wall_cap", "wall_cap"]
	else:
		right_wall = ["wall_cap", "bulletin_0", "bulletin_2", "wall_cap", "purifier", "wall_cap", "wall_cap",
			"wall_cap", "plant", "bookshelf_0", "wall_cap"]
		# Back: the locker bank and the cleaning-tool corner.
		back_wall = ["wall_cap", "cleaning", "wall_cap", "lockers_0", "lockers_1", "lockers_2", "lockers_0",
			"lockers_1", "lockers_2", "lockers_0", "lockers_1", "lockers_2", "wall_cap", "wall_cap", "wall_cap",
			"wall_cap", "bulletin_1", "bulletin_3", "wall_cap", "wall_cap", "plant", "wall_cap", "wall_cap", "wall_cap"]
	for y in range(1, ROWS - 1):
		_walls[Vector2i(0, y)] = true
		_walls[Vector2i(COLS - 1, y)] = true
		_v2_sprite(common + "%s.png" % left_wall[(y - 1) % left_wall.size()], Vector2(0, y * TILE), -10)
		_v2_sprite(common + "%s.png" % right_wall[(y - 1) % right_wall.size()], Vector2((COLS - 1) * TILE, y * TILE), -10)
	for x in range(0, COLS):
		_walls[Vector2i(x, ROWS - 1)] = true
		_v2_sprite(common + "%s.png" % back_wall[x % back_wall.size()], Vector2(x * TILE, (ROWS - 1) * TILE), -10)
	# Teacher's desk spans two tiles at the front-left.
	_walls[Vector2i(2, 2)] = true
	_walls[Vector2i(3, 2)] = true
	var td := Node2D.new()
	td.position = Vector2(2 * TILE, 2 * TILE)
	td.z_index = 1
	var tdt := Art.tex(V2 + "room_%s/teacher_desk.png" % _room_style())
	if tdt == null:
		tdt = Art.tex(V2_TEACHER_DESK)
	var tds := Sprite2D.new()
	tds.texture = tdt
	tds.centered = false
	tds.scale = Vector2(PX_PER_TEXEL, PX_PER_TEXEL)
	tds.position = Vector2(round((2 * TILE - tdt.get_width() * PX_PER_TEXEL) / 2.0), round(TILE - 1 - tdt.get_height() * PX_PER_TEXEL))
	td.add_child(tds)
	add_child(td)

## v3 stage: one painted room (with the yard and hallway around it) under the same grid.
## Blocks exactly the tiles the tiled rooms block: the outer ring and the teacher's desk.
func _build_stage() -> void:
	for x in range(COLS):
		_walls[Vector2i(x, 0)] = true
		_walls[Vector2i(x, ROWS - 1)] = true
	for y in range(1, ROWS - 1):
		_walls[Vector2i(0, y)] = true
		_walls[Vector2i(COLS - 1, y)] = true
	_walls[Vector2i(2, 2)] = true
	_walls[Vector2i(3, 2)] = true
	RoomStage.backdrop(self, _room_style())
	RoomStage.prop(self, "props/teacher_desk.png", Vector2(2 * TILE - 4, 3 * TILE - 44), Vector2i(2, 2), Vector2(84, 18))
	_ambience = RoomAmbience.new()
	add_child(_ambience)

## "us" (default) or "kr", from the Classroom look setting.
func _room_style() -> String:
	return "kr" if bool(GameState.get_setting("korean_classroom", false)) else "us"

func _v2_tile(tile: Vector2i, rel: String, z: int) -> void:
	_v2_sprite(V2 + rel, Vector2(tile.x * TILE, tile.y * TILE), z)

func _v2_sprite(path: String, pos: Vector2, z: int) -> void:
	var t := Art.tex(path)
	if t == null:
		return
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(PX_PER_TEXEL, PX_PER_TEXEL)
	s.position = pos
	s.z_index = z
	add_child(s)

## Pre-v2 room (32-texel tiles), kept as a fallback if the v2 art is missing.
func _build_room_legacy() -> void:
	for x in range(1, COLS - 1):
		for y in range(1, ROWS - 1):
			_put_tile(Vector2i(x, y), "res://assets/tiles/floor.png", COLOR_FLOOR, -19, false)
	for x in range(COLS):
		_add_wall(Vector2i(x, 0))
		_add_wall(Vector2i(x, ROWS - 1))
	for y in range(ROWS):
		_add_wall(Vector2i(0, y))
		_add_wall(Vector2i(COLS - 1, y))
	for x in range(9, 15):
		_decor(Vector2i(x, 0), "res://assets/tiles/board.png")
	_add_desk(Vector2i(2, 2))
	_add_desk(Vector2i(3, 2))

## Seats holding a student get their desk drawn over the student in _spawn_npc; the
## remaining seats show a standalone (empty) desk here.
func _build_seating(occupied: Dictionary) -> void:
	for s in _seats:
		if not occupied.has(s):
			_add_desk(s)
	if RoomStage.available():
		RoomStage.dress(self, _room_style(), _seats, occupied, _walls)
	elif Art.tex(V2 + "room_%s/rug_m.png" % _room_style()) != null:
		_dress_room(occupied)

## Non-blocking set dressing that makes the seating read as an intentional group: a rug
## spanning the space the desks enclose, empty chairs at empty desks, backpacks by the
## occupied ones, a few worksheets on the floor. Nothing here touches _walls.
func _dress_room(occupied: Dictionary) -> void:
	if _seats.is_empty():
		return
	var minx := 99
	var maxx := -1
	var miny := 99
	var maxy := -1
	for s in _seats:
		minx = mini(minx, s.x)
		maxx = maxi(maxx, s.x)
		miny = mini(miny, s.y)
		maxy = maxi(maxy, s.y)
	# Rug inside the seating block (one tile in from the desks), at least 3x2.
	var rx0 := minx + 1
	var rx1 := maxx - 1
	var ry0 := miny + 1
	var ry1 := maxy - 1
	if rx1 - rx0 >= 2 and ry1 - ry0 >= 1:
		for x in range(rx0, rx1 + 1):
			for y in range(ry0, ry1 + 1):
				var t := Vector2i(x, y)
				if _seats.has(t):
					continue
				var piece := "m"
				if y == ry0:
					piece = "t"
				elif y == ry1:
					piece = "b"
				if x == rx0:
					piece = (piece + "l") if piece != "m" else "l"
				elif x == rx1:
					piece = (piece + "r") if piece != "m" else "r"
				_v2_tile(t, "room_%s/area_%s.png" % [_room_style(), piece], -18)
	var i := 0
	for s in _seats:
		i += 1
		if not occupied.has(s):
			_decor_sprite("room_%s/chair.png" % _room_style(), Vector2(s.x * TILE + 4, s.y * TILE - 2), Vector2i(s.x, s.y))
		elif i % 2 == 0:
			_decor_sprite("furniture/backpack_%d.png" % (i % 6), Vector2(s.x * TILE + TILE - 2, s.y * TILE + 14), Vector2i(s.x, s.y))
	# Margin zones (review note): a reading corner at the back right and floor plants in
	# the front corners. Walkable, and skipped wherever a layout puts a seat nearby.
	var corner := Rect2i(18, 9, 4, 2)
	var corner_free := true
	for s2 in _seats:
		if Rect2i(corner.position - Vector2i.ONE, corner.size + Vector2i(2, 2)).has_point(s2):
			corner_free = false
	if corner_free:
		var room := "room_%s/" % _room_style()
		for x in range(corner.position.x, corner.end.x):
			for y in range(corner.position.y, corner.end.y):
				var piece := ("t" if y == corner.position.y else "b")
				if x == corner.position.x:
					piece += "l"
				elif x == corner.end.x - 1:
					piece += "r"
				_v2_tile(Vector2i(x, y), room + "rug_%s.png" % piece, -18)
		var ci := 0
		for t in [Vector2(18.3, 9.4), Vector2(19.6, 10.2), Vector2(20.9, 9.5)]:
			_decor_sprite("room_common/cushion_%d.png" % ci, Vector2(t.x * TILE, t.y * TILE), Vector2i(int(t.x), int(t.y)))
			ci += 1
	for t in [Vector2i(1, 1), Vector2i(COLS - 2, 1)]:
		if not _seats.has(t) and not _walls.has(t):
			_decor_sprite("room_common/floor_plant.png", Vector2(t.x * TILE + 4, t.y * TILE - 6), t)
	for k in range(4):
		var h := absi(hash(Vector2i(k * 7 + 3, k * 5 + 1)))
		var t := Vector2i(2 + h % (COLS - 4), 3 + (h / 7) % (ROWS - 5))
		if not _walls.has(t) and not _seats.has(t):
			_v2_sprite(V2 + "furniture/floor_paper.png", Vector2(t.x * TILE + 8 + h % 12, t.y * TILE + 10 + h % 10), -17)

## Pick the idle loop from the student's drift (presentation only; drift itself is
## computed above and is unchanged). A faced student raises a hand: "you can talk to me".
## A3: proximity and withitness made visible. A small green "calm" when standing near a
## student drops them a drift band (never while they are already settled, so parking
## beside one student earns nothing), and a "?" over students behind you while you face
## the board.
func _room_feedback(info: Dictionary, ot: float, near: bool, unseen: bool) -> void:
	var band := 0 if ot < 35.0 else (1 if ot < 65.0 else 2)
	var node: Node2D = info.get("node", null)
	var fill: ColorRect = info.get("fill", null)
	if node == null or fill == null:
		return
	if near and band < int(info.get("band", band)):
		Juice.float_text(node, tr("calm"), fill.position + Vector2(-2, -16), Color("7fe08a"), UiText.fs(12))
	info["band"] = band
	var q: Label = info.get("q", null)
	if q == null and unseen:
		q = Label.new()
		q.text = "?"
		q.position = fill.position + Vector2(8, -22)
		q.z_index = 9
		q.add_theme_font_size_override("font_size", UiText.fs(14))
		q.add_theme_color_override("font_color", Color("ffd34e"))
		q.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		q.add_theme_constant_override("outline_size", 4)
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.add_child(q)
		info["q"] = q
	if q != null:
		q.visible = unseen

const FLARE_GAP := 10.0           # seconds between two flare-ups that count (new edition)
var _flare_wait := 0.0

## The plate has room for two digits.
func _count_shown() -> String:
	return str(_disruptions) if _disruptions < 100 else "99+"

## New edition: the counter never goes up on its own. You see whose flare-up it was, where they sit.
func _show_flare(info: Dictionary) -> void:
	var node: Node2D = info.get("node", null)
	var fill: ColorRect = info.get("fill", null)
	if not Edition.on() or node == null or fill == null or node.has_node("Flare"):
		return
	var l := Label.new()
	l.name = "Flare"
	l.text = tr("acting up!")
	l.z_index = 30
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", UiText.fs(13))
	l.add_theme_color_override("font_color", Color("fff6dc"))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("a83a34")
	plate.border_color = Color("2a2030")
	plate.set_border_width_all(2)
	plate.content_margin_left = 6
	plate.content_margin_right = 6
	l.add_theme_stylebox_override("normal", plate)
	node.add_child(l)
	l.reset_size()
	l.position = Vector2(roundf(-l.size.x * 0.5), DRIFT_FOOT - 60.0)
	Juice.pop_in(l)
	var off := l.create_tween()
	off.tween_interval(1.6)
	off.tween_callback(l.queue_free)
	if _disrupt_label != null:
		Juice.float_text(_hud_node(), "+1", _disrupt_label.position + Vector2(34, 4), Color("ff8a70"), UiText.fs(14))
	Sfx.play("turn_wrong")
	if _coach_hint != null:
		_coach_hint.text = "Coach Vee: %s is acting up. Go stand near them." % str(info.get("display_name", "")) if _room_names_shown() else tr("Coach Vee: someone is acting up. Look for the red sign.")
		_coach_hold_left = 4.0

## New edition: everyone heard and half the period gone: from here on, waiting for the bell teaches nothing. You may end it.
var _done_btn: Button = null
func _offer_end() -> void:
	var on: bool = Edition.on() and not input_locked and not _lesson_over and _npcs.size() > 0 and _engaged_count() >= _npcs.size() and _period_left > 8.0 and _period_left <= 0.67 * float(_scenario_cfg.get("period_seconds", PERIOD_SECONDS))
	if on and _done_btn == null:
		_done_btn = Hands.unlogged(Button.new())
		_done_btn.name = "EndLesson"
		_done_btn.text = "End the lesson"
		_done_btn.position = Vector2(DESIGN.x - 184, DESIGN.y - 116)
		_done_btn.size = Vector2(174, 62)
		_done_btn.focus_mode = Control.FOCUS_NONE
		_done_btn.add_theme_font_size_override("font_size", UiText.fs(14))
		load("res://scenes/ui/HubUi.gd").apply_button_style(_done_btn, true)
		_done_btn.z_index = 60
		_done_btn.pressed.connect(func():
			if not input_locked and not _lesson_over:
				_end_lesson(true))
		_hud_node().add_child(_done_btn)
		Juice.pop_in(_done_btn)
		if _coach_hint != null:
			_coach_hint.text = "Coach Vee: you've heard everyone. Settle the room, then end the lesson when you like."
			_coach_hold_left = 6.0
	if _done_btn != null:
		_done_btn.visible = on
	elif Edition.on() and not input_locked and not _lesson_over and not Game.lesson.get("told_end", false) and _npcs.size() > 0 and _engaged_count() >= _npcs.size() and _coach_hint != null:
		Game.lesson["told_end"] = true
		_coach_hint.text = "Coach Vee: you've heard everyone. Keep the room together a little longer, then you can end the lesson."
		_coach_hold_left = 6.0

## B5: name the drifting student in HUD text only while room support is Partial/Full.
func _room_names_shown() -> bool:
	return _room_support >= Scaffold.PARTIAL

func _set_student_state(info: Dictionary, faced: bool) -> void:
	var a = info.get("anim", null)
	if not (a is AnimatedSprite2D) or not a.sprite_frames.has_animation("focused"):
		return
	var ot := float(info.get("offtask", 0.0))
	var want := "hand" if faced else ("focused" if ot < 35.0 else ("restless" if ot < 65.0 else "drifting"))
	if a.animation != want:
		a.play(want)

## A y-sorted decor sprite (chairs, backpacks) that belongs to a tile row.
func _decor_sprite(rel: String, pos: Vector2, row_tile: Vector2i) -> void:
	var t := Art.tex(V2 + rel)
	if t == null:
		return
	var holder := Node2D.new()
	holder.position = Vector2(row_tile.x * TILE, row_tile.y * TILE)
	holder.z_index = 1
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.scale = Vector2(PX_PER_TEXEL, PX_PER_TEXEL)
	s.position = pos - holder.position
	holder.add_child(s)
	add_child(holder)

## Standalone (empty) desk on a seat tile; blocks the tile. Same cut-out desk, at the same
## texel density and placement, as the desks in front of seated students.
func _add_desk(tile: Vector2i) -> void:
	_walls[tile] = true
	var holder := Node2D.new()
	holder.position = Vector2(tile.x * TILE, tile.y * TILE)
	holder.z_index = 1
	holder.add_child(_desk_sprite(tile))
	add_child(holder)

## The desk cut out of desk.png (floor pixels removed), at the room's texel density, sitting
## on the bottom of its tile and centred. Falls back to the full tile if the cut-out fails.
func _desk_sprite(tile: Vector2i = Vector2i.ZERO) -> Node2D:
	if RoomStage.available():
		return RoomStage.desk(_room_style(), tile)
	var v2 := Art.tex(V2 + "room_%s/desk.png" % _room_style())
	if v2 == null:
		v2 = Art.tex(V2_DESK)
	if v2 != null:
		var d := Sprite2D.new()
		d.texture = v2
		d.centered = false
		d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		d.scale = Vector2(PX_PER_TEXEL, PX_PER_TEXEL)
		d.position = Vector2(round((TILE - v2.get_width() * PX_PER_TEXEL) / 2.0), round(TILE - v2.get_height() * PX_PER_TEXEL + 2))
		return d
	var cut := Art.cutout(DESK_TILE, FLOOR_TILE)
	var s := Sprite2D.new()
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if cut != null:
		s.texture = cut
		s.scale = Vector2(PX_PER_TEXEL, PX_PER_TEXEL)
		var sz := Vector2(cut.get_width(), cut.get_height()) * PX_PER_TEXEL
		s.position = Vector2(round((TILE - sz.x) / 2.0), round(TILE - 1.0 - sz.y))
	else:
		var full := Art.tex(DESK_TILE)
		if full != null:
			s.texture = full
			s.scale = Vector2(TILE / float(full.get_width()), TILE / float(full.get_height()))
	return s

func _add_wall(tile: Vector2i, color: Color = COLOR_WALL) -> void:
	_put_tile(tile, "res://assets/tiles/wall.png", color, -10, true)

## Places a textured tile if the PNG is imported, else a flat ColorRect. Marks the tile
## as a wall (blocking) when is_wall is true.
func _put_tile(tile: Vector2i, tex_path: String, color: Color, z: int, is_wall: bool) -> void:
	if is_wall:
		_walls[tile] = true
	var t := Art.tex(tex_path)
	if t != null:
		var s := Sprite2D.new()
		s.texture = t
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(TILE / float(t.get_width()), TILE / float(t.get_height()))
		s.position = Vector2(tile.x * TILE, tile.y * TILE)
		s.z_index = z
		add_child(s)
	else:
		_add_rect(Vector2(tile.x * TILE, tile.y * TILE), Vector2(TILE, TILE), color, z)

func _decor(tile: Vector2i, tex_path: String) -> void:
	var t := Art.tex(tex_path)
	if t != null:
		var s := Sprite2D.new()
		s.texture = t
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(TILE / float(t.get_width()), TILE / float(t.get_height()))
		s.position = Vector2(tile.x * TILE, tile.y * TILE)
		s.z_index = -9
		add_child(s)

func _add_rect(pos: Vector2, size: Vector2, color: Color, z: int) -> void:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.z_index = z
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)

## Shows earned badges as icons in the top-right (GAME_CONCEPT.md gym-badge progression).
func _add_badge_strip() -> void:
	var order := BadgeMoment.ORDER
	var got := order.filter(func(b): return GameState.has_badge(b)).size()
	if got > 0:
		_hud_plate(Vector2(DESIGN.x - 14.0 - got * 23.0, 3), Vector2(got * 23.0 + 10.0, 34), Color.WHITE, "plate")
	var x := DESIGN.x - 32.0
	for id in order:
		if not GameState.has_badge(id):
			continue
		var t := Art.tex("res://assets/ui/badge_%s.png" % id)
		if t == null:
			continue
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.position = Vector2(x, 9)
		r.size = Vector2(22, 22)
		r.z_index = 60
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud_node().add_child(r)
		x -= 23.0

# --- actors ------------------------------------------------------------------

## Build a looping idle AnimatedSprite2D from a 6-frame strip (<persona>_idle.png, 192x64:
## neutral/breathe/look-left/look-right/hand-raise/lean-work). Returns null if the strip is
## absent, so the caller falls back to the static stand frame. Animation + tempo + start
## frame are picked by scenario format and randomized so the class is not in lockstep.
func _build_idle_anim(persona_id: String, feety: float) -> AnimatedSprite2D:
	var v3 := Art.tex("res://assets/v3/cast/%s_seat.png" % persona_id)
	var sheet := v3
	if sheet == null:
		sheet = Art.tex(V2 + "sprites/%s_seated.png" % persona_id)
	if sheet == null:
		sheet = Art.tex("res://assets/sprites/%s_idle.png" % persona_id)
	if sheet == null:
		return null
	var nframes := 10 if v3 != null else (7 if sheet.resource_path.contains("/v2/") else 6)
	var fw := int(sheet.get_width() / float(nframes))
	var fh := int(sheet.get_height())
	if fw < 8 or fh < 16:
		return null
	var b0 := Art.opaque_bounds(sheet, Rect2i(0, 0, fw, fh))
	if b0.size.y <= 0:
		return null
	var sc := 1.0 if v3 != null else PX_PER_TEXEL   # v3 sheets are drawn at 32 texels per tile
	var frames := SpriteFrames.new()
	var sets := {
		"idle": [0, 1, 0, 2, 0, 3],
		"discuss": [0, 1, 4, 0, 2, 1],
		"work": [0, 5, 0, 1, 5, 0],
	}
	if nframes >= 7:
		# v2 and v3: animation follows the student's state (see _set_student_state)
		sets = {
			"focused": [0, 1, 0, 1, 0, 6, 0, 1],      # breathing + an occasional blink
			"restless": [2, 0, 3, 0, 2, 3, 0, 6],     # glancing around
			"drifting": [5, 5, 2, 5, 5, 3],           # head down, looking away
			"hand": [4],                              # hand up: the teacher is facing them
		}
		if nframes == 10:
			sets["hand"] = [4, 9]
	for anim_name in sets:
		frames.add_animation(anim_name)
		frames.set_animation_loop(anim_name, true)
		frames.set_animation_speed(anim_name, 2.5)
		for i in sets[anim_name]:
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2(int(i) * fw, 0, fw, fh)
			frames.add_frame(anim_name, at)
	frames.remove_animation("default")
	var asp := AnimatedSprite2D.new()
	asp.sprite_frames = frames
	asp.centered = false
	asp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if v3 != null:
		Crisp.on(asp)
	asp.set_meta("figure_h", float(b0.size.y) * sc)
	asp.scale = Vector2(sc, sc)
	asp.position = Vector2(TILE / 2.0 - (float(b0.position.x) + float(b0.size.x) / 2.0) * sc, feety - float(b0.position.y + b0.size.y) * sc)
	var anim := "idle"
	if nframes >= 7:
		anim = "focused"
	elif _format == "group_work":
		anim = "work"
	elif _format == "discussion":
		anim = "discuss"
	asp.play(anim)
	asp.speed_scale = 0.7 + randf() * 0.6   # desync tempo per student
	asp.frame = randi() % 6                  # desync starting frame
	return asp

func _spawn_npc(tile: Vector2i, persona_id: String, display_name: String) -> void:
	var node := Node2D.new()
	node.position = Vector2(tile.x * TILE, tile.y * TILE)
	var head_y := 0.0
	var char_spr: Node2D = null    # the character body, animated with an idle/gesture loop
	var sheet := Art.tex("res://assets/sprites/%s_walk.png" % persona_id)
	var t := Art.tex("res://assets/sprites/%s_ow.png" % persona_id)
	# The student sits BEHIND their desk: feet at the bottom of the seat tile, then the desk
	# is drawn after (in front), covering the legs. Same texel density as the room.
	var feety := SEAT_FEET_Y - (5.0 if RoomStage.available() else 0.0)   # on a chair, not standing
	var idle_anim := _build_idle_anim(persona_id, feety)
	if idle_anim != null:
		node.add_child(idle_anim)
		char_spr = idle_anim
		head_y = feety - float(idle_anim.get_meta("figure_h"))
	elif sheet != null and sheet.get_width() >= 48 and sheet.get_height() >= 128:
		# Normalize by the DRAWN figure (stand frame), not the cell, so all students match.
		var cw := int(sheet.get_width() / 3.0)
		var ch := int(sheet.get_height() / 4.0)
		var b := Art.opaque_bounds(sheet, Rect2i(cw, 0, cw, ch))
		var sc := PX_PER_TEXEL
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(cw, 0, cw, ch)
		var s := Sprite2D.new()
		s.texture = at
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(sc, sc)
		s.position = Vector2(TILE / 2.0 - (float(b.position.x) + float(b.size.x) / 2.0) * sc, feety - float(b.position.y + b.size.y) * sc)
		node.add_child(s)
		char_spr = s
		head_y = feety - b.size.y * sc
	elif t != null:
		var tb := Art.opaque_bounds(t, Rect2i(0, 0, t.get_width(), t.get_height()))
		# Legacy half-resolution (16x32) sheet: drawn at 2x texels to match 32x64 sheets.
		var sc2 := PX_PER_TEXEL * (64.0 / float(maxi(1, t.get_height())))
		var s2 := Sprite2D.new()
		s2.texture = t
		s2.centered = false
		s2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s2.scale = Vector2(sc2, sc2)
		s2.position = Vector2(TILE / 2.0 - (float(tb.position.x) + float(tb.size.x) / 2.0) * sc2, feety - float(tb.position.y + tb.size.y) * sc2)
		node.add_child(s2)
		head_y = feety - tb.size.y * sc2
	else:
		var body := ColorRect.new()
		body.size = Vector2(TILE * 0.7, TILE * STUDENT_TILES_TALL)
		body.position = Vector2(TILE * 0.15, feety - TILE * STUDENT_TILES_TALL)
		body.color = _persona_color(persona_id)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.add_child(body)
		head_y = feety - STUDENT_TILES_TALL * TILE

	node.add_child(_desk_sprite(tile))   # in front of the seated student
	_add_talk_emote(node, head_y)

	# Name card on the front of the desk, centred, drawn above every body so a student in the next row
	# can never clip it, and high enough to clear their hair (RoomClearTest measures all of this).
	var tag := Label.new()
	tag.text = display_name
	tag.position = Vector2(-TILE * 0.75, TILE - 18.0 - 1.5 * GameState.ui_font_delta())
	tag.size = Vector2(TILE * 2.5, 14)
	tag.theme_type_variation = UiText.NAME
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.z_index = 8
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_px := UiText.fs(13)              # desks stand two tiles apart: a long name is set a little smaller
	while name_px > 11 and ThemeDB.get_project_theme().get_font("font", UiText.NAME).get_string_size(tr(display_name), HORIZONTAL_ALIGNMENT_LEFT, -1, name_px).x > TILE * 1.8:
		name_px -= 1
		tag.position.y += 1.5
	tag.add_theme_font_size_override("font_size", name_px)
	tag.add_theme_color_override("font_color", Color.WHITE)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	tag.add_theme_constant_override("outline_size", 4)
	node.add_child(tag)
	if Edition.on() and (Game.lesson.get("voiced", {}) as Dictionary).has(persona_id):      # who has been heard already
		tag.add_theme_color_override("font_color", Color("8ff0a0"))
		var tick := TextureRect.new()
		tick.name = "Heard"
		tick.texture = Art.tex(str(ResultsCard.ICONS["right"]))
		tick.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tick.position = Vector2(TILE - 11.0, 1.0)       # on the corner of their desk: beside the name it met the next one's
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.z_index = 8
		node.add_child(tick)

	# Off-task bar above the head (green = attentive, red = drifting).
	var barbg := ColorRect.new()
	barbg.size = Vector2(6, 26)                 # upright beside them: over the head it hid behind the next row's names
	barbg.position = Vector2(-7, DRIFT_FOOT - 25.0)
	barbg.color = Color(0, 0, 0, 0.6)
	barbg.z_index = 9
	node.add_child(barbg)
	var barfill := ColorRect.new()
	barfill.size = Vector2(4, 0)
	barfill.position = Vector2(-6, DRIFT_FOOT)
	barfill.color = Color(0.3, 0.8, 0.4)
	barfill.z_index = 9
	node.add_child(barfill)

	node.z_index = 1
	add_child(node)
	_npcs[tile] = {
		"persona_id": persona_id, "display_name": display_name, "node": node,
		"offtask": 0.0, "fill": barfill, "anim": char_spr,
	}

const DRIFT_FOOT := 15.0      # where the upright drift bar stands, from the top of the tile

## A bobbing "!" bubble just above an NPC's head to invite interaction.
func _add_talk_emote(node: Node2D, head_y: float) -> void:
	if RoomStage.available():
		var b := RoomStage.sprite("props/bubble.png", Vector2(TILE + 1.0, head_y + 2.0))
		b.hframes = 2
		b.z_index = 5
		node.add_child(b)
		if Juice.motion_ok():
			var lift := b.position.y
			var bt := create_tween().set_loops()
			bt.tween_property(b, "position:y", lift - 3.0, 0.7).set_trans(Tween.TRANS_SINE)
			bt.tween_callback(func(): b.frame = 1 - b.frame)
			bt.tween_property(b, "position:y", lift, 0.7).set_trans(Tween.TRANS_SINE)
			bt.tween_callback(func(): b.frame = 1 - b.frame)
		return
	var t := Art.tex(V2 + "ui/talk_bubble.png")
	var v2 := t != null
	if t == null:
		t = Art.tex("res://assets/ui/emote_exclaim.png")
	if t == null:
		return
	var e := Sprite2D.new()
	e.texture = t
	e.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sc := PX_PER_TEXEL if v2 else 20.0 / float(t.get_width())
	e.scale = Vector2(sc, sc)
	# Beside the head (upper right), so it never sits on the row above.
	# Reserved slots: the name sits under the desk, the drift bar over the head, and the
	# bubble to the right of the shoulders, so none of them can land on a neighbour's.
	e.position = Vector2(TILE + 6.0, head_y + 20.0) if v2 else Vector2(TILE / 2.0 - 10.0, head_y - 32.0)
	e.z_index = 5
	node.add_child(e)
	var y0 := e.position.y
	var tw := create_tween().set_loops()
	tw.tween_property(e, "position:y", y0 - 4.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(e, "position:y", y0, 0.6).set_trans(Tween.TRANS_SINE)

func _spawn_player(tile: Vector2i) -> void:
	var p := Node2D.new()
	p.set_script(load("res://scenes/overworld/Player.gd"))
	p.position = Vector2(tile.x * TILE, tile.y * TILE)
	p.z_index = 1   # same layer as students and desks; y-sort decides overlap
	p.overworld = self          # set before add_child so _ready() can read TILE
	add_child(p)
	_player = p

# --- live classroom management (proximity + withitness) ----------------------

## Translucent rounded plate that groups HUD text so it reads over any floor art.
func _hud_plate(pos: Vector2, size: Vector2, _accent: Color = Color.WHITE, kind := "board") -> Panel:
	var p := UiKit.panel(kind)
	p.position = pos
	p.size = size
	p.z_index = 55
	_hud_node().add_child(p)
	return p

## HUD lives in 960x540 design coordinates on a node placed at -ROOM_ORIGIN, so it frames
## the room instead of sitting on it.
func _hud_node() -> Node2D:
	if _hud == null:
		_hud = Node2D.new()
		_hud.name = "Hud"
		_hud.position = -ROOM_ORIGIN
		_hud.z_index = 50
		add_child(_hud)
	return _hud

const HUD_ATT_W := 150.0
const HUD_COMP_W := 120.0
const OBJ_TOAST_SECONDS := 3.0
const COACH_HOLD_SECONDS := 6.0
## The player's own O press / tap wins: objective-change toasts stay quiet this long after
## it, so the panel never reopens right after they closed it (attention hovering at an
## objective's bar flips the met count every few seconds).
const OBJ_PLAYER_QUIET_SECONDS := 8.0

## Classroom HUD lives in two bands that never cover a student: the front wall row
## (top, y 0-40) and the back wall row + empty aisle (bottom). Seats are rows 3-10.
## Objectives are collapsed to one line (O or click to expand) and pop open briefly
## when one is met.
func _build_hud() -> void:
	var top := 2.0
	var bot := DESIGN.y - 44.0
	# Separate small plates over the back wall, so the room runs to the edge of the screen.
	for span in [Vector2(6, 362), Vector2(374, 84), Vector2(464, 172)]:
		_hud_plate(Vector2(span.x, top + 1), Vector2(span.y, 40), Color.WHITE, "plate")
	_hud_plate(Vector2(4, bot), Vector2(DESIGN.x - 8, 42))

	_hud_icon("icon_attention", Vector2(16, top + 13))
	_hud_text("ATTENTION", Vector2(38, top + 5), UiText.HUD)
	_hud_bar_bg(Vector2(38, top + 24), Vector2(HUD_ATT_W + 4, 12))
	_attention_fill = _hud_fill(Vector2(40, top + 26), Vector2(HUD_ATT_W, 8), Color("5fbf6a"))

	_hud_icon("icon_composure", Vector2(212, top + 13))
	_hud_text("COMPOSURE", Vector2(234, top + 5), UiText.HUD, Color("f2eedd"))
	_hud_bar_bg(Vector2(234, top + 24), Vector2(HUD_COMP_W + 4, 12))
	_composure_fill = _hud_fill(Vector2(236, top + 26), Vector2(HUD_COMP_W, 8), Color("ec8a6e"))
	_composure_fill.size = Vector2(HUD_COMP_W * _composure / GameState.max_composure(), 8)

	_hud_icon("icon_clock", Vector2(380, top + 13))
	_hud_text("PERIOD", Vector2(402, top + 3), UiText.HUD)
	_clock_label = _hud_text("2:00", Vector2(402, top + 17), UiText.HUD_VALUE)
	_hud_text("DISRUPTIONS", Vector2(472, top + 3), UiText.HUD)
	_disrupt_label = _hud_text(_count_shown(), Vector2(472, top + 17), UiText.HUD_VALUE, Color("e0a93a"))
	_hud_text(tr("HEARD"), Vector2(572, top + 3), UiText.HUD)
	_equity_label = _hud_text("0/0", Vector2(572, top + 17), UiText.HUD_VALUE, Color("6fa8e8"))

	_objective_toggle = Button.new()
	_objective_toggle.position = Vector2(648, top + 1)
	_objective_toggle.size = Vector2(164, 62)
	_objective_toggle.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_objective_toggle, 14 + GameState.ui_font_delta())
	_objective_toggle.z_index = 60
	_objective_toggle.pressed.connect(_toggle_objectives_by_player)
	_hud_node().add_child(_objective_toggle)

	# Expanded objectives: over the left wall columns, clear of every seat.
	_objective_plate = _hud_plate(Vector2(4, ROOM_ORIGIN.y - 30), Vector2(OBJ_PANEL_W, 300))
	# Each objective is a two-column row (mark | skill, count and rule), so a line that
	# wraps stays under its own text instead of falling back to the left edge.
	_objective_label = RichTextLabel.new()
	_objective_label.bbcode_enabled = true
	_objective_label.scroll_active = false
	_objective_label.clip_contents = true
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # built from tr() parts
	_objective_label.position = Vector2(18, ROOM_ORIGIN.y - 18)
	_objective_label.size = Vector2(OBJ_PANEL_W - 28, 276)
	_objective_label.fit_content = true   # the plate follows the text (see _fit_objective_plate)
	_objective_label.add_theme_font_size_override("normal_font_size", UiText.fs(12))
	_objective_label.add_theme_font_size_override("bold_font_size", UiText.fs(12))
	_objective_label.add_theme_color_override("default_color", Color("f2eedd"))
	_objective_label.add_theme_constant_override("table_h_separation", 6)
	_objective_label.add_theme_constant_override("line_separation", 1)
	_objective_label.z_index = 60
	_hud_node().add_child(_objective_label)
	_set_objectives_open(false, false)

	var vee_tex := Art.tex("res://assets/portraits/coach_vee_neutral.png")
	if vee_tex != null:
		var vee := TextureRect.new()
		vee.texture = vee_tex
		vee.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# Coach Vee leans in over the edge of the band rather than sitting in a box.
		vee.position = Vector2(8, bot - 24)
		vee.size = Vector2(64, 68)
		vee.clip_contents = true
		Crisp.on(vee)
		vee.z_index = 60
		_hud_node().add_child(vee)
	_interact_label = _hud_text("", Vector2(80, bot + 3), UiText.HUD, Color("ffd34e"))
	_interact_label.size = Vector2(580, 18)
	_interact_label.clip_text = true
	var keys := _hud_text("Tap a student to talk" if InputFeel.is_touch() else "Arrows or click | Z talk | O goals | Esc leave",
		Vector2(DESIGN.x - 290, bot + 3), UiText.HUD, Color("b9b7a8"))
	keys.size = Vector2(276, 18)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_coach_hint = _hud_text("", Vector2(80, bot + 19), UiText.BODY_SMALL_ON_BOARD, Color("a8d8b0"))
	_coach_hint.size = Vector2(DESIGN.x - 98, 18)
	_coach_hint.clip_text = true
	if InputFeel.is_touch():                  # there is no Esc on a phone: the same question, from a button
		var leave := Hands.unlogged(Button.new())
		_leave_btn = leave
		leave.text = "Leave"
		leave.position = Vector2(DESIGN.x - 104, bot - 4)
		leave.size = Vector2(96, 44)
		leave.focus_mode = Control.FOCUS_NONE
		UiKit.style_button(leave, 13 + GameState.ui_font_delta())
		leave.z_index = 60
		leave.pressed.connect(func():
			if not input_locked and not _lesson_over:
				_confirm_leave())
		_hud_node().add_child(leave)
		keys.position.x -= 100.0
		_coach_hint.size.x -= 100.0

func _hud_icon(name: String, pos: Vector2) -> void:
	var t := Art.tex(V2 + "ui/%s.png" % name)
	if t == null:
		return
	var r := TextureRect.new()
	r.texture = t
	r.position = pos
	r.size = Vector2(16, 16)
	r.z_index = 60
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_node().add_child(r)

func _hud_text(t: String, pos: Vector2, variation: StringName, color: Variant = null) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiText.style(l, variation, color)
	l.z_index = 60
	_hud_node().add_child(l)
	return l

func _hud_bar_bg(pos: Vector2, size: Vector2) -> void:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = size
	bg.color = Color("14131c")
	bg.z_index = 60
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_node().add_child(bg)

func _hud_fill(pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var f := ColorRect.new()
	f.position = pos
	f.size = size
	f.color = color
	f.z_index = 61
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_node().add_child(f)
	return f

## Collapsed: one line in the top band. Open: list on the left wall. `toast` = auto-open
## for a few seconds (an objective changed), then close again unless the player opened it.
## Wide enough that a rule wraps to two lines at most, tall enough for every row: the
## plate is sized from the text so nothing is clipped in either language.
const OBJ_PANEL_W := 236.0

func _fit_objective_plate() -> void:
	if _objective_plate != null and _objective_label != null:
		_objective_plate.size.y = maxf(60.0, _objective_label.get_content_height() + 24.0)

func _toggle_objectives_by_player() -> void:
	_set_objectives_open(not _objectives_open, false)
	_objectives_shut = Edition.on() and not _objectives_open
	_objective_quiet_left = OBJ_PLAYER_QUIET_SECONDS

func _set_objectives_open(open: bool, toast: bool) -> void:
	_objectives_open = open
	_objective_toast_left = OBJ_TOAST_SECONDS if (open and toast) else 0.0
	if _objective_plate != null:
		_objective_plate.visible = open
	if _objective_label != null:
		_objective_label.visible = open
	_refresh_objective_toggle()

func _refresh_objective_toggle() -> void:
	if _objective_toggle != null:
		var vals := [_last_objectives_met, _objectives.size(), tr("hide") if _objectives_open else tr("show")]
		var full := "Objectives %d/%d  [O] %s" % vals
		_objective_toggle.set_meta("log_text", full)
		_objective_toggle.text = "Objectives %d/%d  %s" % vals if InputFeel.is_touch() else full

## The camera has weight: it leans a few pixels after the teacher and settles. It never
## crops the room, because seeing the whole class at once is part of the job.
func _lean_camera(delta: float) -> void:
	if not Juice.motion_ok() or _player == null:
		return
	var mid := Vector2(COLS, ROWS) * TILE * 0.5
	var want: Vector2 = ((mid - _player.position) * Vector2(0.034, 0.05)).clamp(Vector2(-13, -10), Vector2(13, 10))
	var next := _cam.lerp(want, 1.0 - exp(-3.2 * delta))
	position += next - _cam
	_hud_node().position -= next - _cam
	if _overlay != null and is_instance_valid(_overlay) and _overlay.get_parent() == self:
		_overlay.position -= next - _cam
	_cam = next

func _reset_camera() -> void:
	_cam = Vector2.ZERO
	_hud_node().position = -ROOM_ORIGIN

func _process(delta: float) -> void:
	if _player == null:
		return
	_lean_camera(delta)
	if _ambience != null:
		_ambience.set_day(1.0 - _period_left / maxf(1.0, float(_scenario_cfg.get("period_seconds", PERIOD_SECONDS))))
	if input_locked and not _lesson_over and _interrupt_clock_left > 0.0:
		# B4: the class does not wait while you decide; the clock runs a little.
		var dt := minf(delta, _interrupt_clock_left)
		_interrupt_clock_left -= dt
		_period_left = maxf(0.0, _period_left - dt)
		if _clock_label != null:
			_clock_label.text = "%d:%02d" % [int(_period_left) / 60, int(_period_left) % 60]
	_show_reach()
	if _lesson_over or input_locked:
		return

	# Period clock.
	_period_left -= delta
	if _clock_label != null:
		_clock_label.text = "%d:%02d" % [int(_period_left) / 60, int(_period_left) % 60]
	if _period_left <= 0.0:
		_end_lesson()
		return

	# Interrupt events the teacher must triage.
	_next_interrupt -= delta
	if _next_interrupt <= 0.0 and Edition.on() and _period_left < 15.0:
		_next_interrupt = 60.0                       # nobody walks in on the last seconds: the bell is next
	if _next_interrupt <= 0.0:
		_trigger_interrupt()
		return

	_flare_wait -= delta
	_offer_end()
	if not _npcs.is_empty():
		var ptile: Vector2i = _player.current_tile()
		var facing_up: bool = _player.facing == Vector2i(0, -1)   # writing at the board, back to class
		if facing_up and Edition.on() and _npcs.keys().any(func(at): return at.y < ptile.y):
			facing_up = false                        # you are looking at students, not at the board
		if facing_up:
			_back_secs += delta

		var total := 0.0
		var worst := 0.0
		var worst_name := ""
		for st in _npcs.keys():
			var info: Dictionary = _npcs[st]
			var ot: float = info.get("offtask", 0.0)
			var dist: int = abs(ptile.x - st.x) + abs(ptile.y - st.y)
			if dist <= PROX_TILES:
				ot -= OFFTASK_RECOVER * delta            # proximity control
			else:
				var rise := _offtask_rise
				if facing_up:
					rise *= OFFTASK_AWAY_MULT            # not withit
				else:
					ot -= WITHIT_RECOVER * delta         # scanning the class
				ot += rise * delta
			ot = clampf(ot, 0.0, 100.0)
			if ot >= 100.0:
				ot = 40.0 if Edition.on() else 65.0      # brief cooldown after a flare-up; long enough there to win the room back
				if not Edition.on() or _flare_wait <= 0.0:   # one at a time: a room left alone is one problem, not ten a second
					_flare_wait = FLARE_GAP
					_disruptions += 1
					if _disrupt_label != null:
						_disrupt_label.text = _count_shown()
					_show_flare(info)
			info["offtask"] = ot
			_room_feedback(info, ot, dist <= PROX_TILES, facing_up and st.y > ptile.y and dist > PROX_TILES)
			var fill: ColorRect = info.get("fill", null)
			if fill != null:
				fill.size = Vector2(4, 24.0 * ot / 100.0)
				fill.position.y = DRIFT_FOOT - fill.size.y
				fill.color = Color(0.3, 0.8, 0.4).lerp(Color(0.9, 0.3, 0.25), ot / 100.0)
			total += ot
			if ot > worst:
				worst = ot
				worst_name = info.get("display_name", "")

		if _attention_fill != null:
			var attention := 100.0 - total / float(_npcs.size())
			_attention_fill.size = Vector2(HUD_ATT_W * attention / 100.0, 8)
			_attention_fill.color = Color("ec8a6e").lerp(Color("5fbf6a"), attention / 100.0)

		if _equity_label != null:
			_equity_label.text = "%d/%d" % [_engaged_count(), _npcs.size()]

		# Room cue shares the bottom line with the talk prompt (talk prompt wins when facing a student).
		# B5: at Light/Off support the HUD stops doing the noticing; read the postures.
		if Edition.on() and _flare_wait > FLARE_GAP - 4.0:
			_room_cue = ""                           # the coach line names one student: not a second one above it
		elif worst >= 45.0 and not _room_names_shown():
			_room_cue = tr("Watch how they're sitting. That tells you who's drifting.")
		elif worst >= 70.0:
			_room_cue = "%s is drifting. Get over there now." % worst_name if Edition.on() else "%s is drifting (%d%%). Get over there now." % [worst_name, int(worst)]
		elif worst >= 45.0:
			_room_cue = "%s is starting to drift." % worst_name if Edition.on() else "%s is starting to drift (%d%%)." % [worst_name, int(worst)]
		else:
			_room_cue = "Room's settled. Green bar is focused, red is drifting." if worst < 35.0 else "Green bar is focused, red is drifting."
			if Edition.on():                         # the bar is empty until somebody drifts
				_room_cue = "Room's settled." if worst < 35.0 else "The bar beside a student fills and turns red as they drift."

		var faced: Vector2i = in_reach(ptile, _player.facing)
		for st2 in _npcs.keys():
			_set_student_state(_npcs[st2], st2 == faced)
		if _interact_label != null:
			var npc: Dictionary = npc_at(faced)
			if not npc.is_empty():
				_interact_label.text = ("Tap %s to talk" if InputFeel.is_touch() else "Press Z to talk to %s") % npc.get("display_name", "student")
			else:
				_interact_label.text = _room_cue

		if _objective_label != null:
			var attention_now := 100.0 - total / float(_npcs.size())
			_objective_label.text = _objectives_status(attention_now)
			_fit_objective_plate()
			var met := _objectives_met_count(attention_now)
			if met == _objectives.size():
				_met_all = [Time.get_ticks_msec(), attention_now]
			if met != _last_objectives_met:
				var first := _last_objectives_met < 0
				_last_objectives_met = met
				if not first and not _objectives_open and not _objectives_shut and _objective_quiet_left <= 0.0:
					_set_objectives_open(true, true)
				_refresh_objective_toggle()
			_objective_quiet_left = maxf(0.0, _objective_quiet_left - delta)
			if _objective_toast_left > 0.0:
				_objective_toast_left -= delta
				if _objective_toast_left <= 0.0:
					_set_objectives_open(false, false)

		_coach_hold_left = maxf(0.0, _coach_hold_left - delta)
		if _coach_hint != null and _coach_hold_left <= 0.0:
			if facing_up and worst > 30.0:
				_coach_hint.text = "Coach Vee: turn around. They drift when your back is to them."
			elif worst >= 60.0 and not _room_names_shown():
				_coach_hint.text = tr("Coach Vee: someone's drifting. Look around, then walk over.")
			elif worst >= 60.0:
				_coach_hint.text = "Coach Vee: %s is drifting. Go stand near them." % worst_name
			elif worst >= 35.0:
				_coach_hint.text = "Coach Vee: getting a bit restless in here. Keep moving."
			else:
				_coach_hint.text = "Coach Vee: they're with you. Keep walking the room."

# --- interrupt events + lesson debrief ---------------------------------------

func _trigger_interrupt(idx: int = -1) -> void:
	Sfx.play("interrupt")
	var n := idx if idx >= 0 and idx < INTERRUPTS.size() else randi() % INTERRUPTS.size()
	if Edition.on() and idx < 0:              # none comes twice before the others have come once
		var seen: Array = Game.lesson.get("seen_events", [])
		if seen.size() >= INTERRUPTS.size():
			seen = [seen.back()]                 # and never the same one twice running
		while n in seen:
			n = (n + 1) % INTERRUPTS.size()
		seen.append(n)
		Game.lesson["seen_events"] = seen
	var ev: Dictionary = INTERRUPTS[n]
	_interrupt_clock_left = Tuning.INTERRUPT_CLOCK_SECONDS
	if bool(ev.get("ladder", false)):
		_show_ladder_card(ev)
		return
	var options: Array = ev["options"]
	if Edition.on():                         # the good answer is not always on top
		options = options.duplicate()
		options.shuffle()
	_show_overlay(str(ev["text"]), options)

## One neutral chip colour for every step: colour must not hint which step is right; the
## outcome in the room teaches that.
const LADDER_CHIP_COLOR := Color("4a5a72")

## B4: a behaviour card on paper. The students involved are named and shown (and look
## restless in the room); options come in a shuffled order, each tagged with its ladder
## step, so the vocabulary is taught without the order giving the answer away.
func _show_ladder_card(ev: Dictionary) -> void:
	input_locked = true
	_set_objectives_open(false, false)
	if _objective_toggle != null:
		_objective_toggle.hide()
	if _leave_btn != null:
		_leave_btn.hide()
	if _done_btn != null:
		_done_btn.hide()
	_overlay = Control.new()
	_overlay.set_meta("card", true)          # FocusKeys keeps the keys on it
	_overlay.position = -ROOM_ORIGIN - _cam
	_overlay.size = DESIGN
	_overlay.z_index = 100
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.size = get_viewport_rect().size.max(DESIGN)      # a wide phone shows more than the page
	dim.position = (DESIGN - dim.size) * 0.5
	dim.color = Color(0, 0, 0, 0.45)
	_overlay.add_child(dim)
	var who: Array = _ladder_pair() if bool(ev.get("pair", false)) else []
	for st in who:
		_npcs[st]["offtask"] = maxf(float(_npcs[st].get("offtask", 0.0)), 72.0)
		_set_student_state(_npcs[st], false)
	_overlay.set_meta("who_names", who.map(func(t): return str(_npcs[t].get("display_name", ""))))
	var lowest := lowest_working_tier(ev["options"])
	var opts: Array = []
	for o in ev["options"]:
		var oo: Dictionary = (o as Dictionary).duplicate()
		oo["_lowest_working"] = lowest
		oo["_who"] = who
		opts.append(oo)
	opts.shuffle()
	var pw := 640.0
	var ph := 96.0 + (64.0 if not who.is_empty() else 0.0) + opts.size() * 66.0 + 12.0
	var card := UiKit.panel("paper")
	card.position = Vector2((DESIGN.x - pw) / 2.0, (DESIGN.y - ph) / 2.0)
	card.size = Vector2(pw, ph)
	_overlay.add_child(card)
	var ink := Color("14131c")
	var head := Label.new()
	head.text = str(ev["text"])
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(pw - 48, 0)   # wrap width fixed before the height resolves
	head.add_theme_font_size_override("font_size", UiText.fs(18))
	head.add_theme_color_override("font_color", ink)
	card.add_child(head)
	head.position = Vector2(24, 18)
	head.size = Vector2(pw - 48, 48)
	var y := 72.0
	if not who.is_empty():
		var x := 24.0
		for st in who:
			var info: Dictionary = _npcs[st]
			var pid := str(info.get("persona_id", ""))
			var pt := TextureRect.new()
			pt.texture = Art.tex(UiKit.portrait_path("res://assets/portraits/%s_neutral.png" % pid))
			pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.add_child(pt)
			pt.position = Vector2(x, y)
			pt.size = Vector2(52, 52)
			var nm := Label.new()
			nm.text = str(info.get("display_name", ""))
			nm.add_theme_font_size_override("font_size", UiText.fs(14))
			nm.add_theme_color_override("font_color", ink)
			card.add_child(nm)
			nm.position = Vector2(x + 58, y + 16)
			x += 180.0
		y += 64.0
	var first: Button = null
	var choices: Array = []                  # 1 to 4 choose, as on every other card
	_overlay.set_meta("choices", choices)
	for opt in opts:
		var tier := int(opt.get("tier", 1))
		var b := Button.new()
		choices.append(b)
		b.text = tr(str(opt.get("label", ""))).format({"a": str(_npcs[who[0]].get("display_name", "")) if not who.is_empty() else tr("you")})
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for st2 in ["normal", "hover", "pressed", "disabled", "focus"]:
			var sb: StyleBoxTexture = (UiKit.board_button(st2) if st2 != "focus" else UiKit.button("focus")).duplicate()
			sb.content_margin_left = 150
			b.add_theme_stylebox_override(st2, sb)
		b.add_theme_font_size_override("font_size", UiText.fs(14))
		b.pressed.connect(_on_ladder_choice.bind(opt))
		card.add_child(b)
		b.position = Vector2(24, y)
		b.size = Vector2(pw - 48, 62)
		var chip := Label.new()
		chip.text = tr(str(Tuning.LADDER_STEPS[tier - 1]))
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var csb := StyleBoxFlat.new()
		csb.bg_color = LADDER_CHIP_COLOR
		csb.set_corner_radius_all(4)
		chip.add_theme_stylebox_override("normal", csb)
		chip.add_theme_font_size_override("font_size", UiText.fs(12))
		chip.add_theme_color_override("font_color", Color.WHITE)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(chip)
		chip.position = Vector2(8, 19)
		chip.size = Vector2(132, 24)
		var badge := InputFeel.add_hotkey_badge(b, choices.size() - 1, UiText.fs(12), Vector2(10, 1))
		if badge != null:
			badge.add_theme_color_override("font_color", Color("f5cf6b"))
		if first == null:
			first = b
		y += 66.0
	Juice.pop_in(card)
	if first != null:
		first.grab_focus()

## Two seated students next to each other (the closest pair), for pair cards.
func _ladder_pair() -> Array:
	var keys: Array = _npcs.keys()
	if keys.size() < 2:
		return keys
	keys.shuffle()
	var a: Vector2i = keys[0]
	var best: Vector2i = keys[1]
	for k in keys.slice(1):
		if absi(k.x - a.x) + absi(k.y - a.y) < absi(best.x - a.x) + absi(best.y - a.y):
			best = k
	return [a, best]

## The choice plays out on the students involved, not only in the numbers.
func _on_ladder_choice(opt: Dictionary) -> void:
	var works := bool(opt.get("works", true))
	for st in opt.get("_who", []):
		if not _npcs.has(st):
			continue
		var info: Dictionary = _npcs[st]
		info["offtask"] = maxf(0.0, float(info.get("offtask", 0.0)) - 55.0) if works else maxf(float(info.get("offtask", 0.0)), 88.0)
		_set_student_state(info, false)
		var fill: ColorRect = info.get("fill", null)
		if fill != null:
			Juice.float_text(info["node"], tr("settled") if works else tr("still at it"), fill.position + Vector2(-8, -18),
				Color("7fe08a") if works else Color("ff8a70"), UiText.fs(12))
	_resolve_interrupt(opt)

## B4: the lowest ladder step that works for this card (0 if none is marked).
static func lowest_working_tier(options: Array) -> int:
	var best := 0
	for o in options:
		if bool(o.get("works", false)) and (best == 0 or int(o.get("tier", 9)) < best):
			best = int(o.get("tier", 9))
	return best

func _apply_noise(amount: float) -> void:
	for st in _npcs.keys():
		var info: Dictionary = _npcs[st]
		info["offtask"] = clampf(info.get("offtask", 0.0) + amount, 0.0, 100.0)

func _resolve_interrupt(opt: Dictionary) -> void:
	_interrupt_clock_left = 0.0
	var lowest := int(opt.get("_lowest_working", 0))
	var ladder_bonus := lowest > 0 and int(opt.get("tier", 0)) == lowest
	var dcomp := float(opt.get("dcomp", 0.0)) + (Tuning.LADDER_BONUS_COMPOSURE if ladder_bonus else 0.0)
	_composure = clampf(_composure + dcomp, 0.0, GameState.max_composure())
	_apply_noise(float(opt.get("dnoise", 0.0)))
	_disruptions += int(opt.get("ddis", 0))
	if _disrupt_label != null:
		_disrupt_label.text = _count_shown()
	if _composure_fill != null:
		_composure_fill.size = Vector2(HUD_COMP_W * _composure / GameState.max_composure(), 8)
	if _coach_hint != null:
		_coach_hint.text = "Coach Vee: " + str(opt.get("coach", ""))
		_coach_hold_left = COACH_HOLD_SECONDS   # the per-frame room hint used to overwrite it at once
	var ptile: Vector2i = _player.current_tile() if _player != null else Vector2i.ZERO
	Telemetry.log_event({
		"event": "interrupt_resolved", "scenario_id": str(Game.current_scenario_id),
		"choice": str(opt.get("label", "")), "dcomp": float(opt.get("dcomp", 0.0)),
		"dnoise": float(opt.get("dnoise", 0.0)), "ddis": int(opt.get("ddis", 0)),
		"composure": _composure, "disruptions": _disruptions,
		"player_tile": {"x": ptile.x, "y": ptile.y},
		"tier": int(opt.get("tier", 0)), "lowest_working_tier": lowest, "ladder_bonus": ladder_bonus,
		"students": (opt.get("_who", []) as Array).map(func(t): return str(_npcs[t].get("persona_id", "")) if _npcs.has(t) else ""),
		"works": bool(opt.get("works", true)),
	})
	_close_overlay()
	_next_interrupt = randf_range(INTERRUPT_MIN, INTERRUPT_MAX) * (Edition.INTERRUPT_SCALE if Edition.on() else 1.0)
	if _composure <= 0.0:
		_end_lesson()

func _end_lesson(by_hand := false) -> void:
	if _lesson_over:
		return
	_lesson_over = true
	if _equity_label != null:
		_equity_label.text = "%d/%d" % [_engaged_count(), _npcs.size()]      # the bell can ring before the counter was ever drawn
	var total := 0.0
	for st in _npcs.keys():
		total += _npcs[st].get("offtask", 0.0)
	var attention := 100.0 - total / float(max(1, _npcs.size()))
	if by_hand and _objectives_met_count(attention) < _objectives.size() and Time.get_ticks_msec() - int(_met_all[0]) < 2500:
		attention = _met_all[1]                                                 # you pressed on the numbers you could see
	if _attention_fill != null:                                                 # the same number the review shows
		_attention_fill.size.x = HUD_ATT_W * attention / 100.0
		_attention_fill.color = Color("ec8a6e").lerp(Color("5fbf6a"), attention / 100.0)
	var objective_tags: Array = []
	var stars := 0
	for o in _objectives:
		var ok := _objective_met(o, attention)
		if ok:
			stars += 1
		objective_tags.append("%s %s" % ["OK" if ok else "MISS", _objective_short_label(o)])
	var reward_info := {}
	var retry_info := _settle_retry_focus(attention)
	var cleared := stars == _objectives.size() and stars > 0
	if cleared and Edition.on():
		cleared = Edition.clears(str(_card_data(attention, stars, {})["rank"]))
	if cleared and _badge != "":
		var reward := GameState.award_badge(_badge)
		GameState.note_cleared(str(Game.current_scenario_id))
		reward_info = reward
		Sfx.play("badge")
		if not Edition.on():
			_note_run(attention, stars, bool(reward.get("level_up", false)))
	_pending_card = _card_data(attention, stars, reward_info)
	if Edition.on():                       # every lesson you finished is on the Board, with the grade of its review
		_note_run(attention, stars, bool(reward_info.get("level_up", false)))
	if bool(retry_info.get("met", false)):
		var rw: Dictionary = _pending_card["rewards"]
		rw["extra"] = [tr("+%d XP, retry goal met") % Tuning.RETRY_XP_BONUS]
		if bool(retry_info.get("level_up", false)):
			rw["level_up"] = true
			rw["level_after"] = int(retry_info.get("level_after", GameState.teacher_level))
	Telemetry.log_event({
		"event": "classroom_resolve", "scenario_id": str(Game.current_scenario_id),
		"title": _scenario_title, "attempt": _attempt,
		"stars": stars, "objectives": _objectives.size(), "objective_tags": objective_tags,
		"attention": attention, "composure": _composure, "disruptions": _disruptions,
		"engaged": _engaged_count(), "students": _npcs.size(),
		"won": cleared,
	})
	Telemetry.upload_competency()
	Telemetry.flush()
	_lesson_won = cleared
	var reflection_options := _reflection_options(attention)
	_last_moves = []
	var i := 0
	for m in Game.lesson.get("moves", []):
		i += 1
		var mm: Dictionary = (m as Dictionary).duplicate()
		mm["turn"] = i
		mm.merge((Game.lesson.get("talk_moves", {}) as Dictionary).get(i - 1, {}), true)   # who it was with, and which turn
		_last_moves.append(mm)
	if Edition.on() and _last_moves.is_empty():
		_last_moves = Game.lesson.get("table_moves", [])
	_last_group_moves = int(Game.lesson.get("group_moves", 0))
	Game.clear_lesson()
	# Reflection-on-action FIRST (Schon): the player names what they noticed before seeing a score.
	_show_overlay("REFLECT\n\nBefore you see the score. What's sticking with you from that period?", reflection_options)

func _on_reflect(opt: Dictionary) -> void:
	GameState.log_reflection({
		"scenario": Game.current_scenario_id,
		"prompt": "what_stays_with_you",
		"choice": str(opt.get("_reflect", "")),
	})
	Telemetry.log_event({
		"event": "reflection", "scenario_id": str(Game.current_scenario_id),
		"prompt": "what_stays_with_you", "choice": str(opt.get("_reflect", "")),
	})
	_close_overlay()
	_show_results_card()

## REVIEW: the shared results card (grade, verdict, three parts with causes, rewards,
## pivotal moments, one next target) on the same overlay layer as the reflection step.
## B8: move the objective with `metric` to the front, flagged as the retry focus.
static func apply_retry_focus(objs: Array, metric: String) -> Array:
	var out: Array = []
	var focus := {}
	for o in objs:
		if focus.is_empty() and str(o.get("metric", "")) == metric:
			focus = (o as Dictionary).duplicate()
			focus["retry"] = true
		else:
			out.append(o)
	if not focus.is_empty():
		out.push_front(focus)
	return out

## B8: pay the retry-focus bonus if it was met, then carry the next target forward (the
## first missed objective, the same one the card names under "Next time").
func _settle_retry_focus(attention: float) -> Dictionary:
	var info := {}
	for o in _objectives:
		if bool(o.get("retry", false)):
			var met := _objective_met(o, attention)
			info = {"met": met, "metric": str(o.get("metric", ""))}
			if met:
				info.merge(GameState.add_teacher_xp(Tuning.RETRY_XP_BONUS, "retry_focus:%s" % info["metric"]))
			Telemetry.log_event({"event": "retry_focus", "scenario_id": str(Game.current_scenario_id),
				"metric": info["metric"], "met": met, "xp": Tuning.RETRY_XP_BONUS if met else 0})
	Game.retry_focus = {}
	for o in _objectives:
		if not _objective_met(o, attention):
			Game.retry_focus = {"scenario_id": str(Game.current_scenario_id), "metric": str(o.get("metric", ""))}
			break
	return info

func _note_run(attention: float, stars: int, level_up: bool) -> void:
	var moves: Array = Game.lesson.get("moves", [])
	if moves.is_empty() and Edition.on():          # tables only
		moves = Game.lesson.get("table_moves", [])
	GameState.record_leaderboard({
		"scenario_id": str(Game.current_scenario_id),
		"title": _scenario_title,
		"mode": "Classroom",
		"badge": _badge,
		"score": stars * 80 + int(round(attention)) + int(round(_composure)) + _engaged_count() * 10 - _disruptions * 12,
		"rank": str(_pending_card.get("rank", "")),
		"detail": "Objectives %d/%d  Attention %d%%  Engaged %d/%d" % [stars, _objectives.size(), int(attention), _engaged_count(), _npcs.size()],
		"level_up": level_up,
		"trace": Game.evidence_trace_from_moves(moves),
		"trace_steps": Game.evidence_trace_steps_from_moves(moves),
	})

func _show_results_card() -> void:
	input_locked = true
	# Own canvas layer: the card is taller than the room and must sit over the HUD bands.
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	_overlay = Control.new()
	_overlay.set_meta("card", true)          # FocusKeys keeps the keys on it
	_overlay.size = DESIGN
	cl.add_child(_overlay)
	_overlay.tree_exited.connect(cl.queue_free)
	UiText.keep_centered(_overlay)
	var data := _pending_card.duplicate()
	data["buttons"] = [
		{"label": "Pick another mission", "cb": _go_hub},
		{"label": "Replay this lesson", "cb": _restart_lesson},
		{"label": "Talk it through", "cb": _open_coach, "primary": true},
	]
	ResultsCard.build(_overlay, data)

## The goals by the names the bar at the top uses.
const GOAL_NAMES := {"attention_min": "attention", "disruptions_max": "disruptions", "composure_min": "composure",
	"engaged_min": "hearing their thinking", "waittime_min": "waiting after you ask", "connect_min": "what they care about"}

## Teaching-language next step for each objective metric.
const NEXT_FOR := {
	"attention_min": "Keep walking. Stand near whoever's drifting, and face the room when you talk.",
	"disruptions_max": "Try the small stuff first, a look or walking closer, before you stop the class.",
	"composure_min": "Correct quietly, one on one. Public blowups wear you down.",
	"engaged_min": "Get everyone explaining, including the ones who never call out. Try Elicit or Revoice.",
	"waittime_min": "After you ask, wait three seconds before your next move.",
	"connect_min": "Press Connect to find out what a student cares about, then Connect again to tie the lesson to it. Do that with three students.",
}

func _card_data(attention: float, stars: int, reward: Dictionary) -> Dictionary:
	var n := maxi(1, _objectives.size())
	var missed: Array = []
	for o in _objectives:
		if not _objective_met(o, attention):
			missed.append(o)
	var miss_names: Array = missed.map(func(o): return tr(ON_CARD.get(_objective_short_label(o), _objective_short_label(o))))
	var reached := _engaged_count()
	var back := int(round(_back_secs))
	var parts := [
		{"label": "Objectives", "frac": float(stars) / n, "value": "%d/%d" % [stars, _objectives.size()],
			"cause": tr("all cleared") if missed.is_empty() else tr("missed: ") + ", ".join(miss_names.slice(0, 3)) + ("" if miss_names.size() <= 3 else " +%d" % (miss_names.size() - 3))},
		{"label": "Attention", "frac": attention / 100.0, "value": "%d%%" % int(attention),
			"cause": ("%ds with your back to the room" % back) if back >= 10 else "they drifted while you were busy elsewhere" if attention < 60.0 else "some of them drifted now and then" if _disruptions > 3 or missed.any(func(o): return str(o.get("metric", "")) == "attention_min") else "you kept moving and kept facing them"},
		{"label": "Reach", "frac": float(reached) / maxi(1, _npcs.size()), "value": "%d/%d" % [reached, _npcs.size()],
			"cause": tr("their tables talked it out: {reached} of {total} students" if Edition.on() and _format == "group_work" else "you heard {reached} of {total} students explain their thinking").format({"reached": reached, "total": _npcs.size()})},
	]
	var score := stars * 80 + int(round(attention)) + int(round(_composure)) + reached * 10 - _disruptions * 12
	var best := _objectives.size() * 80 + 200 + _npcs.size() * 10
	var rank := ResultsCard.classroom_rank(float(maxi(0, score)) / maxi(1, best), stars, _objectives.size())
	var weak := ResultsCard.weakest(parts)
	var title := "%s  ·  period review" % _scenario_title
	if _attempt > 1:
		title += "  ·  replay #%d (they drift faster each time)" % _attempt
	var next := "Want more? Hear from every student and keep attention over 90%."
	if reached >= _npcs.size() and attention >= 90.0:
		next = "Want more? Get to everyone with fewer moves each."
	elif reached >= _npcs.size():
		next = "Want more? Keep attention over 90% to the end."
	if not missed.is_empty():
		_room_note = str(NEXT_FOR.get(str(missed[0].get("metric", "")), "Go again with this one in mind."))
		if Edition.on() and str(missed[0].get("metric", "")) == "disruptions_max":
			_room_note = "Flare-ups come from students left alone too long. Go to the one who is drifting before their bar turns red."
		next = tr(_room_note) + " " + tr("It goes first on your list next time (+%d XP).") % Tuning.RETRY_XP_BONUS
	return {
		"title": title,
		"rank": rank,
		"verdict": ResultsCard.verdict(rank, str(parts[weak]["label"])) if missed.is_empty() or not Edition.on() else tr("Not every goal was met. Start with this one: %s.") % tr(str(GOAL_NAMES.get(str(missed[0].get("metric", "")), miss_names[0]))),
		"parts": parts,
		"rewards": {"badge": _badge if bool(reward.get("badge_new", false)) else "",
			"caption": "First clear" if bool(reward.get("badge_new", false)) else "Mission badge",
			"level_up": bool(reward.get("level_up", false)),
			"level_after": int(reward.get("level_after", 0)), "items": reward.get("items_awarded", {}),
			"none": (tr("You already have the %s badge.") % tr(_badge.capitalize())) if not reward.is_empty() or GameState.has_badge(_badge)
				else (tr("Clear every objective to earn the %s badge.") % tr(_badge.capitalize()) if _badge != "" else "This mission has no badge.")},
		"moments": _classroom_moments(back),
		"next": next,
	}

## A4 for the classroom: first move that landed, first that missed, and the room itself.
func _classroom_moments(back: int) -> Array:
	var out: Array = []
	var moves: Array = Game.lesson.get("moves", [])
	var hit := -1
	var off := -1
	for i in range(moves.size()):
		if hit < 0 and bool(moves[i].get("targets", false)):
			hit = i
		if off < 0 and not bool(moves[i].get("targets", false)) and not CoachFeedback.good_wait(moves[i]):
			off = i
	if moves.is_empty() and int(Game.lesson.get("group_moves", 0)) > 0:
		out.append({"kind": "right", "text": "You sat down with the tables  ->  their thinking came out  ->  keep going round before they drift."})
	elif moves.is_empty():
		out.append({"kind": "wrong", "text": "No conferences  ->  you never heard anyone's thinking  ->  get at least one to explain."})
	var with: Dictionary = Game.lesson.get("talk_moves", {})
	if hit >= 0 and with.has(hit):
		out.append({"kind": "right", "text": tr("With %s, turn %d: %s  ->  it was what they needed  ->  they got further.") % [with[hit]["student"], with[hit]["turn"], tr(str(moves[hit]["tag"]).capitalize())]})
		hit = -1
	if off >= 0 and with.has(off):
		var early: bool = str(with[off]["fit"]) == "early"
		var because := "it was the same move again" if str(with[off]["note"]).begins_with("the same move again") else "right idea, too early" if early else "the pause was cut short" if str(moves[off]["tag"]) == "wait" and not bool(moves[off].get("wait_ok", false)) else "it wasn't what they needed yet"
		out.append({"kind": "early" if early else "wrong", "text": tr("With %s, turn %d: %s  ->  %s.") % [with[off]["student"], with[off]["turn"], tr(str(moves[off]["tag"]).capitalize()), tr(because)]})
		off = -1
	if hit >= 0:
		out.append({"kind": "right", "text": "Move %d  %s  ->  it was what they needed  ->  they got further." % [hit + 1, tr(str(moves[hit].get("tag", "")).capitalize())]})
	if off >= 0:
		var why := "you didn't give them three seconds first" if not bool(moves[off].get("wait_ok", false)) else "it wasn't what they needed yet"
		out.append({"kind": "early" if not bool(moves[off].get("wait_ok", false)) else "wrong",
			"text": "Move %d  %s  ->  didn't land  ->  %s." % [off + 1, tr(str(moves[off].get("tag", "")).capitalize()), tr(why)]})
	if back >= 10:
		out.append({"kind": "early", "text": "%ds facing the board  ->  they drifted twice as fast  ->  look back as you write." % back})
	elif _disruptions > 20:
		out.append({"kind": "wrong", "text": "More than 20 flare-ups  ->  the room was left on its own for too long  ->  walk past the drifting ones first."})
	elif _disruptions > 0:
		out.append({"kind": "wrong", "text": (tr("%d flare-up  ->  someone who'd drifted blew up  ->  get there before the bar goes red.") if _disruptions == 1 else tr("%d flare-ups  ->  someone who'd drifted blew up  ->  get there before the bar goes red.")) % _disruptions})
	return out

func _reflection_options(attention: float) -> Array:
	var opts: Array = []
	for o in _objectives:
		if _objective_met(o, attention):
			continue
		match str(o.get("metric", "")):
			"engaged_min":
				opts.append({"label": "Whose thinking I didn't hear", "_reflect": "unreached"})
			"attention_min":
				opts.append({"label": "When the room drifted", "_reflect": "attention"})
			"waittime_min":
				opts.append({"label": "Where I didn't wait long enough", "_reflect": "wait_time"})
			"connect_min":
				opts.append({"label": "A kid's interest I could have used", "_reflect": "asset"})
			"disruptions_max":
				opts.append({"label": "A disruption I'd handle smaller", "_reflect": "disruption"})
			"composure_min":
				opts.append({"label": "A moment I'd see differently now", "_reflect": "reframe"})
	if opts.is_empty():
		opts = [
			{"label": "A move that worked", "_reflect": "worked"},
			{"label": "A kid's interest I used", "_reflect": "asset"},
			{"label": "Something to push for next time", "_reflect": "stretch"},
		]
	for more in [{"label": "A moment I'd replay", "_reflect": "replay_moment"}, {"label": "Something to push for next time", "_reflect": "stretch"}]:
		if opts.size() < 3:
			opts.append(more)
	if Edition.on():                          # "replay" is a button elsewhere; here it is only a thought
		for o in opts:
			if o["_reflect"] == "replay_moment":
				o["label"] = "A moment I'd handle differently"
	return opts.slice(0, 3)

## B6: students whose thinking was heard (see Game.note_voiced), not merely visited.
func _engaged_count() -> int:
	return Game.voiced_count()

func _waittime_count() -> int:
	var c := 0
	for m in Game.lesson.get("moves", []):
		if m.get("wait_ok", false):
			c += 1
	return c

func _connect_count() -> int:
	var c := 0
	for m in Game.lesson.get("moves", []):
		if str(m.get("tag", "")) == "connect":
			c += 1
	return c

func _objective_met(o: Dictionary, attention: float) -> bool:
	var metric := str(o.get("metric", ""))
	var target := float(o.get("target", 0))
	match metric:
		"attention_min":
			return attention >= target
		"disruptions_max":
			return _disruptions <= int(target)
		"composure_min":
			return _composure >= target
		"engaged_min":
			return _engaged_count() >= int(target)
		"waittime_min":
			return _waittime_count() >= int(target)
		"connect_min":
			return _connect_count() >= int(target)
	return false

## A2: the teaching skill behind each objective metric.
const OBJ_SKILL := {
	"attention_min": "Watching the room",
	"disruptions_max": "Small fixes first",
	"composure_min": "Composure",
	"engaged_min": "Hearing everyone",
	"waittime_min": "Wait time",
	"connect_min": "What they already know",
}

func _objectives_status(attention: float) -> String:
	if _objectives.is_empty():
		return ""
	var lines := [_bb(tr("Objectives  %d/%d") % [_objectives_met_count(attention), _objectives.size()])]
	var rows: Array = []
	for o in _objectives:
		var metric := str(o.get("metric", ""))
		var target := int(o.get("target", 0))
		var current := 0
		match metric:
			"attention_min":
				current = int(attention)
			"disruptions_max":
				current = _disruptions
			"composure_min":
				current = mini(100, int(_composure))      # an upgrade holds more than the bar shows
			"engaged_min":
				current = _engaged_count()
			"waittime_min":
				current = _waittime_count()
			"connect_min":
				current = _connect_count()
		var ok := _objective_met(o, attention)
		# A2: each objective names the teaching skill it practises, then the rule and count.
		var focus_tag := ("[color=#f2c14e]%s[/color]" % _bb(tr("RETRY FOCUS  "))) if bool(o.get("retry", false)) else ""
		var goal := tr(str(o.get("label", metric)))
		if metric == "waittime_min":          # any move counts once you have paused, and "Wait" is also a button
			goal = tr("Pause 3 seconds before you speak (%d times)") % target
		elif metric == "engaged_min":
			goal = tr("Get %d students to show their thinking") % target
			if Edition.on():                  # what counts
				goal += "\n" + tr("(Probe or Redistribute at their table)" if _format == "group_work" else "(an Elicit or Revoice that lands)")
		if metric in ["engaged_min", "waittime_min", "connect_min"]:
			current = mini(current, target)
		rows.append("[cell]%s [/cell][cell]%s%s  %s\n[color=#b9b7a8]%s[/color][/cell]" % [
			"[color=#7fd08a]●[/color]" if ok else "[color=#b9b7a8]○[/color]", focus_tag,
			_bb(tr(str(OBJ_SKILL.get(metric, "Practice")))), ("%d%%" % current if metric in ["attention_min", "composure_min"] else str(current) if metric == "disruptions_max" else "%d/%d" % [current, target]), _bb(goal)])
	return "\n".join(lines) + "\n[table=2]" + "".join(rows) + "[/table]"

## Literal text inside the objectives BBCode ("[OK]", a "[" in a label) must not parse as tags.
static func _bb(t: String) -> String:
	return t.replace("[", "[lb]")

func _objectives_met_count(attention: float) -> int:
	var n := 0
	for o in _objectives:
		if _objective_met(o, attention):
			n += 1
	return n

## The record keeps the short names; the card says two of them in plain words.
const ON_CARD := {"on-task": "attention", "asset connect": "Connect with enough students", "wait-time": "waiting after you ask"}

func _objective_short_label(o: Dictionary) -> String:
	match str(o.get("metric", "")):
		"attention_min":
			return "on-task"
		"disruptions_max":
			return "disruptions"
		"composure_min":
			return "composure"
		"engaged_min":
			return "voices heard"
		"waittime_min":
			return "wait-time"
		"connect_min":
			return "asset connect"
	return str(o.get("id", "objective"))

func _show_overlay(text: String, options: Array) -> void:
	input_locked = true
	_set_objectives_open(false, false)   # a modal never sits under the open objectives panel
	if _objective_toggle != null:
		_objective_toggle.hide()         # nor under its button
	if _done_btn != null:
		_done_btn.hide()
	if _leave_btn != null:
		_leave_btn.hide()
	_overlay = Control.new()
	_overlay.set_meta("card", true)          # FocusKeys keeps the keys on it
	_overlay.position = -ROOM_ORIGIN - _cam
	_overlay.size = DESIGN
	_overlay.z_index = 100
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.size = get_viewport_rect().size.max(DESIGN)      # a wide phone shows more than the page
	dim.position = (DESIGN - dim.size) * 0.5
	dim.color = Color(0, 0, 0, 0.6)
	_overlay.add_child(dim)

	var btns: Array = options
	if btns.is_empty():
		btns = [{"label": "Continue", "_action": "hub"}]
	# Size the panel to its text: a one-line interrupt gets a compact card, a long
	# debrief gets the full height. Buttons stay bottom-anchored below the text.
	var pw := 660.0
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiText.style(lbl, UiText.BODY, Color(0.97, 0.96, 0.9))
	lbl.size = Vector2(pw - 44, 10)
	_overlay.add_child(lbl)
	var text_h := float(lbl.get_line_count()) * float(lbl.get_line_height()) + 4.0
	var buttons_h := float(btns.size()) * 66.0
	var max_h := DESIGN.y - 40.0
	var ph := clampf(18.0 + text_h + 24.0 + buttons_h + 8.0, 180.0, max_h)
	var px := (_overlay.size.x - pw) / 2.0
	var py := (_overlay.size.y - ph) / 2.0
	var panel := Panel.new()   # themed: rounded, bordered, drop shadow
	panel.position = Vector2(px, py)
	panel.size = Vector2(pw, ph)
	_overlay.add_child(panel)
	_overlay.move_child(lbl, -1)
	if btns[0].has("_reflect"):      # Coach Vee leans over the page and asks
		panel.add_theme_stylebox_override("panel", UiKit.paper())
		lbl.add_theme_color_override("font_color", Color("2a2030"))
		var vee := TextureRect.new()
		vee.texture = Art.tex("res://assets/portraits/coach_vee_thinking.png")
		vee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vee.position = Vector2(px + pw - 172, py - 134)
		vee.size = Vector2(128, 136)
		vee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Crisp.on(vee)
		_overlay.add_child(vee)
		_overlay.move_child(vee, panel.get_index())
	var by := py + ph - buttons_h - 8.0
	lbl.position = Vector2(px + 22, py + 18)
	lbl.size = Vector2(pw - 44, by - py - 30)
	lbl.clip_text = true
	Juice.pop_in(panel)

	var choices: Array = []                  # 1 to 9 choose, as on every other row of moves
	_overlay.set_meta("choices", choices)
	for i in range(btns.size()):
		var opt: Dictionary = btns[i]
		var b := Button.new()
		b.text = str(opt.get("label", "OK"))
		if btns.size() > 1:
			choices.append(b)
			var badge := InputFeel.add_hotkey_badge(b, i, UiText.fs(12), Vector2(12, 6))
			if badge != null:
				badge.add_theme_color_override("font_color", Color("f5cf6b"))      # these buttons are dark
		b.position = Vector2(px + 22, by + i * 66.0)
		b.size = Vector2(pw - 44, 62)
		b.add_theme_font_size_override("font_size", UiText.fs(14))
		if opt.has("_reflect"):
			b.pressed.connect(_on_reflect.bind(opt))
		elif opt.has("_action"):
			var act := str(opt["_action"])
			if act == "end":
				_close_overlay()
				_end_lesson(true)
			elif act == "hub":
				b.pressed.connect(_go_hub)
			elif act == "close":
				b.pressed.connect(_close_overlay)
			elif act == "coach":
				b.pressed.connect(_open_coach)
			else:
				b.pressed.connect(_restart_lesson)
		else:
			b.pressed.connect(_resolve_interrupt.bind(opt))
		_overlay.add_child(b)
		if i == 0:
			b.grab_focus()

func _close_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	input_locked = false
	if _objective_toggle != null:
		_objective_toggle.visible = not _lesson_over
	if _leave_btn != null:
		_leave_btn.visible = not _lesson_over

func _open_coach() -> void:
	_close_overlay()
	CoachCard.open(self, _last_moves, str(Game.current_scenario_id), _restart_lesson, _go_hub, _last_group_moves, _room_note if Edition.on() else "")

func _restart_lesson() -> void:
	Game.clear_lesson()   # fresh period
	SceneRouter.change_scene("res://scenes/overworld/Overworld.tscn")

func _go_hub() -> void:
	Game.clear_lesson()
	if _lesson_over:
		Narrative.go_hub_with_outro(_scenario_cfg, _lesson_won)
	else:
		SceneRouter.change_scene("res://scenes/ui/Hub.tscn")

## Tap or click a floor tile to walk there; tap a student to walk up and talk to them.
## Uses the room's own transform, so it stays correct when the room is centred.
func _unhandled_input(event: InputEvent) -> void:
	if input_locked or _lesson_over or _player == null:
		return
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * (event as InputEventFromWindow).position
	var tile := Vector2i(floori(local.x / TILE), floori(local.y / TILE))
	if tile.x < 0 or tile.y < 0 or tile.x >= COLS or tile.y >= ROWS:
		return
	var from: Vector2i = _player.current_tile()
	wanted = Vector2i(-1, -1)
	if Edition.on() and _figure_at(local).x >= 0:
		tile = _figure_at(local)
	if not npc_at(tile).is_empty():
		# Walk to the nearest free side of the student, then face them and talk.
		var best: Array = []
		var least := 0
		var face := Vector2i.ZERO
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var stand: Vector2i = tile + d
			var p := InputFeel.grid_path(from, stand, is_walkable)
			var far := p.size() + (2 if Edition.on() and d == Vector2i(0, 1) else 0)      # from in front you would hide them
			if not p.is_empty() and (best.is_empty() or far < least):
				best = p
				least = far
				face = -d
		if Edition.on():
			wanted = tile
			if best.is_empty():          # every side is blocked: over the desk or past a corner will do
				for d in [Vector2i(0, 2), Vector2i(0, -2), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)]:
					var p := InputFeel.grid_path(from, tile + d, is_walkable)
					if not p.is_empty() and (best.is_empty() or p.size() < best.size()):
						best = p
						face = Vector2i(0, -signi(d.y))
		if not best.is_empty():
			_player.walk_path(best, face, true)
			get_viewport().set_input_as_handled()
		return
	var path := InputFeel.grid_path(from, tile, is_walkable)
	if not path.is_empty():
		_player.walk_path(path)
		get_viewport().set_input_as_handled()

## The student you pointed at. A figure is taller than its tile and the desk stands in front of it, so the
## picture decides, not the floor under it. The walk ends with this one, whoever sits nearer.
var wanted := Vector2i(-1, -1)
func _figure_at(at: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var least := 9999.0
	for t in _npcs:
		var feet := Vector2(t) * TILE
		if Rect2(feet + Vector2(-6, -26), Vector2(44, 64)).has_point(at) and at.distance_to(feet + Vector2(16, 6)) < least:
			least = at.distance_to(feet + Vector2(16, 6))
			best = t
	return best

## Esc / Backspace asks before leaving: one stray key press should not end a lesson.
## While the leave prompt is open, Esc again means "stay".
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _overlay != null and is_instance_valid(_overlay) and _overlay.has_meta("choices") and InputFeel.press_hotkey(_overlay.get_meta("choices"), event):
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_O and not input_locked and not _lesson_over:
		_toggle_objectives_by_player()
		get_viewport().set_input_as_handled()
		return
	if event.keycode != KEY_ESCAPE and event.keycode != KEY_BACKSPACE:
		return
	if _overlay != null and is_instance_valid(_overlay) and _overlay.has_meta("leave_prompt"):
		_close_overlay()
		get_viewport().set_input_as_handled()
		return
	if input_locked or _lesson_over:
		return
	_confirm_leave()
	get_viewport().set_input_as_handled()

func _confirm_leave() -> void:
	var ways := [{"label": "Stay in the lesson", "_action": "close"}, {"label": "Back to the mission hub", "_action": "hub"}]
	if _done_btn != null and _done_btn.visible:
		ways.insert(1, {"label": "End the lesson and see how it went", "_action": "end"})
	_show_overlay("Leave this lesson?
The period ends now and this try won't count.", ways)
	if _overlay != null:
		_overlay.set_meta("leave_prompt", true)

# --- queries used by Player --------------------------------------------------

func is_walkable(tile: Vector2i) -> bool:
	if tile.x < 0 or tile.y < 0 or tile.x >= COLS or tile.y >= ROWS:
		return false
	if _walls.has(tile):
		return false
	if _npcs.has(tile):
		return false
	return true

func npc_at(tile: Vector2i) -> Dictionary:
	return _npcs.get(tile, {})

## Who Z would talk to from here: the one you face, or else the nearest one beside you, also over the
## front of their desk. Vector2i(-1, -1) when nobody is near, or when you face the board or a shelf.
func in_reach(from: Vector2i, facing: Vector2i) -> Vector2i:
	if _npcs.has(from + facing):
		return from + facing
	if not Edition.on():                 # the present edition keeps its rule: only the one you face
		return Vector2i(-1, -1)
	if _walls.has(from + facing) and Examine.line_for(from + facing, _seats, _walls, _room_style()) != "":
		return Vector2i(-1, -1)
	var best := Vector2i(-1, -1)
	var least := 99.0
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -2), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var cost := Vector2(d).length() - 0.6 * Vector2(d).dot(Vector2(facing))
		if _npcs.has(from + d) and cost < least:
			least = cost
			best = from + d
	return best

## A small "Z" beside the student you would talk to, so nobody has to guess the distance.
var _reach_tag: Label = null
func _show_reach() -> void:
	if InputFeel.is_touch() or _player == null:
		return
	if _reach_tag == null:
		_reach_tag = Label.new()
		_reach_tag.text = "Z"
		_reach_tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_reach_tag.size = Vector2(18, 18)
		_reach_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_reach_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_reach_tag.z_index = 10
		_reach_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reach_tag.add_theme_font_size_override("font_size", 12)
		_reach_tag.add_theme_color_override("font_color", Color("221a2c"))
		var key := StyleBoxFlat.new()
		key.bg_color = Color("ffd34e")
		key.border_color = Color("221a2c")
		key.set_border_width_all(2)
		key.content_margin_top = 0
		key.content_margin_bottom = 0
		_reach_tag.add_theme_stylebox_override("normal", key)
		add_child(_reach_tag)
	var at := in_reach(_player.current_tile(), _player.facing)
	_reach_tag.visible = at.x >= 0 and not _lesson_over and not input_locked
	if at.x >= 0:
		_reach_tag.position = Vector2(at) * TILE + Vector2(-28, 0)
		_reach_tag.size = Vector2(18, 18)

## Z on something that is not a student: a short look at the room. Flavour only.
func examine(tile: Vector2i) -> void:
	var line := Examine.line_for(tile, _seats, _walls, _room_style())
	if line == "":
		return
	Sfx.play("look", -6.0)
	Examine.show(self, tile, tr(line))

func start_encounter(npc: Dictionary) -> void:
	if npc.is_empty() or _lesson_over:       # a walk cut short by the bell must not open a talk after it
		return
	if _format == "group_work" and Edition.on() and str(npc.get("persona_id", "")) in Game.lesson.get("tables_done", []):
		var rest: bool = _npcs.values().any(func(o): return not str(o["persona_id"]) in Game.lesson["tables_done"])
		Examine.show(self, _npcs.find_key(npc), tr("This table has got it. Go and see the other one." if rest else "Every table has got it. Keep them settled until the end."))
		return
	_save_lesson_state()   # so the period/composure/off-task continue after the encounter
	# Group work is monitored at the POD level (a distinct mechanic), not 1:1.
	if _format == "group_work":
		var pod := _build_pod(npc)
		SceneRouter.change_scene("res://scenes/encounter/GroupCheckIn.tscn", {
			"members": pod,
			"shared_concept": _scenario_title,
			"collective_status": _group_collective_status(pod),
			"collective_reasoning": _group_collective_reasoning(pod),
			"scenario_context": _group_scenario_context(pod),
		})
		return
	SceneRouter.change_scene("res://scenes/encounter/Encounter.tscn", {
		"persona_id": npc.get("persona_id", ""),
		"display_name": npc.get("display_name", "Student"),
	})

## The tapped student + the two nearest tablemates = the pod for a group check-in.
func _build_pod(npc: Dictionary) -> Array:
	var tapped_pid := str(npc.get("persona_id", ""))
	var entries: Array = []
	var tapped_tile := Vector2i.ZERO
	for t in _npcs.keys():
		var e: Dictionary = _npcs[t]
		entries.append({"tile": t, "pid": e.get("persona_id", ""), "name": e.get("display_name", "Student")})
		if str(e.get("persona_id", "")) == tapped_pid:
			tapped_tile = t
	entries.sort_custom(func(a, b): return tapped_tile.distance_squared_to(a["tile"]) < tapped_tile.distance_squared_to(b["tile"]))
	var pod: Array = []
	for e in entries.slice(0, 4 if Edition.on() else 3):      # a table has four seats
		pod.append({"persona_id": e["pid"], "name": e["name"], "talkativeness": _persona_talk(str(e["pid"])),
			"role_id": Cast.role_id(_scenario_cfg, str(e["pid"]))})
	return pod

func _group_collective_status(pod: Array) -> String:
	var format_label := str(_scenario_cfg.get("format", "group_work"))
	if format_label == "group_work":
		return "shared_misconception_or_uneven_participation"
	return "student_thinking_sample"

func _group_collective_reasoning(pod: Array) -> String:
	if str(_scenario_cfg.get("collective_reasoning", "")) != "":
		return str(_scenario_cfg.get("collective_reasoning", ""))
	for member in pod:
		var po := Cast.lines(_scenario_cfg, str(member.get("persona_id", "")))
		if str(po.get("opening_line", "")) != "":
			return str(po.get("opening_line", ""))
	if str(_scenario_cfg.get("title", "")) != "":
		return "This pod is working on %s. Nobody has asked how they're thinking yet." % str(_scenario_cfg.get("title", "the task"))
	return "The pod is still figuring it out."

func _group_scenario_context(pod: Array) -> Dictionary:
	var objective_labels: Array = []
	for o in _scenario_cfg.get("objectives", []):
		if typeof(o) == TYPE_DICTIONARY and str(o.get("label", "")) != "":
			objective_labels.append(str(o.get("label", "")))
	var pod_targets: Array = []
	for member in pod:
		var pid := str(member.get("persona_id", ""))
		var po := Cast.persona(_scenario_cfg, pid) if Cast.active(_scenario_cfg) else Cast.lines(_scenario_cfg, pid)
		pod_targets.append({
			"persona_id": pid,
			"role_id": Cast.role_id(_scenario_cfg, pid),
			"name": str(member.get("name", "Student")),
			"target_label": str(po.get("target_label", "")),
			"opening_line": str(po.get("opening_line", "")),
			"win_moves": po.get("win_moves", []),
		})
	return {
		"id": str(_scenario_cfg.get("id", Game.current_scenario_id)),
		"title": str(_scenario_cfg.get("title", _scenario_title)),
		"format": str(_scenario_cfg.get("format", _format)),
		"arrangement": str(_scenario_cfg.get("arrangement", "")),
		"badge": str(_scenario_cfg.get("badge", "")),
		"objectives": objective_labels,
		"collective_reasoning": str(_scenario_cfg.get("collective_reasoning", "")),
		"pod_targets": pod_targets,
	}

func _persona_talk(pid: String) -> float:
	return float(Cast.persona(_scenario_cfg, pid).get("traits", {}).get("talkativeness", 0.5))

func _save_lesson_state() -> void:
	if not Game.lesson.get("active", false):
		return
	Game.lesson["period_left"] = _period_left
	Game.lesson["composure"] = _composure
	Game.lesson["disruptions"] = _disruptions
	if Edition.on():
		Game.lesson["goals_shut"] = _objectives_shut
		Game.lesson["teacher_at"] = _player.current_tile()    # after a talk you still stand beside them
	var ot: Dictionary = {}
	for st in _npcs.keys():
		ot[_npcs[st]["persona_id"]] = _npcs[st].get("offtask", 0.0)
	Game.lesson["offtask"] = ot
