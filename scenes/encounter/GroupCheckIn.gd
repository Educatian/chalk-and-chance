extends Control
const NetGuard = preload("res://scripts/NetGuard.gd")
const Tuning = preload("res://scripts/Tuning.gd")
const Edition = preload("res://scripts/Edition.gd")
const TableTalk = preload("res://scripts/TableTalk.gd")
const RoomClock = preload("res://scenes/new_edition/RoomClock.gd")
const UiText = preload("res://scripts/UiText.gd")
const ModeReview = preload("res://scripts/ModeReview.gd")
const GroupCheckInUi = preload("res://scenes/encounter/GroupCheckInUi.gd")
const ReactionCue = preload("res://scenes/encounter/ReactionCue.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const WholeLines = preload("res://scripts/WholeLines.gd")
## Group check-in: a DISTINCT mechanic from the 1:1 encounter. You sample a pod, reveal
## its hidden collective state (observe/probe), press the group's shared reasoning, and
## rebalance who participates (redistribute) - breadth + group dynamics, then move on.
## Backend: POST /group_turn (collective LLM utterance + monitoring judge).

var members: Array = []          # [{persona_id,name,talkativeness}]
var shared_concept := "comparing fractions"
var collective_status := "shared_misconception"
var collective_reasoning := "the group thinks 1/8 is bigger than 1/4 because 8 > 4"
var scenario_context: Dictionary = {}
var target_badge := ""

var understanding := 0.2
var participation := 0.3
var revealed := false
var _busy := false
var _done := false
var _pending_move_tag := ""

var _http: HTTPRequest
var _layer: Control
var _u_bar: ColorRect
var _p_bar: ColorRect
var _status_lbl: Label
var _title: Label
var _dialogue: Label
var _coach: Label
var _member_box: HBoxContainer
var _reaction_cue: Control
var _buttons: Array = []
var _piece: Control = null         # the talking piece (hands on), or null
var _knew := false
var _felt := [0.0, 0.0]            # the two bars before this move, so the table can answer it
var _move_history: Array = []
var passed_to := -1                # who was handed the talking piece, or -1
var _last_good := ""               # new edition: the move that just worked does nothing twice in a row

func setup(data: Dictionary) -> void:
	if data.has("members") and not (data["members"] as Array).is_empty():
		members = data["members"]
	shared_concept = str(data.get("shared_concept", shared_concept))
	collective_status = str(data.get("collective_status", collective_status))
	collective_reasoning = str(data.get("collective_reasoning", collective_reasoning))
	scenario_context = data.get("scenario_context", {})
	target_badge = str(data.get("badge", scenario_context.get("badge", target_badge)))
	_apply_adaptive_difficulty()
	_recall_table()
	if is_inside_tree() and _member_box != null:
		if _title != null:
			_title.text = GroupCheckInUi.title_text(shared_concept)
		_populate_members()
		_refresh()

## New edition: a table you come back to in the same lesson is where you left it.
func _recall_table() -> void:
	var kept: Dictionary = Game.lesson.get("tables", {})
	if not Edition.on() or members.is_empty() or not members.any(func(m): return kept.has(str(m.get("persona_id", "")))):
		return
	var sum := [0.0, 0.0]
	revealed = true
	for m in members:
		var k: Array = kept.get(str(m.get("persona_id", "")), [understanding, participation, false])
		sum[0] += float(k[0])
		sum[1] += float(k[1])
		revealed = revealed and bool(k[2])
	understanding = sum[0] / members.size()
	participation = sum[1] / members.size()

func _keep_table() -> void:
	if not Edition.on() or not Game.lesson.get("active", false):
		return
	var kept: Dictionary = Game.lesson.get("tables", {})
	for m in members:
		var id := str(m.get("persona_id", ""))
		if _done:
			kept.erase(id)
		else:
			kept[id] = [understanding, participation, revealed]
	Game.lesson["tables"] = kept

func _ready() -> void:
	if members.is_empty():
		members = [{"persona_id": "talia_dominator", "name": "Talia", "talkativeness": 0.9},
			{"persona_id": "sam_withdrawn", "name": "Sam", "talkativeness": 0.2},
			{"persona_id": "noah_g5_fractions", "name": "Noah", "talkativeness": 0.4}]
	_http = HTTPRequest.new()
	_http.timeout = 16.0
	add_child(_http)
	_http.request_completed.connect(_on_reply)
	_build_ui()
	_apply_adaptive_difficulty()
	_refresh()
	if Edition.on():
		add_child(RoomClock.new().over(_layer, Vector2(840, 8), func(): return members.map(func(m): return str(m.get("persona_id", ""))), _leave, func(): return _busy or _done))
	_set_dialogue("You crouch by the table. They're mid-task. Watch first, then ask how they're thinking.")
	_set_coach("Coach Vee: Observe or Probe to see their thinking. Press once the mistake is out. Redistribute if one kid won't stop talking.")

func _apply_adaptive_difficulty() -> void:
	var d := Game.adaptive_difficulty(["group_monitoring", "formative_check", "status_treatment"])
	var level := str(d.get("level", "standard"))
	if level == "scaffold":
		understanding = clampf(maxf(understanding, 0.26), 0.0, 1.0)
		participation = clampf(maxf(participation, 0.38), 0.0, 1.0)
	elif level == "challenge":
		understanding = clampf(minf(understanding, 0.16), 0.0, 1.0)
		participation = clampf(minf(participation, 0.24), 0.0, 1.0)

func _build_ui() -> void:
	var refs := GroupCheckInUi.build(self, shared_concept, members, understanding, participation, revealed, Callable(self, "_on_move"))
	_layer = refs["layer"]
	_member_box = refs["member_box"]
	_title = refs["title"]
	_status_lbl = refs["status_lbl"]
	_reaction_cue = refs["reaction_cue"]
	if Edition.on() and _reaction_cue != null:
		_reaction_cue.visible = false       # the line under the bars says it
	_u_bar = refs["u_bar"]
	_p_bar = refs["p_bar"]
	_dialogue = refs["dialogue"]
	_coach = refs["coach"]
	_buttons = refs["buttons"]
	_piece = refs["piece"]
	UiText.keep_centered(_layer)
	if not _buttons.is_empty():
		(_buttons[0] as Button).grab_focus.call_deferred()

func _populate_members() -> void:
	if _member_box == null:
		return
	GroupCheckInUi.populate_members(_member_box, members)

func _on_move(tag: String) -> void:
	if _busy or _done:
		return
	if tag == "move_on":
		_leave()
		return
	_felt = [understanding, participation]
	_knew = revealed
	if _piece != null and tag != "redistribute":
		_piece.recall()
	_busy = true
	_pending_move_tag = tag
	if LLMClient.use_stub:
		_busy = false
		_pending_move_tag = ""
		_local_fallback(tag)
		return
	var payload := {
		"members": members,
		"shared_concept": shared_concept,
		"collective_status": collective_status,
		"collective_reasoning": collective_reasoning,
		"scenario_context": scenario_context,
		"group_state": {"understanding": understanding, "participation_balance": participation, "revealed": revealed},
		"teacher_move": {"menu_tag": tag},
		"model_profile": "openrouter_gemini",
		"locale": LLMClient.locale(),
	}
	var ep := LLMClient.endpoint.replace("/turn", "/group_turn")
	var err := ERR_UNAVAILABLE if not NetGuard.allowed(ep) else _http.request(ep, LLMClient.request_headers(),
		HTTPClient.METHOD_POST, JSON.stringify(LLMClient.stamp_ids(payload)))
	if err != OK:
		_busy = false
		_pending_move_tag = ""
		_local_fallback(tag)

func _on_reply(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	var requested_tag := _pending_move_tag
	_pending_move_tag = ""
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_local_fallback(requested_tag if requested_tag != "" else "observe")
		return
	var resp = JSON.parse_string(body.get_string_from_utf8())
	if typeof(resp) != TYPE_DICTIONARY:
		_local_fallback(requested_tag if requested_tag != "" else "observe")
		return
	var j: Dictionary = resp.get("judge", {})
	if _spent(str(j.get("move_tag", requested_tag))):
		j.merge({"understanding_delta": 0.0, "participation_delta": 0.0, "targets": false}, true)
		resp["coach_tip"] = "The same move again did nothing new. Try another one."
	elif bool(j.get("targets", false)):
		_last_good = str(j.get("move_tag", requested_tag))
	_apply(j)
	var u: Dictionary = resp.get("group_utterance", {})
	_set_dialogue("%s (group): \"%s\"" % [str(u.get("speaker", "Group")), tr(str(u.get("text", "...")))])
	_speak_group_line(str(u.get("speaker", "Group")), str(u.get("text", "")), str(u.get("emotion_shown", "thinking")))
	# telemetry/ECD: log the monitoring move under its group construct
	var tag: String = str(j.get("move_tag", requested_tag))
	var next_hint := _group_button_hint(tag, bool(j.get("targets", false)))
	_set_coach("Coach Vee: %s %s" % [str(resp.get("coach_tip", "")), next_hint])
	_move_history.append({"turn": _move_history.size() + 1, "tag": tag, "targets": bool(j.get("targets", false)), "construct": str(j.get("construct", "")),
		"reaction": str(u.get("text", "")), "meter": "Understanding %d%% | Participation %d%%" % [int(round(understanding * 100.0)), int(round(participation * 100.0))]})
	Telemetry.log_event({"event": "group_turn", "scenario_id": _scenario_id(), "persona_ids": _pod("persona_id"), "role_ids": _pod("role_id"),
		"move": tag, "construct_id": str(j.get("construct", "")),
		"targets": bool(j.get("targets", false)), "understanding": understanding, "participation": participation,
		"student_text": str(u.get("text", "")), "speaker": str(u.get("speaker", "Group")),
		"emotion_shown": str(u.get("emotion_shown", ""))})
	if "current_scenario_id" in Game:
		Competency.observe_group(tag, bool(j.get("targets", false)))
	if bool(j.get("targets", false)) and tag in Tuning.GROUP_VOICE_TAGS:
		_note_pod_voiced()
	_land(tag)
	_refresh()
	_check_win()

## The table answers with what the screen just gained: a bar that rose, or a table you can now read,
## lands; no change is only a tap.
func _land(tag: String) -> void:
	if Game.lesson.get("active", false):      # so the debrief knows the tables were worked with
		Game.lesson["group_moves"] = int(Game.lesson.get("group_moves", 0)) + 1
	if Edition.on() and Game.lesson.get("active", false):      # for the talk with Coach Vee afterwards
		var all: Array = Game.lesson.get("table_moves", [])
		all.append({"turn": all.size() + 1, "tag": tag, "targets": bool(_move_history[-1]["targets"])})
		Game.lesson["table_moves"] = all
	var row = _member_box.get_meta("row", null)
	if row == null or not is_instance_valid(row):
		return
	var rose: bool = understanding > _felt[0] or participation > _felt[1] or revealed != _knew
	row.hit("right" if rose else "neutral")
	for i in members.size():
		row.react(i, "thinking" if rose or tag in ["observe", "probe"] else "neutral")

func _spent(tag: String) -> bool:
	return Edition.on() and tag != "" and tag == _last_good

func _apply(j: Dictionary) -> void:
	understanding = clampf(understanding + float(j.get("understanding_delta", 0.0)), 0.0, 1.0)
	participation = clampf(participation + float(j.get("participation_delta", 0.0)), 0.0, 1.0)
	if bool(j.get("reveal", false)):
		revealed = true

func _local_fallback(tag: String) -> void:
	# offline: apply deterministic group effects so the mode still plays
	var productive := tag == "observe" or tag == "probe" or tag == "redistribute" or (tag == "press" and revealed)
	var spent := _spent(tag)
	var was_out := revealed
	if spent:
		productive = false
	elif productive:
		_last_good = tag
	match "" if spent else tag:
		"observe": revealed = true
		"probe": revealed = true; understanding = clampf(understanding + 0.03, 0, 1)
		"press": if revealed: understanding = clampf(understanding + 0.12, 0, 1)
		"redistribute": participation = clampf(participation + 0.2, 0, 1); understanding = clampf(understanding + 0.02, 0, 1)
	var said: Dictionary = TableTalk.reply(_scenario_id(), members, "again" if spent else tag, was_out, understanding, passed_to) if Edition.on() else {}
	var line := str(said.get("text", "(group keeps working)"))
	if said.is_empty():
		_set_dialogue(line)
	else:
		_set_dialogue("%s (group): \"%s\"" % [said["speaker"], line])
		_speak_group_line(said["speaker"], line)
	_set_coach("Coach Vee: %s" % ("The same move again did nothing new. Try another one." if spent and not Edition.on() else (tr("The same move again did nothing new.") + " " if spent else "") + tr(_group_button_hint(tag, productive))))
	_move_history.append({"turn": _move_history.size() + 1, "tag": tag, "targets": productive, "construct": Competency.GROUP_TAG_SKILL.get(tag, ""),
		"reaction": line, "meter": "Understanding %d%% | Participation %d%%" % [int(round(understanding * 100.0)), int(round(participation * 100.0))]})
	Telemetry.log_event({"event": "group_turn", "scenario_id": _scenario_id(), "persona_ids": _pod("persona_id"), "role_ids": _pod("role_id"),
		"move": tag, "construct_id": Competency.GROUP_TAG_SKILL.get(tag, ""),
		"targets": productive, "understanding": understanding, "participation": participation, "offline": true,
		"student_text": line})
	Competency.observe_group(tag, productive)
	if productive and tag in Tuning.GROUP_VOICE_TAGS:
		_note_pod_voiced()
	passed_to = -1
	_land(tag)
	_refresh()
	_check_win()

## B6: a productive Probe/Redistribute heard this pod's thinking.
func _note_pod_voiced() -> void:
	for m in members:
		Game.note_voiced(str((m as Dictionary).get("persona_id", "")))

## New edition: one hint, and never the move that just worked, because twice in a row does nothing.
func _next_move() -> String:
	if understanding >= 0.7 and participation >= 0.6:
		return ""
	if not revealed:
		return "Next: Observe or Probe before you Press."
	if participation < 0.6 and _last_good != "redistribute":
		return "Next: Redistribute so someone else talks."
	if understanding < 0.7 and _last_good != "press":
		return "Next: Press on the mistake."
	return "Next: Probe once more, then Press." if understanding < 0.7 else "Next: Probe once more, then Redistribute."

func _group_button_hint(tag: String, productive: bool) -> String:
	if Edition.on():
		return _next_move()
	if not revealed:
		return "Next: Observe or Probe before you Press."
	if tag == "press" and productive:
		return "Next: Redistribute if one kid is doing the talking. If not, Press again."
	if participation < 0.6:
		return "Next: Redistribute so someone else talks."
	if understanding < 0.7:
		return "Next: Press on the mistake they share."
	return "Next: Move On."

func _check_win() -> void:
	if understanding >= 0.7 and participation >= 0.6:
		_done = true
		if Edition.on() and Game.lesson.get("active", false):
			Game.lesson["tables_done"] = Game.lesson.get("tables_done", []) + _pod("persona_id")
		for b in _buttons:
			b.disabled = true
		_set_dialogue("This table's got it. They talked their way past the mistake, and everyone joined in.")
		_set_coach("Coach Vee: you got their thinking out and pushed on the weak spot. Then you let the quiet ones talk. That's the job.")
		var score := _group_score()
		var reward := {}
		if target_badge != "":
			reward = GameState.award_badge(target_badge)
			Sfx.play("badge")
		var run_record := GameState.record_leaderboard({
			"scenario_id": str(scenario_context.get("id", Game.current_scenario_id)),
			"title": _scenario_title(),
			"mode": "Group",
			"badge": target_badge,
			"score": score,
			"detail": "Understanding %d%%  Participation %d%%" % [int(round(understanding * 100.0)), int(round(participation * 100.0))],
			"level_up": bool(reward.get("level_up", false)),
			"trace": Game.evidence_trace_from_moves(_move_history),
			"trace_steps": Game.evidence_trace_steps_from_moves(_move_history),
		})
		Telemetry.log_event({"event": "group_resolve", "scenario_id": _scenario_id(), "persona_ids": _pod("persona_id"), "role_ids": _pod("role_id"),
			"won": true, "understanding": understanding, "participation": participation})
		Telemetry.upload_competency()
		Telemetry.flush()
		_show_complete_panel(run_record, reward)

func _show_complete_panel(run_record: Dictionary, reward: Dictionary) -> void:
	for b in _buttons:
		b.visible = false
	if _dialogue != null:
		_dialogue.visible = false
	if _coach != null:
		_coach.visible = false
	if _piece != null:
		_piece.queue_free()
		_piece = null
	ModeReview.table(self, run_record, reward, {"title": UiText.mission_name(_scenario_title()), "score": _group_score(), "badge": target_badge,
		"understanding": understanding, "participation": participation}, _move_history, [{"label": "Return to room", "cb": _leave, "primary": true}])

func _group_score() -> int:
	return int(round(understanding * 140.0 + participation * 120.0))

func _scenario_id() -> String:
	return str(scenario_context.get("id", Game.current_scenario_id))

## One field of every student at this table, for the logs.
func _pod(key: String) -> Array:
	return members.map(func(m): return str((m as Dictionary).get(key, "")))

func _scenario_title() -> String:
	return str(scenario_context.get("title", shared_concept))

func _leave() -> void:
	_keep_table()
	SceneRouter.change_scene("res://scenes/overworld/Overworld.tscn")

func _refresh() -> void:
	if _u_bar != null:
		_u_bar.size.x = 220.0 * understanding
	if _p_bar != null:
		_p_bar.size.x = 220.0 * participation
	if _status_lbl != null:
		_status_lbl.text = "They share a mistake, or one voice does all the talking.  |  Next: Press or Redistribute" if revealed else "Status: can't tell yet  |  Next: Observe or Probe"
		if Edition.on():                      # one place says how the table is, one says what to do next
			_status_lbl.text = "You can't tell what they think yet." if not revealed else "One voice does most of the talking." if participation < 0.4 else "More of them are talking now, but not everyone." if participation < 0.6 \
				else "Not all of them see the mistake yet." if understanding < TableTalk.LATE else "They're working their way out of the mistake."
	if _layer != null and not Edition.on():
		_reaction_cue = ReactionCue.show_group_cue(_layer, _reaction_cue, GroupCheckInUi.CUE_POS, understanding, participation, revealed)

func _set_dialogue(t: String) -> void:
	if _dialogue != null:
		_dialogue.text = t
		WholeLines.shrink(_dialogue, 56.0)

func _set_coach(t: String) -> void:
	if _coach != null:
		_coach.text = t
		WholeLines.shrink(_coach, 40.0, 11)

func _speak_group_line(speaker: String, text: String, emotion: String = "thinking") -> void:
	if text.strip_edges() == "":
		return
	var pid := _persona_id_for_speaker(speaker)
	if pid != "":
		TTSClient.speak(pid, text, emotion)

func _persona_id_for_speaker(speaker: String) -> String:
	var clean := speaker.strip_edges().to_lower()
	for m in members:
		if str(m.get("name", "")).strip_edges().to_lower() == clean:
			return str(m.get("persona_id", ""))
	if not members.is_empty():
		return str((members[0] as Dictionary).get("persona_id", ""))
	return ""

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_leave()
		return
	if _piece != null and not (_busy or _done) and InputFeel.hotkey_index(e) == 8:
		_piece.pick_up()
		get_viewport().set_input_as_handled()
		return
	if not (_busy or _done) and InputFeel.press_hotkey(_buttons, e):
		get_viewport().set_input_as_handled()
