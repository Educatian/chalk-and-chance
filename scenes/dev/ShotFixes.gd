extends Node
## Pictures of the places the main-game fixes touch, for before/after. Meant for a debug WEB export in
## a headless browser, so no window ever opens: start the export with this scene and
##   ?shot=coach_none,talk_long&loc=ko&big=1
## Each picture sets window.__shot to its name and waits until the browser answers in window.__ack.
## Offline: the stub answers, nothing is sent, no voice.
const CoachCard = preload("res://scenes/ui/CoachCard.gd")
const UiText = preload("res://scripts/UiText.gd")
const LONG := {
	"en": "Good, you asked before you told. Now slow down and let the quiet do some work: count to five in your head, then ask them to show you with the strips which piece is bigger and why, because the reason is the part you still have not heard from them.",
	"ko": "좋아요, 먼저 설명하지 않고 물어봤네요. 이제 조금 천천히 가세요. 속으로 다섯을 세고 나서, 분수 띠로 어느 조각이 더 큰지 보여 달라고 하세요. 왜 그런지 말하게 하는 게 중요해요. 아직 그 까닭을 못 들었으니까요."}

func _q(k: String, d := "") -> String:
	var v = JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')||''" % k, true) if OS.has_feature("web") else ""
	return str(v) if str(v) != "" else d

func _ready() -> void:
	LLMClient.use_stub = true
	TTSClient.enabled = false
	Telemetry._net = false
	GameState.settings["cinematics"] = false
	GameState.settings["large_text"] = _q("big") == "1"
	GameState.settings["text_reveal"] = "instant"
	GameState.set_language(_q("loc", "en"))
	UiText.apply_text_scale()
	for n in _q("shot", "coach_none").split(","):
		await call(n)
		for c in get_children():
			c.queue_free()
		await get_tree().process_frame
	await _signal("DONE")

func _signal(name_: String) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__ack='';window.__shot='%s'" % name_, true)
	while str(JavaScriptBridge.eval("window.__ack||''", true)) != name_:
		await get_tree().create_timer(0.1).timeout

func _save(what: String, wait := 0.7) -> void:
	await get_tree().create_timer(wait).timeout
	await _signal(what)

func coach_none() -> void:
	CoachCard.open(self, [], "discussion_fractions", func(): pass, func(): pass)
	await _save("coach_none", 2.4)

func coach_same() -> void:
	var m: Array = []
	for i in 8:
		m.append({"turn": i + 1, "tag": "elicit", "targets": true, "student": "Noah", "fit": "advance", "path": "Diagnose, then press"})
	CoachCard.open(self, m, "discussion_fractions", func(): pass, func(): pass)
	await _save("coach_same", 2.4)

func _talk(scenario: String, pid: String) -> Control:
	Game.current_scenario_id = scenario
	Game.start_lesson(scenario, 120.0)
	var e: Control = load("res://scenes/encounter/Encounter.tscn").instantiate()
	add_child(e)
	e.setup({"persona_id": pid, "display_name": pid})
	await get_tree().create_timer(0.8).timeout
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	return e

func talk_long() -> void:
	var e := await _talk("discussion_fractions", "noah_g5_fractions")
	Juice.skip_beats(e)
	e._hold_text = false
	e._set_result("On a path that works: Diagnose, then press  ·  Engagement +6")
	e._set_coach("Coach Vee: " + str(LONG[GameState.settings["language"]]))
	await _save("talk_long")

## The longest replies the AI is allowed, with items on screen: nothing may be cut.
func talk_huge() -> void:
	GameState.equipped_items = ["breathing_reset", "noticing_lens"]
	for i in GameState.equipped_items:
		GameState.inventory[i] = 2
	var e := await _talk("discussion_fractions", "noah_g5_fractions")
	Juice.skip_beats(e)
	e._hold_text = false
	var say := {"en": "Um, so I cut the bar into eight pieces and the other one into four, and there are more pieces in the eighths one, so I thought eighths had to win, but now that I look at them side by side one piece of the fourths is kind of longer. Is that weird?",
		"ko": "음, 그러니까 막대를 여덟 조각으로 자르고 다른 건 네 조각으로 잘랐는데, 8분의 1 쪽이 조각이 더 많으니까 당연히 이길 줄 알았거든요. 그런데 나란히 놓고 보니까 4분의 1 한 조각이 좀 더 길어 보여요. 이거 이상한 거예요?"}
	e._set_dialogue("Noah: \"%s\"" % say[GameState.settings["language"]])
	e._set_coach("Coach Vee: " + str(LONG[GameState.settings["language"]]))
	await _save("talk_huge")

func talk_decimals() -> void:
	await _talk("custom_comparing_decimals", "noah_g5_fractions")
	await _save("talk_decimals")

func talk_fractions() -> void:
	await _talk("discussion_fractions", "noah_g5_fractions")
	await _save("talk_fractions")

func talk_reading() -> void:
	await _talk("reading_main_idea", "sam_withdrawn")
	await _save("talk_reading")

func talk_science() -> void:
	await _talk("science_force_motion", "sam_withdrawn")
	await _save("talk_science")

func _room() -> Node2D:
	Game.current_scenario_id = "discussion_fractions"
	Game.clear_lesson()
	var r: Node2D = load("res://scenes/overworld/Overworld.tscn").instantiate()
	add_child(r)
	await get_tree().create_timer(0.6).timeout
	return r

func room_desk() -> void:
	var r := await _room()
	var best := Vector2i(-1, -1)          # a free tile straight behind a desk with someone at it
	for t in r._npcs:
		var up: Vector2i = t + Vector2i(0, -1)
		if r.is_walkable(up) and (best.x < 0 or str(r._npcs[t]["display_name"]) == "Priya"):
			best = up
	r._player.position = Vector2(best * r.TILE)
	r._player.facing = Vector2i(0, 1)
	await _save("room_desk")

func room_touch() -> void:
	var ev := InputEventScreenTouch.new()
	ev.pressed = true
	ev.position = Vector2(5, 5)
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var r := await _room()
	for t in r._npcs:
		if r.is_walkable(t + Vector2i(0, 1)):
			r._player.position = Vector2((t + Vector2i(0, 1)) * r.TILE)
			r._player.facing = Vector2i(0, -1)
			break
	await _save("room_touch")

func hub_touch() -> void:
	var ev := InputEventScreenTouch.new()
	ev.pressed = true
	ev.position = Vector2(5, 5)
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	add_child(load("res://scenes/ui/Hub.tscn").instantiate())
	await _save("hub_touch")

func lecture_end() -> void:
	Game.current_scenario_id = "lecture_fractions"
	var l: Control = load("res://scenes/encounter/LectureScene.tscn").instantiate()
	add_child(l)
	l.setup({"scenario": preload("res://scripts/Cast.gd").scenario("lecture_fractions")})
	await get_tree().create_timer(0.4).timeout
	for m in ["present", "poll", "present", "poll", "present", "poll", "present", "poll", "present", "poll", "present", "poll", "present", "poll", "present", "poll", "present", "poll"]:
		if not l._over:
			l._on_move(m)
	await _save("lecture_end", 2.2)

# --- the new edition -----------------------------------------------------------------------------

func _new_talk(scenario := "discussion_fractions", pid := "noah_g5_fractions") -> Control:
	load("res://scripts/Edition.gd").force(true)
	Game.current_scenario_id = scenario
	Game.start_lesson(scenario, 360.0)
	var e: Control = load("res://scenes/encounter/Encounter.tscn").instantiate()
	add_child(e)
	e.setup({"persona_id": pid, "display_name": pid})
	await get_tree().create_timer(0.8).timeout
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	return e

func _play(e: Control, tag: String, typed := "") -> void:
	Juice.skip_beats(e)
	if e._notice_panel != null and e._notice_panel.visible:
		e._on_notice("confused")
	e._ready_at_ms = Time.get_ticks_msec() - 5000
	if typed != "":
		e._on_type_submit(typed)
	else:
		e._on_move(tag)
	for i in 6:
		await get_tree().process_frame
	e._think_t0 -= 60000
	for i in 3:
		await get_tree().process_frame
	Juice.skip_beats(e)

func ed_talk() -> void:
	await _new_talk()
	await _save("ed_talk")

func ed_talk_two() -> void:
	var e := await _new_talk("independent_fractions", "marcus_volatile")
	await _play(e, "revoice")
	await _save("ed_talk_two", 1.4)

func ed_talk_huge() -> void:
	GameState.equipped_items = ["breathing_reset", "noticing_lens", "lesson_map", "wait_meter_pin"]
	for i in GameState.equipped_items:
		GameState.inventory[i] = 2
	var e := await _new_talk()
	Juice.skip_beats(e)
	e._hold_text = false
	e._set_dialogue("Noah: \"%s\"" % ("Um, so I cut the bar into eight pieces and the other one into four, and there are more pieces in the eighths one, so I thought eighths had to win, but now that I look at them side by side one piece of the fourths is kind of longer. Is that weird?" if GameState.settings["language"] == "en" else "음, 그러니까 막대를 여덟 조각으로 자르고 다른 건 네 조각으로 잘랐는데, 8분의 1 쪽이 조각이 더 많으니까 당연히 이길 줄 알았거든요. 그런데 나란히 놓고 보니까 4분의 1 한 조각이 좀 더 길어 보여요. 이거 이상한 거예요?"))
	e._set_coach("Coach Vee: " + str(LONG[GameState.settings["language"]]))
	await _save("ed_talk_huge")

func ed_close() -> void:
	var e := await _new_talk()
	e._ed.paper.hold_closer(true)
	await _save("ed_close")

func ed_type() -> void:
	var e := await _new_talk()
	e._toggle_input_mode()
	await _save("ed_type")

func ed_mic() -> void:
	var e := await _new_talk()
	e._toggle_input_mode()
	e._ed.voice._ask()
	await _save("ed_mic")

func ed_heard() -> void:
	var e := await _new_talk()
	e._toggle_input_mode()
	GameState.settings["voice_consent"] = true
	e._ed.voice._write("so you cut one bar into eight pieces and the other into four pieces can you show me which piece is longer and tell me how you know" if GameState.settings["language"] == "en" else "막대 하나는 여덟 조각으로 자르고 다른 하나는 네 조각으로 잘랐구나 어느 조각이 더 긴지 보여 주고 어떻게 알았는지 말해 줄래")
	e._ed.voice._show("heard")
	await _save("ed_heard")

func ed_line() -> void:
	var e := await _new_talk("custom_comparing_decimals")
	e._open_mat()
	e._mat.put(0, 0.45)
	e._mat.put(1, 0.5)
	await _save("ed_line")

func _some_turns() -> Control:
	var e := await _new_talk()
	await _play(e, "elicit")
	await _play(e, "elicit")
	await _play(e, "", "Good job, how did you get that?" if GameState.settings["language"] == "en" else "잘했어, 그건 어떻게 알았어?")
	await _play(e, "extend")
	await _play(e, "tell")
	return e

func ed_review() -> void:
	var e := await _some_turns()
	e._ed.leave()
	await _save("ed_review")

func ed_again() -> void:
	var e := await _some_turns()
	e._ed.leave()
	e._layer.get_node("TalkReview").replay(4)
	await _save("ed_again")

func ed_compare() -> void:
	var e := await _some_turns()
	e._ed.leave()
	var r: Control = e._layer.get_node("TalkReview")
	r.replay(4)
	r._replay.choose("revoice", "")
	await _save("ed_compare")

func ed_card() -> void:
	var e := await _new_talk()
	e._turns = 30
	e.understanding = 0.72
	for t in ["elicit", "extend", "revoice"]:
		if not e._resolved:
			await _play(e, t)
	await _save("ed_card", 5.5)

func ed_bell() -> void:
	var e := await _new_talk()
	await _play(e, "elicit")
	e._ed.clock.tick(9999.0)
	await _save("ed_bell")

func ed_hub() -> void:
	load("res://scripts/Edition.gd").force(true)
	add_child(load("res://scenes/ui/Hub.tscn").instantiate())
	await _save("ed_hub")

func ed_login() -> void:
	load("res://scripts/Edition.gd").force(true)
	add_child(load("res://scenes/ui/Login.tscn").instantiate())
	await _save("ed_login", 2.5)

func ed_gym() -> void:
	load("res://scripts/Edition.gd").force(true)
	Game.current_scenario_id = "gym_capstone"
	var y: Control = load("res://scenes/encounter/GymEncounter.tscn").instantiate()
	add_child(y)
	y.setup({"scenario": preload("res://scripts/Cast.gd").scenario("gym_capstone")})
	await _save("ed_gym")
	y._show_complete_panel(false, 2, {}, {})
	await get_tree().create_timer(6.0).timeout
	await _save("ed_gym_card")
	load("res://scenes/new_edition/NeedsList.gd").open(y._layer, y.students.map(func(s): return {"name": s["name"], "need": s["target_label"], "reached": s["resolved"]}))
	await _save("ed_needs")

## Every paper of a mission at once, first as handed in, then after they worked it out.
func ed_papers() -> void:
	load("res://scripts/Edition.gd").force(true)
	var Cast = preload("res://scripts/Cast.gd")
	var Paper = load("res://scenes/new_edition/StudentPaper.gd")
	for id in ["discussion_fractions", "independent_fractions", "culturally_responsive_intro", "custom_comparing_decimals", "reading_main_idea"]:
		for later in [false, true]:
			var all := Control.new()
			add_child(all)
			var cfg: Dictionary = Cast.scenario(id)
			var i := 0
			for seat in cfg["roster"]:
				var p: Control = Paper.new()
				all.add_child(p)
				p.show_work(Paper.for_child(id, str(seat["id"]), Cast.persona(cfg, str(seat["id"]))), Rect2(8 + (i % 3) * 316, 4 + (i / 3) * 178, 288, 174))
				if later:
					p.show_then()
				i += 1
			await _save("paper_%s_%d" % [id, int(later)], 0.3)
			all.queue_free()
