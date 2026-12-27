extends Node
## Plays one fixed, seeded session through the real game (offline rubric, no upload) and leaves
## its telemetry in user://telemetry. tools/qa/compare_events.py compares two such runs, so a
## visual change can show that it left the event stream and the scoring alone.
## Run: godot --headless --fixed-fps 60 --path . res://scenes/dev/EventStream.tscn

const WALK := ["ui_down", "ui_right", "ui_down", "ui_left", "ui_up", "ui_right"]

func _ready() -> void:
	get_tree().create_timer(900.0).timeout.connect(func():
		print("EVENTSTREAM FAIL watchdog"); get_tree().quit(1))
	_run()

func _cur() -> Node:
	return SceneRouter._current

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _button(root: Node, txt: String) -> Button:
	for c in root.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Button and c.text.findn(txt) != -1 and not c.disabled and c.is_visible_in_tree():
			return c
		var r := _button(c, txt)
		if r != null:
			return r
	return null

func _press(txt: String) -> bool:
	var b := _button(_cur(), txt)
	print("STEP press %s: %s" % [txt, "ok" if b != null else "MISSING"])
	if b != null:
		b.pressed.emit()
	await _wait(0.6)
	return b != null

func _until(scene: String) -> void:
	for i in 100:
		if _cur() != null and _cur().name == scene:
			print("STEP at ", scene)
			return
		if scene != "MissionCinematic" and _cur() != null and _cur().name == "MissionCinematic":
			await _press("Skip")
		await _wait(0.2)
	print("STEP never reached ", scene, " still ", _cur())

func _moves(scene: Node, tags: Array, gap: float) -> void:
	for t in tags:
		if not is_instance_valid(scene) or scene.get("_over") == true or scene.get("_resolved") == true:
			return
		if not await _by_hand(scene, t):
			scene._on_move(t)
		await _wait(gap)

## HANDS=use plays the moves that have a hands-on version that way (HANDS=off flips the switch).
func _by_hand(scene: Node, tag: String) -> bool:
	if OS.get_environment("HANDS") != "use":
		return false
	if tag in ["present", "reexplain"] and scene.get("_chalk_btn") != null and (tag == "present" or scene._row.board.parts > 0):
		scene._open_chalk(tag == "reexplain")
		await _wait(0.5)
		var bar = scene._chalk
		if bar.stage == "wipe":
			bar._act(0)
			await _wait(0.6)
		if bar.stage == "line":
			bar._set_mark(bar.a)
		else:
			for c in bar.a:
				bar._toggle(bar.b - 1 - c)
				await _wait(0.4)
		await _wait(0.1)
		bar.put_up()
		for i in 20:
			if scene._chalk == null:
				break
			await _wait(0.05)
		print("STEP drew it by hand: ", scene._chalk == null)
		return true
	if tag == "redistribute" and scene.get("_piece") != null:
		scene._piece._throw(scene.members.size() - 1)
		await _wait(0.2)
		print("STEP passed the talking piece")
		return true
	return false

func _mission(id: String, n: int) -> void:
	seed(n)
	Game.clear_lesson()
	_cur()._choose(id)
	await _wait(0.4)

func _run() -> void:
	LLMClient.use_stub = true
	TTSClient.enabled = false
	if OS.get_environment("HANDS") == "off":
		GameState.settings["hands_on"] = false
	add_child(load("res://scenes/Main.tscn").instantiate())
	await _wait(0.5)
	await _press("Play")
	await _until("Hub")

	# 1. Lecture from the briefing: good pacing, talking on without checking, a student picked by hand.
	seed(11)
	_cur()._open_mission_briefing("lecture_fractions")
	await _wait(0.4)
	await _press("Start rehearsal")
	await _until("LectureScene")
	await _wait(1.0)
	var s := _cur()
	await _moves(s, ["present", "present", "ask"], 0.5)
	s._select(3)
	await _moves(s, ["ask", "present", "wait", "ask", "poll", "reexplain", "present", "ask", "present", "poll", "present", "wait", "poll", "present", "reexplain", "present", "poll", "present", "poll", "present", "ask", "present", "poll"], 1.3)
	await _wait(5.0)
	await _press("Coach Vee")
	await _wait(1.0)
	await _press("Continue")
	await _until("Hub")
	await _wait(0.5)
	if _button(_cur(), "Continue") != null and _cur().has_node("BadgeOverlay"):
		_cur().get_node("BadgeOverlay").queue_free()   # presentation only: no telemetry of its own

	# 2. Discussion room: walk, bump, answer each kind of interruption, talk to two students, end.
	await _mission("discussion_fractions", 22)
	await _until("Overworld")
	await _wait(1.0)
	s = _cur()
	for a in WALK:
		Input.action_press(a)
		await _wait(0.5)
		Input.action_release(a)
		await _wait(0.4)
	for i in 3:
		seed(100 + i)
		s._trigger_interrupt(i)
		await _wait(1.0)
		var picked: Button = null
		for b in s._overlay.find_children("*", "Button", true, false) if s._overlay != null else []:
			if picked == null or str(b.text) + str(b.tooltip_text) < str(picked.text) + str(picked.tooltip_text):
				picked = b
		if picked != null:
			picked.pressed.emit()
		await _wait(1.5)
		if is_instance_valid(s._overlay):
			for b in s._overlay.find_children("*", "Button", true, false):
				b.pressed.emit()
				break
		await _wait(1.0)
	for who in ["noah_g5_fractions", "talia_g5_quiet"]:
		var npc := {}
		for t in s._npcs:
			if str(s._npcs[t].get("persona_id", "")) == who or (who.begins_with("talia") and npc.is_empty() and str(s._npcs[t].get("persona_id", "")) != "noah_g5_fractions"):
				npc = s._npcs[t]
		seed(33)
		s.start_encounter(npc)
		await _until("Encounter")
		await _wait(1.0)
		var e := _cur()
		for m in (["elicit", "extend", "elicit", "extend", "revoice", "extend", "elicit", "extend", "elicit", "extend"] if who.begins_with("noah") else ["tell", "praise", "connect", "elicit", "redirect", "revoice", "elicit", "extend", "connect", "extend", "revoice"]):
			if e._resolved:
				break
			if e._notice_panel != null and e._notice_panel.visible:
				e._on_notice("confused")
				await _wait(0.3)
			if OS.get_environment("HANDS") == "use" and e._pieces_btn != null:
				e._open_mat()                    # pieces out, laid, cut and put away before the move
				await _wait(0.5)
				e._mat._add(int(e._mat._set["sizes"][0]))
				e._mat.cut()
				await _wait(0.5)
				e._close_mat()
				print("STEP pieces laid out")
			e._on_move(m)
			for i in 80:
				await _wait(0.1)
				if e._resolved or not (e._busy or e._thinking):
					break
			await _wait(1.6)
		var waited := 0.0
		while e._resolved and _button(e, "Return to room") == null and waited < 10.0:
			await _wait(0.1)
			waited += 0.1
		print("STEP return button after %.1f s" % waited)
		if not await _press("Return to room"):
			SceneRouter.change_scene("res://scenes/overworld/Overworld.tscn")   # walked away unresolved
		await _until("Overworld")
		await _wait(1.0)
		s = _cur()
	seed(44)
	s._end_lesson()
	await _wait(1.5)
	for i in 2:
		for o in ["Whose thinking I didn't hear", "Where I didn't wait long enough", "A moment I'd replay", "Elicit", "Wait", "Extend"]:
			if _button(s, o) != null:
				await _press(o)
				break
		await _wait(1.0)
	await _press("Talk it through")
	await _wait(1.0)
	await _press("Continue")
	await _until("Hub")

	# 3. Group check-in and the capstone.
	await _mission("group_work_fractions", 55)
	await _until("Overworld")
	await _wait(1.0)
	s = _cur()
	if not s._npcs.is_empty():
		var tiles: Array = s._npcs.keys()
		tiles.sort()
		s.start_encounter(s._npcs[tiles[0]])
	await _until("GroupCheckIn")
	await _wait(1.0)
	await _moves(_cur(), ["observe", "probe", "redistribute", "press", "tell", "redistribute", "press", "moveon"], 2.0)
	SceneRouter.change_scene("res://scenes/ui/Hub.tscn")
	await _wait(1.0)
	await _mission("gym_capstone", 66)
	await _until("GymEncounter")
	await _wait(1.0)
	s = _cur()
	for k in 14:
		for i in s.students.size():
			if s._over or s.students[i].get("resolved", false):
				continue
			s._select(i)
			s._on_move(["elicit", "extend", "revoice", "redirect", "praise", "extend", "wait"][(k + i) % 7])
			await _wait(1.2)
	await _wait(4.0)
	print("STATE ", JSON.stringify({"xp": GameState.teacher_xp, "progress": GameState.student_progress, "bonds": GameState.relationships, "items": GameState.inventory, "reflections": GameState.reflections, "board": GameState.leaderboard_records, "level": GameState.teacher_level, "points": GameState.upgrade_points, "badges": GameState.badges, "attempts": GameState.attempts}))
	print("EVENTSTREAM DONE")
	get_tree().quit()
