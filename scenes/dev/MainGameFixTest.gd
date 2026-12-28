extends Node
## Headless checks for the main-game fixes: the coaching card never contradicts itself, long talk lines
## are shown whole, the desk prop fits the lesson, the teacher shows through furniture, touch wording.
##   godot --headless --path . --scene res://scenes/dev/MainGameFixTest.tscn
const CoachCard = preload("res://scenes/ui/CoachCard.gd")
const CoachFeedback = preload("res://scripts/CoachFeedback.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")
const EncounterStage = preload("res://scenes/encounter/EncounterStage.gd")
const UiText = preload("res://scripts/UiText.gd")
const LONG := "Good, you asked before you told. Now slow down and let the quiet do some work: count to five in your head, then ask them to show you with the strips which piece is bigger and why, because the reason is the part you still have not heard."
const LONG_KO := "좋아요, 먼저 설명하지 않고 물어봤네요. 이제 조금 천천히 가세요. 속으로 다섯을 세고 나서, 분수 띠로 어느 조각이 더 큰지 보여 달라고 하세요. 왜 그런지 말하게 하는 게 중요해요. 아직 그 까닭을 못 들었으니까요."
const SAY := "Um, so I cut the bar into eight pieces and the other one into four, and there are more pieces in the eighths one, so I thought eighths had to win, but now one piece of the fourths looks longer."

var _bad := 0

func _ok(what: String, good: bool) -> void:
	print("FIX | [%s] %s" % ["OK " if good else "BAD", what])
	if not good:
		_bad += 1

func _ready() -> void:
	LLMClient.use_stub = true
	TTSClient.enabled = false
	GameState.settings["cinematics"] = false
	GameState.settings["text_reveal"] = "instant"
	_coach_words()
	await _cards()
	for loc in ["en", "ko"]:
		for big in [false, true]:
			await _talk(loc, big)
	_path_names()
	_silent_server()
	GameState.set_language("en")
	GameState.settings["large_text"] = false
	UiText.apply_text_scale()
	await _room()
	print("MAIN GAME FIX TEST: %s" % ("PASS" if _bad == 0 else "FAIL %d" % _bad))
	get_tree().quit(0 if _bad == 0 else 1)

## Two replies that never come, and the next move does not wait for a third; a reply that does come clears the count.
func _silent_server() -> void:
	LLMClient._note_silence(true)
	var one: bool = Time.get_ticks_msec() < LLMClient._rest_until
	LLMClient._note_silence(false)
	LLMClient._note_silence(true)
	var apart: bool = Time.get_ticks_msec() < LLMClient._rest_until
	LLMClient._note_silence(true)
	if one or apart or LLMClient._rest_until - Time.get_ticks_msec() < 59000:
		_bad += 1
		print("FIX FAIL silent server: %s %s %d" % [one, apart, LLMClient._rest_until])
	LLMClient._rest_until = 0
	LLMClient._silent = 0

func _mv(tag: String, ok: bool, n := 1) -> Array:
	var a: Array = []
	for i in n:
		a.append({"turn": i + 1, "tag": tag, "targets": ok})
	return a

func _coach_words() -> void:
	var again := "Do what worked again, on purpose."
	_ok("no moves: the focus is not to repeat something", CoachCard.focus_line(CoachFeedback.analyze([])) != again)
	_ok("all landed: do it again", CoachCard.focus_line(CoachFeedback.analyze(_mv("elicit", true, 2) + _mv("extend", true))) == again)
	_ok("nothing landed: never 'what worked'", CoachCard.focus_line(CoachFeedback.analyze(_mv("something_new", false, 2))) != again)
	_ok("one move repeated is named", str(CoachFeedback.analyze(_mv("elicit", true, 8))["summary"]) == "8 of 8 moves landed, and every one was Elicit")
	_ok("a varied round keeps its line", str(CoachFeedback.analyze(_mv("elicit", true, 2) + _mv("extend", true))["summary"]) == "3 of 3 moves landed")

## Korean feedback names the way that worked in Korean ("On a path that works: ...").
func _path_names() -> void:
	var roles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roles.json"))
	var left: Array = []
	for id in roles:
		if typeof(roles[id]) == TYPE_DICTIONARY:
			for p in roles[id].get("paths", []):
				if tr(str(p["label"])) == str(p["label"]):
					left.append(p["label"])
	_ok("every way in has a Korean name %s" % str(left), left.is_empty())

func _all_text(n: Node) -> String:
	var t := ""
	for c in n.find_children("*", "", true, false):
		if c is Label or c is RichTextLabel or c is Button:
			t += str(c.text) + "\n"
	return t

func _cards() -> void:
	var c := CoachCard.open(self, [], "discussion_fractions", func(): pass, func(): pass)
	_ok("empty round says so", _all_text(c).contains("You didn't make any moves"))
	c.free()
	c = CoachCard.open(self, [], "group_work_fractions", func(): pass, func(): pass, 4)
	_ok("a period spent with tables is not called empty", not _all_text(c).contains("You didn't make any moves") and _all_text(c).contains("tables"))
	c.free()
	Game.current_scenario_id = "group_work_fractions"
	Game.start_lesson("group_work_fractions", 120.0)
	var g: Control = load("res://scenes/encounter/GroupCheckIn.tscn").instantiate()
	add_child(g)
	g._on_move("observe")
	g._on_move("probe")
	_ok("table moves are counted for the debrief", int(Game.lesson.get("group_moves", 0)) == 2)
	g.queue_free()
	await get_tree().process_frame

func _shown_whole(l: Label) -> bool:
	return l.get_line_count() * l.get_line_height() <= l.size.y + 1.0

func _talk(loc: String, big: bool) -> void:
	GameState.set_language(loc)
	GameState.settings["large_text"] = big
	UiText.apply_text_scale()
	var tag := "%s%s" % [loc, " large" if big else ""]
	for sc in [["discussion_fractions", "fractions"], ["custom_comparing_decimals", "decimals"], ["reading_main_idea", "reading"], ["science_force_motion", "forces"]]:
		Game.current_scenario_id = sc[0]
		Game.start_lesson(sc[0], 120.0)
		var e: Control = load("res://scenes/encounter/Encounter.tscn").instantiate()
		add_child(e)
		e.setup({"persona_id": "noah_g5_fractions", "display_name": "Noah"})
		await get_tree().process_frame
		var st = e._stage
		_ok("%s %s: the desk shows this lesson's thing" % [tag, sc[0]], str(st._prop.texture.resource_path).contains("prop_" + sc[1]))
		var top: float = st._desk.position.y + st.position.y + 2.0
		_ok("%s %s: it is in plain view" % [tag, sc[0]], top + (20.0 if big else 30.0) <= e._plates[2].position.y and st._desk.position.x + 344.0 >= e._plates[4].position.x + e._plates[4].size.x)
		var tip := LONG if loc == "en" else LONG_KO
		for pair in [["Hm.", "Coach Vee: " + tip], ["Noah: \"%s\"" % SAY, "Coach Vee: " + tip], ["Noah: \"%s\"" % SAY, ""], ["Hm.", ""]]:
			e._hold_text = false
			e._set_dialogue(pair[0])
			e._set_coach(pair[1])
			if sc[0] != "discussion_fractions":
				continue
			var strip: Control = e._plates[3]
			_ok("%s: student line whole (%d chars)" % [tag, str(pair[0]).length()], _shown_whole(e._dialogue))
			_ok("%s: coach line whole (%d chars)" % [tag, str(pair[1]).length()], pair[1] == "" or _shown_whole(e._coach))
			_ok("%s: boxes stack without overlap" % tag, e._plates[2].position.y + e._plates[2].size.y <= strip.position.y
				and strip.position.y + strip.size.y <= e._buttons[0].position.y and e._coach.position.y + e._coach.size.y <= strip.position.y + strip.size.y + 1.0)
			_ok("%s: items stay clear" % tag, e._item_buttons.is_empty() or e._plates[2].position.y >= 216.0)
		_ok("%s: back to its place after a short line" % tag, is_equal_approx(e._plates[2].position.y, 242.0) and is_equal_approx(st.position.y, 0.0))
		e.queue_free()
		await get_tree().process_frame

func _room() -> void:
	Game.current_scenario_id = "discussion_fractions"
	Game.clear_lesson()
	var r: Node2D = load("res://scenes/overworld/Overworld.tscn").instantiate()
	add_child(r)
	await get_tree().process_frame
	var g: AnimatedSprite2D = r._player._anim.get_node("SeeThrough")
	r._player.facing = Vector2i(-1, 0)
	r._player._go_idle()
	_ok("the see-through copy follows the teacher", g.animation == r._player._anim.animation and g.frame == r._player._anim.frame and g.z_index > 1)
	_ok("keys are named for a keyboard", r._objective_toggle.text.contains("[O]"))
	var was: String = r._objective_toggle.text
	var t := InputEventScreenTouch.new()
	InputFeel.note_device(t)
	r._refresh_objective_toggle()
	_ok("no key letters on touch", InputFeel.is_touch() and not r._objective_toggle.text.contains("[O]"))
	_ok("the log keeps the button's own name", str(r._objective_toggle.get_meta("log_text")) == was)
	var b := Button.new()
	add_child(b)
	_ok("no number badges on touch", not InputFeel.add_hotkey_badge(b, 0, 10).visible)
	var m := InputEventMouseButton.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	InputFeel.note_device(m)
	_ok("a tap's mouse twin does not count as a mouse", InputFeel.is_touch())
	InputFeel.note_device(InputEventKey.new())
	_ok("a key press brings the keys back", not InputFeel.is_touch())
	r.queue_free()
