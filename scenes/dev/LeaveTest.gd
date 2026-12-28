extends Node
## A lecture and the crisis can be left midway: the button and Esc ask first, moves wait behind the
## question, staying keeps the lesson as it was, and Leave itself is not in the event log.

var bad := 0

func _ok(what: String, yes: bool) -> void:
	print("LEAVE | [%s] %s" % ["OK " if yes else "BAD", what])
	bad += 0 if yes else 1

func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e)
		await get_tree().process_frame

func _ready() -> void:
	for pair in [["LectureScene", "lecture_fractions"], ["GymEncounter", "gym_capstone"]]:
		var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios/%s.json" % pair[1]))
		var s: Control = load("res://scenes/encounter/%s.tscn" % pair[0]).instantiate()
		add_child(s)
		await get_tree().process_frame
		s.setup({"scenario": cfg})
		for i in 5:
			await get_tree().process_frame
		var leave: Button = s.find_child("Leave", true, false)
		_ok("%s has a Leave button of touch size" % pair[0], leave != null and leave.is_visible_in_tree() and leave.get_global_rect().size.y >= 62.0)
		var logged: int = Telemetry._buffer.size()
		leave.pressed.emit()
		await get_tree().process_frame
		_ok("it asks first, and is not logged", s.get_node_or_null("LeavePrompt") != null and Telemetry._buffer.size() == logged)
		var history: int = s._move_history.size()
		await _key(KEY_1)
		_ok("no move is played behind the question", s._move_history.size() == history)
		await _key(KEY_ESCAPE)
		_ok("Esc stays", s.get_node_or_null("LeavePrompt") == null)
		await _key(KEY_ESCAPE)
		_ok("Esc asks too", s.get_node_or_null("LeavePrompt") != null)
		var stay := get_viewport().gui_get_focus_owner() as Button
		_ok("staying is the first choice", stay != null and stay.text == "Stay in the lesson")
		stay.pressed.emit()
		await get_tree().process_frame
		await _key(KEY_1)
		_ok("and the lesson goes on", s.get_node_or_null("LeavePrompt") == null and s._move_history.size() == history + 1)
		s.queue_free()
		await get_tree().process_frame
	print("LEAVE TEST: %s" % ("PASS" if bad == 0 else "FAIL"))
	get_tree().quit(bad)
