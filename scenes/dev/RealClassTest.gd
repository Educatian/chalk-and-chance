extends Node
## Dev: headless checks for the real-classroom mode (three causes, return timing, repeats, own diary).
## Prints REAL PASS/FAIL.
## Run: godot --headless --path . res://scenes/dev/RealClassTest.tscn
const ReturnModel = preload("res://scripts/realclass/ReturnModel.gd")
const RealClassLog = preload("res://scripts/realclass/RealClassLog.gd")
const Review = preload("res://scenes/realclass/RealClassReview.gd")
const DIARY := "user://real_class_test.json"
const DT := 0.05
var fails := 0
var _played := false

func _ok(label: String, cond: bool) -> void:
	print("REAL | [%s] %s" % ["OK " if cond else "XX", label])
	if not cond:
		fails += 1

func _new(cause: String, seed_ := 7) -> RefCounted:
	return ReturnModel.new().setup(cause, seed_)

## Runs until the phase is `want`; seconds it took, or -1.
func _until(m: RefCounted, want: String, near := false, facing := true, most := 90.0) -> float:
	var s := 0.0
	while m.phase != want and s < most:
		m.tick(DT, near, facing)
		s += DT
	return s if m.phase == want else -1.0

func _mean(f: Callable) -> float:
	var sum := 0.0
	for s in range(1, 41):
		sum += f.call(s)
	return sum / 40.0

## From the first noise: do `what`, then how long until the next.
func _return_after(cause: String, what: String, seed_: int) -> float:
	var m := _new(cause, seed_)
	_until(m, "loud")
	if what == "near":
		m.tick(DT, true, true)
	else:
		m.respond(what)
	if what == "job_named":
		m.respond("job")
		m.respond("name")
	return _until(m, "loud")

func _ready() -> void:
	_check_causes()
	_check_repeat()
	_check_near()
	_check_talk_back()
	_check_attention()
	_check_wording()
	_check_diary()
	_check_board()
	await _check_scene()
	_ok("the scene check ran to its end", _played)       # an error in the scene must not look like a pass
	print("REAL %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)

func _check_causes() -> void:
	for cause in ReturnModel.CAUSES:
		var fit: String = ReturnModel.FITS[cause]
		var good := _mean(func(s): return _return_after(cause, fit, s))
		for other in ["paper", "seat", "job"]:
			if other != fit:
				var bad := _mean(func(s): return _return_after(cause, other, s))
				_ok("%s: %s returns sooner than %s (%.1f < %.1f s)" % [cause, other, fit, bad, good], bad > 0.0 and bad < good * 0.6)
		var m := _new(cause)
		var first := _until(m, "loud")
		_ok("%s: starts between 17 and 23 s (%.1f)" % [cause, first], first >= 16.9 and first <= 23.1)
		_ok("%s: the first time is at full strength" % cause, is_equal_approx(m.strength, 1.0))
		m.respond(fit)
		if fit == "job":
			m.respond("name")
		_ok("%s: it still comes back after a fitting response" % cause, _until(m, "loud") > 0.0)
		_ok("%s: and weaker" % cause, m.strength < 0.5)
		_ok("%s: weak talk fades by itself" % cause, _until(m, "calm") > 0.0 and m.log.back()["what"] == "faded")
	var half := _mean(func(s): return _return_after("attention", "job", s))
	var full := _mean(func(s): return _return_after("attention", "job_named", s))
	_ok("a job alone helps less than a job and a word about it (%.1f < %.1f s)" % [half, full], half < full)
	var a := _new("hard", 3)
	var b := _new("hard", 3)
	_ok("same seed, same timing", _until(a, "loud") == _until(b, "loud"))

func _check_repeat() -> void:
	var gaps := []
	var stops := []
	for n in 3:
		gaps.append(0.0)
		stops.append(0.0)
	for s in range(1, 41):
		var m := _new("hard", s)
		m.T = m.T.duplicate(true)
		m.T["talk_back"]["most"] = 0
		_until(m, "loud")
		for n in 3:
			m.respond("say")
			stops[n] += _until(m, "calm") / 40.0
			gaps[n] += _until(m, "loud") / 40.0
	_ok("each repeat buys less quiet (%.1f > %.1f > %.1f s)" % gaps, gaps[0] > gaps[1] and gaps[1] > gaps[2])
	_ok("each repeat takes longer to work (%.1f < %.1f < %.1f s)" % stops, stops[0] < stops[1] and stops[1] < stops[2])
	var k := _new("hard")
	_until(k, "loud")
	k.respond("say")
	k.respond("seat")
	_until(k, "loud")
	k.respond("say")
	_ok("doing something else in between starts the count again", k.same == 1)

func _check_near() -> void:
	for cause in ReturnModel.CAUSES:
		var m := _new(cause)
		_until(m, "loud")
		m.tick(DT, true, true)
		_ok("%s: standing near stops it at once" % cause, m.phase == "calm")
		_ok("%s: and it stays quiet while you stand there" % cause, _until(m, "loud", true, true, 40.0) < 0.0)
		var back := _until(m, "loud")
		_ok("%s: and comes back once you leave (%.1f s)" % [cause, back], back > 8.0 and back < 14.0)
		_ok("%s: as strong as before" % cause, is_equal_approx(m.strength, 1.0))

func _to_talk_back(cause: String) -> RefCounted:
	for s in range(1, 60):
		var m := _new(cause, s)
		_until(m, "loud")
		for n in 3:
			if m.respond("say"):
				return m
			_until(m, "loud")
	return null

func _check_talk_back() -> void:
	var first := 0
	for s in range(1, 41):
		var m := _new("friend", s)
		_until(m, "loud")
		first += int(m.respond("say"))
	_ok("the first instruction is never answered back", first == 0)
	var got := {}
	for how in ["short", "later", "argue"]:
		var m := _to_talk_back("friend")
		_ok("talk-back happens (%s)" % how, m != null)
		var before: float = m.t
		for i in 40:
			m.tick(DT, false, true)
		_ok("the clock waits for your answer (%s)" % how, m.t == before)
		m.answer(how)
		if how == "argue":
			_ok("arguing: the class watches", m.phase == "watched")
		got[how] = _until(m, "loud")
		if how == "argue":
			_ok("arguing: louder afterwards", m.strength > 1.0)
		if how == "later":
			_ok("the promise is remembered", m.promised)
	_ok("a promise lasts longest, then a short line", got["later"] > got["short"])

func _check_attention() -> void:
	var early := _new("attention")
	early.tick(DT, true, true)
	_ok("something good can be named before anything has gone wrong", early.can_name())
	var m := _new("attention")
	_ok("attention: nothing starts while you face the board", _until(m, "loud", false, false, 60.0) < 0.0)
	_until(m, "loud")
	_ok("attention: heard while you look", m.audible())
	m.tick(DT, false, false)
	_ok("attention: quiet when you turn away", not m.audible())
	var h := _new("hard")
	_until(h, "loud")
	h.tick(DT, false, false)
	_ok("the others do not depend on you looking", h.audible())

func _check_wording() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/real_class/lines.json"))["lines"]
	var bad := []
	for k in lines:
		if str(lines[k]["en"]) == "" or str(lines[k]["ko"]) == "" or not lines[k]["from"] in ["design", "added"]:
			bad.append(k)
	_ok("every line has both languages and says where it came from %s" % [bad], bad.is_empty())
	var missing := []
	for cause in ReturnModel.CAUSES:
		for f in [0.0, 0.5, 1.0]:
			for arg in [true, false]:
				var k: String = Review.why(cause, {"fit": f, "argued": arg})
				if not lines.has(k):
					missing.append(k)
	_ok("every return has its reason %s" % [missing], missing.is_empty())

func _check_board() -> void:
	for b in [2, 4, 8]:
		var s: Control = load("res://scenes/realclass/ShadeStrip.gd").new()
		s.size = Vector2(456, 112)
		add_child(s)
		s.setup(1, b, false, false)
		var c: Rect2 = s._cell(0)
		var x := c.position.x + 3.0
		var e := _click(Vector2(x, 50))
		s._gui_input(e)
		while x < c.end.x - 3.0:                     # a quick hand: few, wide steps
			x = minf(x + 14.0, c.end.x - 2.0)
			var m := InputEventMouseMotion.new()
			m.position = Vector2(x, 50)
			s._gui_input(m)
		_ok("one quick stroke shades a part of 1/%d" % b, s.is_done())
		s.queue_free()

func _hash(p: String) -> String:
	return FileAccess.get_md5(p) if FileAccess.file_exists(p) else "none"

func _check_diary() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIARY))
	var last := ""
	var twice := false
	for i in 45:
		var c := RealClassLog.next_cause(ReturnModel.CAUSES, DIARY)
		twice = twice or c == last
		last = c
		RealClassLog.add({"cause": c, "n": i}, DIARY)
	_ok("the same cause never comes twice in a row", not twice)
	_ok("the diary keeps the newest 40", RealClassLog.read(DIARY).size() == 40 and int(RealClassLog.read(DIARY)[-1]["n"]) == 44)

func _click(at: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	return e

## Everything the game save is made of, as text.
func _state() -> String:
	var out := {}
	for p in GameState.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not str(p["name"]).begins_with("_"):
			out[p["name"]] = GameState.get(p["name"])
	return var_to_str(out)

## Plays the real scene from start to end and checks what it leaves behind.
func _check_scene() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIARY))
	GameState.save_game()
	var save := _hash("user://save_1.json")
	var own := _hash(RealClassLog.PATH)
	var state := _state()
	var raw: bool = Telemetry.capture_raw_input
	Telemetry._last_heartbeat_ms = -60000               # a heartbeat is due: it must wait
	var shell := Control.new()                          # as in the real game: a parent with no size
	add_child(shell)
	var s = load("res://scenes/realclass/RealClass.tscn").instantiate()
	shell.add_child(s)
	s.setup({"cause": "hard", "seed": 7, "log_path": DIARY})
	var events: int = Telemetry._f.get_position()
	await get_tree().process_frame
	s._begin()
	Input.parse_input_event(_click(Vector2(700, 300)))
	var speed := 12.0
	var r = s._room                                     # a desk dragged onto a spot stays there
	r.hold_desk(r.to_page(r.SPOTS[0]))
	_ok("a dragged desk can be put down on a spot", r.spot_at(r.to_page(r.SPOTS[0] + Vector2(0, -40))) == 0)
	r.seats[r.D]["h"].position = r.SEATS[r.D]
	Engine.time_scale = speed
	Engine.max_physics_steps_per_frame = 64
	var used := {}
	var limit := Time.get_ticks_msec() + 60000
	while not s.over and Time.get_ticks_msec() < limit:
		if s._sheet != null and s._sheet.open and s._sheet.done.is_empty():
			s._sheet.shade(0)
			s._sheet.part_done.emit(0)
		if s._cards != null:
			s._answer("short")
		if s.busy == "seat" and not s._room.walking() and s._room._spots_on:
			s._move_to(0)
		if s.model.phase == "loud" and s.busy == "" or (s.model.t > 60.0 and s.model.phase == "calm" and s.busy == "" and not s._room.out_of_seat):
			for id in ["say", "paper", "seat", "job"]:
				if not used.has(id):
					used[id] = true
					s._use(id)
					break
		await get_tree().process_frame
	_ok("the scene reaches its end", s.over)
	_ok("the whole window takes taps", s.size == get_viewport().get_visible_rect().size)
	_ok("telling, first step, seat and job all work %s" % [used.keys()], used.size() == 4)
	await get_tree().create_timer(1.5).timeout
	Engine.time_scale = 1.0
	var page: Control = s.get_child(s.get_child_count() - 1)
	var again: Button = page.find_child("Again", true, false)
	_ok("the summary cannot be tapped away as it appears", again != null and again.disabled)
	await get_tree().create_timer(2.6).timeout
	_ok("and its buttons work a moment later", again != null and not again.disabled)
	var runs := RealClassLog.read(DIARY)
	_ok("one run in its own diary", runs.size() == 1 and runs[0]["cause"] == "hard" and not runs[0]["events"].is_empty())
	_ok("no grade, score or badge in it", not JSON.stringify(runs).to_lower().contains("score") and not JSON.stringify(runs).to_lower().contains("badge"))
	GameState.save_game()
	_ok("the game save is unchanged", save != "none" and _hash("user://save_1.json") == save)
	_ok("the game state is unchanged", state == _state())
	_ok("a run under test does not touch the player's diary", _hash(RealClassLog.PATH) == own)
	_ok("nothing was written to the main game's events", Telemetry._f.get_position() == events)
	_played = true
	s.queue_free()
	await get_tree().process_frame
	_ok("the main game's recorder is back as it was", Telemetry.capture_raw_input == raw and Telemetry.is_processing())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIARY))
