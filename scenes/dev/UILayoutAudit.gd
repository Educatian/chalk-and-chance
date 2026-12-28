extends Node

const VIEW := Rect2(Vector2.ZERO, Vector2(960, 540))
const INTERACTIVE := ["Button", "LineEdit", "TextEdit", "ScrollContainer"]

var _issues: Array = []

func _ready() -> void:
	# Audit the 960x540 design space regardless of the host window shape (stretch aspect is "expand").
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	LLMClient.use_stub = true
	TTSClient.enabled = false
	await _run_suite("normal", false)
	await _run_suite("large text", true)
	# Korean: the same screens, laid out with Korean text; English left on screen is listed.
	GameState.set_language("ko")
	_korean = true
	await _run_suite("korean", false)
	_korean = false
	GameState.set_language("en")
	var left := _english_left.keys()
	left.sort()
	print("KOREAN LEFTOVER %d string(s)" % left.size())
	for t in left:
		print("KOREAN LEFTOVER | %s | %s" % [t, _english_left[t]])

	if _issues.is_empty():
		print("UIAUDIT PASS")
	else:
		print("UIAUDIT FAIL %d issue(s)" % _issues.size())
		for i in _issues:
			print(i)
	get_tree().quit()

var _korean := false
var _english_left: Dictionary = {}   # visible English in the Korean pass: text -> where
const _EN_OK := ["XP", "Lv", "OK", "S", "A", "B", "C", "D", "Chalk & Chance", "CHALK & CHANCE"]

func _note_english(label: String, c: Control) -> void:
	var t := ""
	if c is Label:
		t = (c as Label).text
	elif c is Button:
		t = (c as Button).text
	else:
		return
	var shown := c.atr(t) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else t
	var re := RegEx.new()
	re.compile("[A-Za-z]{3,}")
	var m := re.search(shown)
	if m == null or shown.strip_edges() in _EN_OK:
		return
	_english_left[shown.strip_edges().left(90)] = label

const _EN_NAMES := ["Noah", "Talia", "Mei-Lin", "Deshawn", "Diego", "Jordan", "Marcus", "Priya", "Riley", "Sam"]

## Korean screens: no English student names, no Latin letters glued to Hangul
## ("도달s"), no '.턴' debris from a template split in the wrong place.
func _korean_text_issues(label: String, c: Control) -> void:
	var t := ""
	if c is Label:
		t = (c as Label).text
	elif c is Button:
		t = (c as Button).text
	else:
		return
	var shown := c.atr(t) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else t
	for n in _EN_NAMES:
		var rn := RegEx.new()
		rn.compile("\\b%s\\b" % n)
		if rn.search(shown) != null:
			_issues.append("%s English student name '%s' on a Korean screen: %s" % [label, n, shown.left(70)])
	var glue := RegEx.new()
	glue.compile("[\\x{AC00}-\\x{D7A3}][a-z]|[a-z][\\x{AC00}-\\x{D7A3}]")   # "XP를" is fine, "도달s" is not
	if glue.search(shown) != null:
		_issues.append("%s Latin glued to Hangul: %s" % [label, shown.left(70)])
	if shown.contains(".턴") or shown.contains(".번"):
		_issues.append("%s template debris: %s" % [label, shown.left(70)])

func _run_suite(prefix: String, large_text: bool) -> void:
	GameState.settings["large_text"] = large_text
	GameState.settings["text_reveal"] = "instant"
	GameState.settings["reduced_motion"] = true
	GameState.badges = []
	GameState.attempts = {}
	GameState.relationships = {}
	GameState.teacher_xp = 260
	GameState.teacher_level = 2
	GameState.upgrade_points = 1
	for it in ["breathing_reset", "quiet_signal", "noticing_lens", "wait_meter_pin"]:   # a full bag: the item row once lay on "Leave"
		GameState.inventory[it] = 2
		GameState.equip_item(it)
	GameState.leaderboard_records = [
		{"rank": "A", "score": 236, "title": "Intro to Fractions", "detail": "Comp 85%  Attention 91%  Progress 100%", "level_up": true,
			"coach_focus": "Formative check 46%", "coach_next": "Practice: Formative 46% -> Check before presenting again",
			"evidence_trace": "Present>Restraint+ | Check>Formative+",
			"evidence_trace_steps": [
				{"turn": 1, "move": "Present", "construct": "Restraint", "outcome": "evidence gained", "signal": "fit signal: the move matched the learning need", "reaction": "Class stayed with the chunk.", "meter": "Progress 42% | Attention 88%"},
				{"turn": 2, "move": "Check", "construct": "Formative", "outcome": "evidence gained", "signal": "confusion surfaced: misconception is now teachable", "reaction": "Two students named the unit split.", "meter": "Progress 70% | Attention 91%"},
			]},
		{"rank": "B", "score": 196, "title": "Comparing Decimals", "detail": "Objectives 2/2  Attention 78%  Engaged 6/6", "level_up": false},
	]
	_seed_competencies()
	Game.clear_lesson()

	await _audit_scene("%s Login" % prefix, load("res://scenes/ui/Login.tscn").instantiate())
	await _audit_hub(prefix)
	await _audit_scene("%s ImportLesson" % prefix, load("res://scenes/ui/ImportLesson.tscn").instantiate())
	await _audit_preview(prefix)
	await _audit_encounter(prefix)
	await _audit_lecture(prefix)
	await _audit_gym(prefix)
	await _audit_group_checkin(prefix)
	await _audit_overworld_debrief(prefix)

func _audit_hub(prefix: String) -> void:
	var sc: Node = load("res://scenes/ui/Hub.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	_scan("%s Hub" % prefix, sc)
	await _scan_hub_overlay(sc, "%s Hub briefing" % prefix, func(): sc._open_mission_briefing("lecture_fractions"), "MissionBriefingOverlay")
	await _scan_hub_overlay(sc, "%s Hub evidence" % prefix, func(): sc._open_evidence_journal(), "EvidenceJournalOverlay")
	await _scan_leaderboard_reports(sc, prefix)
	await _scan_hub_overlay(sc, "%s Hub settings" % prefix, func(): sc._open_settings(), "SettingsOverlay")
	await _scan_hub_overlay(sc, "%s Hub upgrades" % prefix, func(): sc._open_upgrades(), "UpgradeOverlay")
	await _scan_hub_overlay(sc, "%s Hub items" % prefix, func(): sc._open_items(), "ItemsOverlay")
	GameState.upgrade_points = 0
	await _scan_hub_overlay(sc, "%s Hub no-upgrade notice" % prefix, func(): sc._open_upgrades_or_explain(), "NoticeOverlay")
	await _scan_hub_overlay(sc, "%s Hub locked-mission notice" % prefix, func(): sc._open_locked_mission_notice("group_work_fractions", _json("res://data/scenarios/group_work_fractions.json")), "NoticeOverlay")
	sc.queue_free()
	await get_tree().process_frame

func _scan_hub_overlay(sc: Node, label: String, opener: Callable, overlay_name: String) -> void:
	opener.call()
	await get_tree().process_frame
	var overlay := sc.get_node_or_null(overlay_name)
	if overlay != null:
		_scan(label, overlay)
		overlay.queue_free()
	await get_tree().process_frame

func _scan_leaderboard_reports(sc: Node, prefix: String) -> void:
	sc._open_leaderboard()
	await get_tree().process_frame
	var board := sc.get_node_or_null("LeaderboardOverlay")
	if board == null:
		_issues.append("%s Hub leaderboard missing overlay" % prefix)
		return
	_scan("%s Hub leaderboard" % prefix, board)
	await _scan_button_overlay(sc, board, "%s Hub trace detail" % prefix, "Trace", "TraceDetailOverlay")
	await _scan_button_overlay(sc, board, "%s Hub quality report" % prefix, "Quality", "QualityReportOverlay")
	await _scan_button_overlay(sc, board, "%s Hub TeacherSim delta" % prefix, "TeacherSim", "TeacherSimDeltaOverlay")
	await _scan_button_overlay(sc, board, "%s Hub cloud log" % prefix, "Cloud Log", "CloudLogOverlay")
	# The Class button is instructor-only (FeelCheck covers who sees it); lay out the
	# dashboard itself by opening it directly, offline, without signing anyone in.
	sc._open_class_dashboard()
	await get_tree().process_frame
	var dash := sc.get_node_or_null("ClassDashboardOverlay")
	if dash == null:
		_issues.append("%s Hub class dashboard missing overlay" % prefix)
	else:
		_scan("%s Hub class dashboard" % prefix, dash)
		dash.queue_free()
	board.queue_free()
	await get_tree().process_frame

func _scan_button_overlay(sc: Node, button_root: Node, label: String, button_text: String, overlay_name: String) -> void:
	if not _press_button_with_text(button_root, button_text):
		_issues.append("%s button not found: %s" % [label, button_text])
		return
	await get_tree().process_frame
	var overlay := sc.get_node_or_null(overlay_name)
	if overlay == null:
		_issues.append("%s overlay missing: %s" % [label, overlay_name])
		return
	_scan(label, overlay)
	overlay.queue_free()
	await get_tree().process_frame

func _press_button_with_text(root: Node, text: String) -> bool:
	if root is Button and (root as Button).text == text:
		(root as Button).pressed.emit()
		return true
	for child in root.get_children():
		if _press_button_with_text(child, text):
			return true
	return false

func _audit_preview(prefix: String) -> void:
	var sc: Node = load("res://scenes/ui/PreviewScenario.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	var cfg := _json("res://data/scenarios/reading_main_idea.json")
	sc.setup({"scenario": cfg})
	await get_tree().process_frame
	_scan("%s PreviewScenario" % prefix, sc)
	sc.queue_free()
	await get_tree().process_frame

func _audit_encounter(prefix: String) -> void:
	Game.current_scenario_id = "discussion_fractions"
	var sc: Node = load("res://scenes/encounter/Encounter.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	sc.setup({"persona_id": "noah_g5_fractions", "display_name": "Noah"})
	await get_tree().process_frame
	_scan("%s Encounter notice" % prefix, sc)   # B2 strip over the move row
	_notice(sc)
	await get_tree().process_frame
	_scan("%s Encounter menu" % prefix, sc)
	sc._toggle_input_mode()
	await get_tree().process_frame
	_scan("%s Encounter type" % prefix, sc)
	sc._toggle_input_mode()
	for m in ["elicit", "extend", "elicit", "wait", "extend", "elicit", "revoice", "elicit", "extend"]:
		if sc._resolved:
			break
		_notice(sc)
		sc._ready_at_ms -= 2000   # as if the answer had landed (B1 WT-II)
		sc._on_move(m)
		for i in range(6):
			await get_tree().process_frame
		if sc._thinking:
			sc._end_thinking(false)   # fast-forward the student's think time (B1 WT-I)
			for i in range(6):
				await get_tree().process_frame
	await get_tree().process_frame
	if sc._resolved:
		_scan("%s Encounter completion" % prefix, sc)
	else:
		_issues.append("%s Encounter completion did not resolve during UI audit" % prefix)
	sc.queue_free()
	await get_tree().process_frame

func _audit_lecture(prefix: String) -> void:
	Game.current_scenario_id = "lecture_fractions"
	var sc: Node = load("res://scenes/encounter/LectureScene.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	sc.setup({"scenario": _json("res://data/scenarios/lecture_fractions.json")})
	await get_tree().process_frame
	_scan("%s Lecture menu" % prefix, sc)
	sc._dialogue.text = _pname("noah_g5_fractions") + ": \"I think the denominator names the equal parts, but I am still mixing it up when the picture changes.\""
	await get_tree().process_frame
	_scan("%s Lecture long dialogue" % prefix, sc)
	sc._toggle_input_mode()
	await get_tree().process_frame
	_scan("%s Lecture type" % prefix, sc)
	sc.progress = 100.0
	sc.comprehension = 86.0
	sc.attention = 82.0
	sc.composure = 88.0
	sc._finish(true)
	await get_tree().process_frame
	_scan("%s Lecture completion" % prefix, sc)
	sc.queue_free()
	await get_tree().process_frame

func _audit_gym(prefix: String) -> void:
	Game.current_scenario_id = "gym_capstone"
	var sc: Node = load("res://scenes/encounter/GymEncounter.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	sc.setup({"scenario": _json("res://data/scenarios/gym_capstone.json")})
	await get_tree().process_frame
	_scan("%s Gym menu" % prefix, sc)
	sc._dialogue.text = _pname("priya_quiet") + ": \"I can explain my fraction if I get a second, but everyone is moving on before I finish the whole idea.\""
	await get_tree().process_frame
	_scan("%s Gym long dialogue" % prefix, sc)
	sc._toggle_input_mode()
	await get_tree().process_frame
	_scan("%s Gym type" % prefix, sc)
	for s in sc.students:
		s["resolved"] = true
		s["u"] = 0.88
	sc.composure = 84.0
	sc.order = 82.0
	sc._finish(true)
	await get_tree().process_frame
	_scan("%s Gym completion" % prefix, sc)
	sc.queue_free()
	await get_tree().process_frame

func _audit_group_checkin(prefix: String) -> void:
	var sc: Node = load("res://scenes/encounter/GroupCheckIn.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	sc.setup({"scenario_context": {"id": "group_work_fractions", "title": "Group Investigation", "badge": "balance"}})
	await get_tree().process_frame
	_scan("%s GroupCheckIn" % prefix, sc)
	sc._dialogue.text = _pname("talia_dominator") + ": \"We all agree that eighths are bigger because eight is bigger than four, but " + _pname("sam_withdrawn") + " has another idea and is not getting airtime.\""
	await get_tree().process_frame
	_scan("%s GroupCheckIn long dialogue" % prefix, sc)
	sc.understanding = 0.82
	sc.participation = 0.78
	sc.revealed = true
	sc._check_win()
	await get_tree().process_frame
	_scan("%s GroupCheckIn completion" % prefix, sc)
	sc.queue_free()
	await get_tree().process_frame

func _audit_overworld_debrief(prefix: String) -> void:
	Game.clear_lesson()
	Game.current_scenario_id = "independent_fractions"
	var sc: Node = load("res://scenes/overworld/Overworld.tscn").instantiate()
	add_child(sc)
	await get_tree().process_frame
	await get_tree().process_frame
	_scan("%s Overworld independent" % prefix, sc)
	for i in range(sc.INTERRUPTS.size()):   # every interrupt card, ladder cards included
		sc._trigger_interrupt(i)
		await get_tree().process_frame
		_scan("%s Overworld interrupt %d" % [prefix, i], sc._overlay)
		var shown: Array = sc._overlay.get_meta("who_names", []) if sc._overlay.has_meta("who_names") else []
		for b in sc._overlay.find_children("*", "Button", true, false):
			for st in sc._npcs.keys():
				var nm := str(sc._npcs[st].get("display_name", ""))
				if nm != "" and (b as Button).text.contains(nm) and not nm in shown:
					_issues.append("%s interrupt %d option names %s who is not on the card" % [prefix, i, nm])
		sc._close_overlay()
		await get_tree().process_frame
	_prepare_overworld_clear(sc)
	sc._end_lesson()
	await get_tree().process_frame
	_scan("%s Overworld reflection" % prefix, sc._overlay)
	sc._on_reflect({"_reflect": "worked"})
	await get_tree().process_frame
	_scan("%s Overworld debrief" % prefix, sc._overlay)
	sc.queue_free()
	Game.clear_lesson()
	await get_tree().process_frame

func _prepare_overworld_clear(sc: Node) -> void:
	sc._composure = 92.0
	sc._disruptions = 0
	for st in sc._npcs.keys():
		sc._npcs[st]["offtask"] = 0.0
		Game.note_visit(str(sc._npcs[st].get("persona_id", "")))
		Game.note_voiced(str(sc._npcs[st].get("persona_id", "")))
	if sc._objective_label != null:
		sc._objective_label.text = sc._objectives_status(100.0)
	if sc._attention_fill != null:
		sc._attention_fill.size = Vector2(216.0, 12.0)
	if sc._composure_fill != null:
		sc._composure_fill.size = Vector2(156.0 * sc._composure / GameState.max_composure(), 10.0)

func _audit_scene(label: String, sc: Node) -> void:
	add_child(sc)
	await get_tree().process_frame
	_scan(label, sc)
	sc.queue_free()
	await get_tree().process_frame

func _json(path: String) -> Dictionary:
	# Same as the game: the current language overlay applies (the Korean pass sees Korean).
	var loc = load("res://scripts/Content.gd").json(path)
	if typeof(loc) == TYPE_DICTIONARY:
		return loc
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _seed_competencies() -> void:
	for s in Competency.SKILLS:
		Competency.theta[s] = 0.0
		Competency.n[s] = 0.0
	var sample := {
		"wait_time": {"theta": 1.05, "n": 9.0},
		"elicit_reasoning": {"theta": 0.72, "n": 7.0},
		"revoicing": {"theta": 0.44, "n": 6.0},
		"behavior_mgmt": {"theta": 0.18, "n": 5.0},
		"formative_check": {"theta": -0.15, "n": 4.0},
		"funds_of_knowledge": {"theta": -0.42, "n": 3.0},
	}
	for k in sample.keys():
		Competency.theta[k] = float(sample[k]["theta"])
		Competency.n[k] = float(sample[k]["n"])

func _scan(label: String, root: Node) -> void:
	var controls := _visible_controls(root)
	for c in controls:
		if c is TextureRect:
			continue
		var r := _rect(c)
		if r.size.x <= 0.5 or r.size.y <= 0.5:
			continue
		if not _inside_scroll(c) and not VIEW.encloses(r):
			_issues.append("%s clipped: %s %s" % [label, _node_name(c), str(r)])
		_scan_text_fit(label, c)
		_scan_pixel_sentence(label, c)
		if _korean:
			_note_english(label, c)
			_korean_text_issues(label, c)
	var interactives := controls.filter(func(c): return _is_interactive(c) and (not _inside_scroll(c) or _visible_in_scroll(c)))
	for i in range(interactives.size()):
		for j in range(i + 1, interactives.size()):
			var a: Control = interactives[i]
			var b: Control = interactives[j]
			if _ancestor_related(a, b):
				continue
			var ar := _rect(a)
			var br := _rect(b)
			if ar.intersects(br):
				var area := ar.intersection(br).get_area()
				if area > 24.0:
					_issues.append("%s overlap: %s %s with %s %s" % [label, _node_name(a), str(ar), _node_name(b), str(br)])
	var labels := controls.filter(func(c): return c is Label and (not _inside_scroll(c) or _visible_in_scroll(c)))
	for lc in labels:
		var l: Label = lc
		if l.text.strip_edges() == "" or _under_interactive(l):
			continue
		var lr := _label_text_rect(l)
		if lr.size.x <= 0.5 or lr.size.y <= 0.5:
			continue
		for ic in interactives:
			var target: Control = ic
			if _ancestor_related(l, target):
				continue
			if not _draws_after(target, l):
				continue
			var tr := _rect(target)
			if lr.intersects(tr):
				var hit := lr.intersection(tr)
				var text_area := hit.get_area()
				if text_area > 18.0 and hit.size.x > 3.0 and hit.size.y > 3.0:
					_issues.append("%s text occluded: %s %s by %s %s text=%s" % [label, _node_name(l), str(lr), _node_name(target), str(tr), _quote_text(l.text)])

func _scan_text_fit(label: String, c: Control) -> void:
	if c is Button:
		var b: Button = c
		if b.text.strip_edges() != "":
			var bmin := b.get_combined_minimum_size()
			var br := b.get_global_rect()
			if bmin.x > br.size.x + 2.0 or bmin.y > br.size.y + 2.0:
				_issues.append("%s button text overflow: %s min=%s rect=%s text=%s" % [label, _node_name(b), str(bmin), str(br), _quote_text(b.text)])
	if not (c is Label):
		return
	var l: Label = c
	if l.text.strip_edges() == "":
		return
	if l.has_method("get_line_count") and l.has_method("get_visible_line_count"):
		var lines := int(l.call("get_line_count"))
		var visible := int(l.call("get_visible_line_count"))
		if visible > 0 and lines > visible and not _intentional_short_clip(l):
			_issues.append("%s text clipped: %s lines=%d visible=%d text=%s" % [label, _node_name(l), lines, visible, _quote_text(l.text)])
			return
	var min_size := l.get_combined_minimum_size()
	var r := l.get_global_rect()
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF and min_size.x > r.size.x + 2.0 and not _intentional_short_clip(l):
		_issues.append("%s text overflow: %s min=%s rect=%s text=%s" % [label, _node_name(l), str(min_size), str(r), _quote_text(l.text)])
	_scan_container_padding(label, l)

func _scan_container_padding(label: String, l: Label) -> void:
	if not l.has_meta("qa_container_rect") or not l.has_meta("qa_text_rect"):
		return
	var container: Rect2 = l.get_meta("qa_container_rect")
	var authored_text: Rect2 = l.get_meta("qa_text_rect")
	var min_padding := float(l.get_meta("qa_min_padding", 4.0))
	if authored_text.size.x <= 0.0 or authored_text.size.y <= 0.0:
		return
	var scale_x := l.position.x / authored_text.position.x if authored_text.position.x != 0.0 else l.size.x / authored_text.size.x
	var scale_y := l.position.y / authored_text.position.y if authored_text.position.y != 0.0 else l.size.y / authored_text.size.y
	var scale := maxf(1.0, minf(scale_x, scale_y))
	var actual_container := Rect2(container.position * scale, container.size * scale)
	var actual_text := Rect2(l.position, l.size)
	var inset := actual_container.grow(-min_padding * scale)
	if not inset.encloses(actual_text):
		_issues.append("%s dialogue padding tight: %s container=%s text=%s min_pad=%.1f" % [label, _node_name(l), str(actual_container), str(actual_text), min_padding * scale])

func _intentional_short_clip(l: Label) -> bool:
	if not l.clip_text:
		return false
	var t := l.text.strip_edges()
	return t.ends_with("...") or t.length() <= 18

func _quote_text(text: String) -> String:
	return "\"%s\"" % _truncate_for_audit(text.replace("\n", " "), 80)

func _truncate_for_audit(text: String, max_len: int) -> String:
	if text.length() <= max_len:
		return text
	return text.substr(0, max_len - 3) + "..."

func _visible_controls(root: Node) -> Array:
	var out: Array = []
	_walk(root, out)
	return out

func _walk(n: Node, out: Array) -> void:
	if n is Control:
		var c: Control = n
		if not c.visible or c.modulate.a == 0.0 and _is_overlay(c):      # an ending still playing: its card is not up yet
			return
		if c.name != "DebriefDim":          # the dark behind a card reaches past the page on purpose
			out.append(c)
	for ch in n.get_children():
		_walk(ch, out)

func _is_overlay(c: Control) -> bool:
	return c.name == "GymComplete"

func _rect(c: Control) -> Rect2:
	return c.get_global_rect()

func _label_text_rect(l: Label) -> Rect2:
	var r := l.get_global_rect()
	var min_size := l.get_combined_minimum_size()
	var text_size := r.size
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		text_size = Vector2(min_size.x, maxf(r.size.y, min_size.y))
	elif r.size.x <= 0.5 or r.size.y <= 0.5:
		text_size = min_size
	return Rect2(r.position, text_size).grow(-1.0)

func _is_interactive(c: Control) -> bool:
	for cls in INTERACTIVE:
		if c.is_class(cls):
			return true
	return false

func _ancestor_related(a: Node, b: Node) -> bool:
	return a.is_ancestor_of(b) or b.is_ancestor_of(a)

func _under_interactive(c: Node) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is Control and _is_interactive(p as Control):
			return true
		p = p.get_parent()
	return false

func _draws_after(a: Control, b: Control) -> bool:
	if a.z_index != b.z_index:
		return a.z_index > b.z_index
	var common := _common_parent(a, b)
	if common == null:
		return true
	var abranch := _branch_under(common, a)
	var bbranch := _branch_under(common, b)
	if abranch == null or bbranch == null or abranch == bbranch:
		return true
	return abranch.get_index() > bbranch.get_index()

func _common_parent(a: Node, b: Node) -> Node:
	var p := a
	while p != null:
		if p == b or p.is_ancestor_of(b):
			return p
		p = p.get_parent()
	return null

func _branch_under(parent: Node, child: Node) -> Node:
	var n := child
	var p := child.get_parent()
	while p != null and p != parent:
		n = p
		p = p.get_parent()
	return n if p == parent else null

func _inside_scroll(c: Node) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func _visible_in_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			var sr := (p as ScrollContainer).get_global_rect()
			var cr := c.get_global_rect()
			return sr.intersects(cr) and sr.intersection(cr).get_area() > 24.0
		p = p.get_parent()
	return true

func _node_name(c: Control) -> String:
	return "%s(%s)" % [c.name, c.get_class()]

## B2: answer the noticing strip like a player would, so moves are not blocked.
func _notice(enc: Node) -> void:
	if enc._notice_panel != null and enc._notice_panel.visible:
		enc._on_notice("confused")

## The pixel face is for titles, names and numbers; a sentence (4+ words with sentence
## punctuation) in it is an issue.
func _scan_pixel_sentence(label: String, c: Control) -> void:
	var t := ""
	if c is Label:
		t = (c as Label).text
	elif c is Button:
		t = (c as Button).text
	else:
		return
	var tt := t.strip_edges()
	var sentence := tt.ends_with(".") or tt.ends_with("?") or tt.ends_with("!") or tt.contains(". ")
	if tt.split(" ", false).size() < 4 or not sentence:   # titles and names may stay pixel
		return
	var f := c.get_theme_font("font")
	if f != null and str(f.resource_path).contains("Galmuri") and c.name != &"Tagline":      # the first page: one short line, in its art's own lettering
		_issues.append("%s pixel-face sentence: %s \"%s\"" % [label, _node_name(c), t.left(60)])

## A student's name as the game shows it in the current language (fixtures use it too).
func _pname(pid: String) -> String:
	var d = load("res://scripts/Content.gd").json("res://data/persona_library/%s.json" % pid)
	return str(d.get("display_name", pid)) if typeof(d) == TYPE_DICTIONARY else pid
