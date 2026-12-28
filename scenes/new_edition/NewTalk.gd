extends Node
## New edition: everything it adds to a one-to-one talk, so Encounter.gd keeps only short hooks.
## The child's paper beside the talk, the room's clock, a way to leave, your voice, the turn list for
## the review afterwards, and stricter rules: a move that just worked does nothing twice in a row, and
## tying the lesson to what they love only finishes the job after their thinking is out.
const Edition = preload("res://scripts/Edition.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const UiText = preload("res://scripts/UiText.gd")
const Hands = preload("res://scripts/Hands.gd")
const Tuning = preload("res://scripts/Tuning.gd")
const TurnBeat = preload("res://scripts/TurnBeat.gd")
const MoveLabel = preload("res://scripts/MoveLabel.gd")
const TalkPattern = preload("res://scripts/TalkPattern.gd")
const PieceMat = preload("res://scenes/encounter/hands/PieceMat.gd")
const NumberLine = preload("res://scenes/new_edition/NumberLine.gd")
const RoomClock = preload("res://scenes/new_edition/RoomClock.gd")
const StudentPaper = preload("res://scenes/new_edition/StudentPaper.gd")
const TalkReview = preload("res://scenes/new_edition/TalkReview.gd")
const VoiceRow = preload("res://scenes/new_edition/VoiceRow.gd")
const PAPER := Rect2(12, 126, 288, 212)
const PAPER_LEAST := 156.0
const PAGE_X := 308.0
const PAGE_W := 640.0
const BRIDGE_AFTER := 2          # landed talk moves before a bridge to their world can finish the talk

const AT_FIRST := {"withdrawn": "withdrawn", "refuses": "frustrated", "explodes": "frustrated", "anxious": "anxious", "needs_time": "thinking"}

var enc: Control                 # the Encounter this belongs to
var turns: Array = []            # {n, tag, said, via, edited, sure, also, reply, mood, fit, spent, cut, note, wait_ok, credit, before}
var paper: Control
var clock: Node
var voice: Node                  # VoiceRow
var numbers := {}                # which turn of the review a move in enc._move_history is
var tries := 1
var _earlier := 0                # turns of earlier visits to this talk
var _leave_btn: Button
var _before := {}
var _bridged := false
var _wants_out := false
var _resolves := false
var _ended := ""

func build(e: Control) -> void:
	name = "NewTalk"
	enc = e
	# The page and what the child says move over to make room for the paper.
	var page: Control = enc._plates[2]
	page.position.x = PAGE_X
	page.size.x = PAGE_W
	var bubble: Control = enc._layer.get_node("DialogueBubble")
	bubble.position.x = PAGE_X
	bubble.size.x = PAGE_W
	enc._dialogue.position.x = PAGE_X + 24
	enc._dialogue.size.x = PAGE_W - 48
	enc._talk.strip_top = PAPER.position.y + PAPER_LEAST + 4.0
	enc._talk.on_fit = _fit_paper
	for c in [enc._plates[4], enc._need_label]:
		c.visible = false
	for b in enc._item_buttons:
		b.position.y = 141.0          # close under the meters: a long line needs the room below
	paper = StudentPaper.new()
	enc._layer.add_child(paper)
	clock = RoomClock.new()
	add_child(clock.over(enc._layer, Vector2(206, 14), func(): return [enc.persona_id], _go_on))
	clock.bell.connect(_halt.bind("bell"))    # the talk is over when it rings, not when the card is pressed
	_leave_btn = Hands.unlogged(Button.new())
	_leave_btn.name = "LeaveTalk"
	_leave_btn.text = "Leave"
	_leave_btn.tooltip_text = "Go back to the room. What they worked out so far stays."
	UiKit.style_board_button(_leave_btn, UiText.fs(12), 2)
	_leave_btn.position = Vector2(284, 12)
	_leave_btn.pressed.connect(leave)
	enc._layer.add_child(_leave_btn)
	_leave_btn.size = Vector2(62, 62)
	voice = VoiceRow.new()
	add_child(voice)
	voice.build(enc)

## The child is known now: their paper, and whatever an earlier talk this period left behind.
func begin() -> void:
	enc._pj.strict = true
	_resolves = enc.connect_resolves
	paper.show_work(StudentPaper.for_child(str(Game.current_scenario_id), enc.persona_id, enc._persona_data), PAPER)
	_fit_paper()
	var key := "%s:%s" % [str(Game.current_scenario_id), enc.persona_id]
	tries = int(GameState.talk_tries.get(key, 0)) + 1
	GameState.talk_tries[key] = tries
	var kept: Dictionary = (Game.lesson.get("talks", {}) as Dictionary).get(enc.persona_id, {})
	if not kept.is_empty():
		enc.understanding = maxf(enc.understanding, float(kept["understanding"]))
		enc._asset_learned = bool(kept["asset"])
		enc._pj.progress = (kept["progress"] as Dictionary).duplicate()
		enc._pj._landed = str(kept["landed"])
		_bridged = bool(kept["bridged"])
		_earlier = int(kept.get("count", 0))
		enc._turns = int(kept["turns"])          # the pace counts the whole talk, not the last visit
		paper.turn_over()
		if str(kept.get("line", "")) != "" and str(kept["line"]) != enc.opening_line:      # not the first answer all over again
			enc._set_dialogue("%s: \"%s\"" % [enc.display_name, str(kept["line"])])
		enc._set_coach(("Coach Vee: you're back. %s still has what you two worked out before." if str(kept["landed"]) != "" else "Coach Vee: you're back. %s is still where you left them. Try something else.") % enc.display_name)
	else:
		enc._set_coach(("Coach Vee: %s's paper is face down. Start with them, not with the answer." if paper.face_down else "Coach Vee: read %s's paper first. Then pick the move that fits.") % enc.display_name)
	# The face goes with the first words; nobody is asked to read it yet.
	if kept.is_empty() and AT_FIRST.has(enc.role_id):
		enc._update_portrait(AT_FIRST[enc.role_id])
		enc._shown_emotion = "neutral"
	_log("talk_start", {"try": tries, "resumed": not kept.is_empty(), "understanding": enc.understanding})

func _process(_d: float) -> void:
	if enc == null or _ended != "":
		return
	if turns.is_empty():
		enc._long_fired = true          # the opening line is reading time, also when you come back to a talk
	var waiting: bool = enc._busy and not enc._thinking     # an answer on its way over the network costs no class time
	clock.running = not waiting and not enc._resolved and not voice.asking()
	_leave_btn.disabled = enc._resolved
	if _wants_out and not waiting:
		leave()
	_leave_btn.visible = not enc._resolved and not paper.closer

func _fit_paper() -> void:
	if paper != null and not paper.work.is_empty():
		paper.fit(enc._plates[3].position.y - 4.0 - PAPER.position.y)

## The coach line when three misses in a row bring Coach Vee in: a way in, without naming the need.
func step_in_line(way: String) -> String:
	return "Coach Vee steps in: look at %s's paper again.%s" % [enc.display_name, way]

func make_mat(kind: String) -> Control:
	return NumberLine.new() if kind == "decimals" else PieceMat.new()

# --- turns -------------------------------------------------------------------------------------

## Just before a reply is judged: how things stood, so this moment can be tried again later.
func before(resp: Dictionary) -> void:
	resp["coach_tip"] = str(resp.get("coach_tip", "")).replace(tr("  (Maybe not the move this student needs. Check the goal up top.)"), "")
	_before = _stand()

func _stand() -> Dictionary:
	var said: Array = enc._transcript.duplicate(true)
	if not said.is_empty() and str(said[-1]["speaker"]) == "teacher":
		said.pop_back()
	return {"understanding": enc.understanding, "engagement": enc.engagement, "rapport": enc.rapport,
		"progress": enc._pj.progress.duplicate(), "last_tag": enc._pj._last_tag, "streak": enc._pj._streak, "landed": enc._pj._landed,
		"specific": enc._praise_specific(), "tail": said.slice(maxi(0, said.size() - 5)),
		"line": _last_said(said),
		"moves": enc._move_history.slice(maxi(0, enc._move_history.size() - 6)), "turns": enc._turns}

## Their last words so far. Connect answers are not in the transcript, and a look at them is no line at all.
func _last_said(said: Array) -> String:
	if not turns.is_empty() and str(turns[-1]["tag"]) == "connect" and str(turns[-1]["reply"]) != "" and not turns[-1].get("told", false):
		return str(turns[-1]["reply"])
	return str(said[-1]["text"]) if not said.is_empty() else enc.opening_line

func after(resp: Dictionary, tag: String, fit: Dictionary) -> void:
	var judge: Dictionary = resp.get("judge", {})
	var typed := str(enc._last_free_text)
	var how := MoveLabel.certainty(typed, tag, judge.get("move_tags", []))
	var via: Dictionary = voice.take(typed)
	_add({"tag": tag, "said": typed if typed != "" else tr(enc._move_gloss(tag)), "via": via["via"], "edited": via["edited"],
		"sure": how["sure"], "also": how["also"], "reply": str((resp.get("student_utterance", {}) as Dictionary).get("text", "")),
		"mood": enc._shown_emotion, "fit": str(fit.get("fit", "")), "spent": bool(fit.get("spent", false)), "cut": bool(resp.get("cut", false)),
		"note": str(fit.get("note", "")), "wait_ok": bool(judge.get("wait_time_ok", false)), "credit": float(fit.get("credit", 0.0)), "before": _before})
	numbers[enc._move_history.size() - 1] = shown(turns[-1]["n"])
	_for_the_room(tag, fit)
	if turns[-1]["fit"] == "advance":
		_bridged = false
	if paper.face_down:
		paper.turn_over()        # they have started talking, so the paper comes back up

func _add(t: Dictionary) -> void:
	t["n"] = turns.size() + 1
	turns.append(t)
	_log("turn_detail", {"n": t["n"], "turn": enc._turns, "try": tries, "move": t["tag"], "input": t["via"], "edited": t["edited"], "label_sure": t["sure"],
		"label_also": t["also"], "fit": t["fit"], "spent": t["spent"], "cut": t["cut"], "wait_ok": t["wait_ok"], "credit": t["credit"], "class_time_left": int(Game.lesson.get("period_left", 0.0))})
	_keep()

## The room's review names a move the way the turn list does: who it was with and which turn.
func _for_the_room(_tag: String, fit: Dictionary) -> void:
	var at: int = (Game.lesson.get("moves", []) as Array).size() - 1
	if at < 0 or not Game.lesson.get("active", false):
		return
	var all: Dictionary = Game.lesson.get("talk_moves", {})
	all[at] = {"student": enc.display_name, "turn": shown(turns[-1]["n"]), "fit": str(fit.get("fit", "")), "note": str(fit.get("note", ""))}
	Game.lesson["talk_moves"] = all

## Every turn of this talk as the review counts them, Connect too.
func count() -> int:
	return _earlier + turns.size()

## The number the player sees: it runs on when they come back to a talk.
func shown(n) -> int:
	return _earlier + int(n)

func _landed_moves() -> int:
	return turns.filter(func(t): return t["fit"] == "advance" and t["tag"] != "connect").size()

## Connect: noticing what they love always helps. Tying the lesson to it can finish the talk only once
## their thinking is out, and works once until another move lands. True when nothing more should happen.
func connect_move() -> bool:
	_before = _stand()
	if enc._asset_learned and _bridged:
		enc._busy = true
		var note := "the same move again right away, so nothing new happened"
		_add(_connect_turn("", note, true, 0.0))
		enc._hold_text = true
		enc._set_coach("Coach Vee: you already tied it to what they love. Now ask about the lesson itself.")
		enc._play_turn_beat(TurnBeat.WRONG, enc._meter_snapshot())
		enc._arm_turn()
		return true
	enc.connect_resolves = _resolves and _landed_moves() >= BRIDGE_AFTER
	return false

func connected(noticed: bool) -> void:
	var grew: float = enc.understanding - float(_before["understanding"])
	if noticed:
		var look := _connect_turn("", "you found out what they care about", false, 0.0)
		look["told"] = true          # the game describes it; the student says nothing yet
		enc._set_result("Now you know something %s cares about." % enc.display_name)
		_add(look)
		return
	_bridged = true
	_add(_connect_turn("advance" if grew > 0.0 or enc.connect_resolves else "", "it built trust", false, grew))
	numbers[enc._move_history.size() - 1] = shown(turns[-1]["n"])
	_for_the_room("connect", {"fit": "advance" if grew > 0.0 or enc.connect_resolves else ""})

func on_leave(at: Vector2) -> bool:
	return _leave_btn != null and _leave_btn.is_visible_in_tree() and Rect2(Vector2.ZERO, _leave_btn.size).has_point(_leave_btn.get_global_transform_with_canvas().affine_inverse() * at)

func _connect_turn(fit: String, note: String, spent: bool, credit: float) -> Dictionary:
	return {"tag": "connect", "said": tr("Think of what you told me about. Where would this come up there?" if turns.any(func(x): return x["tag"] == "connect") else enc._move_gloss("connect")), "via": "menu", "edited": false, "sure": true, "also": "",
		"reply": "" if spent else enc._dialogue.text, "mood": enc._shown_emotion, "fit": fit, "spent": spent, "cut": false, "note": note, "wait_ok": false, "credit": credit, "before": _before}

# --- the end of a talk -------------------------------------------------------------------------

func score() -> int:
	return int(round(enc.understanding * 100.0)) + maxi(0, 42 - enc._turns * 4) + int(round(GameState.bond(enc.persona_id) * 30.0))

func clears() -> bool:
	return Edition.clears(GameState._rank_for_score(score(), Tuning.ENCOUNTER_MODE))

func won() -> void:
	_ended = "resolved"
	clock.running = false
	voice.close()
	_leave_btn.visible = false
	if paper.closer:
		paper.hold_closer(false)
	paper.show_then()
	(Game.lesson.get("talks", {}) as Dictionary).erase(enc.persona_id)
	_log("talk_end", {"how": "resolved", "try": tries, "turns": turns.size(), "understanding": enc.understanding, "cleared": clears()})

## The results card in the new edition's words, with the way into the review.
func card(data: Dictionary) -> Dictionary:
	paper.visible = false
	clock._face.visible = false
	if not clears():
		data["rewards"]["badge"] = ""
		data["rewards"]["caption"] = "Badge"
		data["rewards"]["none"] = tr("A D does not earn the badge. Talk with them again to earn it.")
	if data["next"] == tr(str(enc.NEXT_TARGET[1])):
		data["next"] = tr("Start from what is on their paper, and answer that. You'll get there in fewer turns.")
	if data["next"] == tr(str(enc.NEXT_TARGET[2])) and turns.any(func(t): return t["tag"] == "connect"):
		data["next"] = tr("Trust grows from one lesson to the next. Come back to them, stay warm and keep the bar high.")
	data["buttons"].push_front({"label": "See it turn by turn", "cb": func(): open_review(false)})
	return data

func _keep() -> void:
	if Game.lesson.get("active", false) and not enc._resolved:
		var talks: Dictionary = Game.lesson.get("talks", {})
		talks[enc.persona_id] = {"understanding": enc.understanding, "progress": enc._pj.progress.duplicate(), "landed": enc._pj._landed,
			"asset": enc._asset_learned, "bridged": _bridged, "turns": enc._turns, "count": count(), "line": _last_said(enc._transcript)}
		Game.lesson["talks"] = talks
	GameState.save_game()

func leave() -> void:
	if _ended != "" or enc._resolved:
		return
	if enc._busy and not enc._thinking:      # an answer is on its way: go as soon as it is in
		_wants_out = true
		return
	_halt("left")
	_go_on()

func _halt(how: String) -> void:
	if _ended != "" or enc._resolved:
		return
	_ended = how
	enc._close_mat()
	if enc._notice_panel != null:
		enc._notice_panel.visible = false        # its number keys would still count after the talk
	voice.close()
	if LLMClient.reply_ready.is_connected(enc._on_reply_gate):
		LLMClient.reply_ready.disconnect(enc._on_reply_gate)
	if enc._thinking:
		enc._thinking = false
		enc._stage.focus(false)
		Music.duck(false)
	enc._resolved = true
	enc._busy = true
	clock.running = false
	enc._disable_moves()
	_leave_btn.visible = false
	if paper.closer:
		paper.hold_closer(false)
	_log("talk_end", {"how": how, "try": tries, "turns": turns.size(), "understanding": enc.understanding, "cleared": false})
	GameState.save_game()
	Telemetry.flush()

func _go_on() -> void:
	if turns.is_empty():
		_to_room()
	else:
		open_review(true)

func _to_room() -> void:
	SceneRouter.change_scene("res://scenes/overworld/Overworld.tscn")

## from_talk: the talk was left, so the way out of the review is the room, not the results card.
func open_review(from_talk: bool) -> void:
	var r := TalkReview.new()
	enc._layer.add_child(r)
	r.open(self, from_talk)
	r.closed.connect(func():
		if from_talk:
			_to_room()
		else:
			r.queue_free()
			if enc._continue_btn != null:
				enc._continue_btn.grab_focus())
	_log("review_open", {"turns": turns.size(), "pattern": pattern()["id"]})

func pattern() -> Dictionary:
	return TalkPattern.find(turns, enc.display_name)

func _log(event: String, more: Dictionary) -> void:
	var d := {"event": event, "scenario_id": str(Game.current_scenario_id), "persona_id": enc.persona_id, "role_id": enc.role_id}
	d.merge(more)
	Telemetry.log_event(d)
