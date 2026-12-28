extends RefCounted
const UiText = preload("res://scripts/UiText.gd")
const InputFeel = preload("res://scripts/InputFeel.gd")

const Art = preload("res://scripts/Art.gd")
const HubUi = preload("res://scenes/ui/HubUi.gd")
const UiKit = preload("res://scripts/UiKit.gd")
const ClassRow = preload("res://scenes/encounter/ClassRow.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const Hands = preload("res://scripts/Hands.gd")
const TalkingPiece = preload("res://scenes/encounter/hands/TalkingPiece.gd")
const ReactionCue = preload("res://scenes/encounter/ReactionCue.gd")

const MOVES := [
	["Observe", "observe"], ["Probe", "probe"], ["Press", "press"],
	["Redistribute", "redistribute"], ["Move on", "move_on"],
]
## Picture and one-line hint for each move, as in a one-to-one talk.
const MOVE_LOOK := {
	"observe": ["res://assets/v3/ui/move_observe.png", "watch before you talk"],
	"probe": ["res://assets/v2/ui/move_elicit.png", "ask how they think"],
	"press": ["res://assets/v2/ui/move_extend.png", "push the idea further"],
	"redistribute": ["res://assets/v3/ui/move_share.png", "bring a quiet one in"],
	"move_on": ["res://assets/v3/ui/move_next.png", "go to the next table"],
}

static func build(host: Node, shared_concept: String, members: Array, understanding: float, participation: float, revealed: bool, on_move: Callable) -> Dictionary:
	var layer := Control.new()
	host.add_child(layer)
	# You crouch at their table: the group up close, the room behind them.
	var row: Node2D = ClassRow.new()
	host.add_child(row)
	host.move_child(row, layer.get_index())
	row.build("table", members.map(func(m): return str(m.get("persona_id", ""))), ROOM, "board")
	UiText.keep_centered(row)
	row.enter()
	plate(layer, "plate", Rect2(8, 4, 944, 34))
	var title := label(layer, title_text(shared_concept), Vector2(20, 9), 18, Color("ffd34e"))
	title.size = Vector2(900, 24)
	title.clip_text = true
	var member_box := HBoxContainer.new()     # name cards standing on the table
	member_box.position = Vector2(20, 242)
	member_box.size = Vector2(920, 26)
	member_box.alignment = BoxContainer.ALIGNMENT_CENTER
	member_box.add_theme_constant_override("separation", 0)
	member_box.set_meta("row", row)
	layer.add_child(member_box)
	populate_members(member_box, members)

	var dialogue_box := Rect2(Vector2(16, 276), Vector2(928, 72))
	var dialogue_text := Rect2(Vector2(34, 288), Vector2(892, 48))
	plate(layer, "speech", dialogue_box)
	var dbg := ColorRect.new()
	dbg.name = "DialogueBubble"
	dbg.position = dialogue_box.position
	dbg.size = dialogue_box.size
	dbg.color = Color(0, 0, 0, 0)
	dbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dbg)
	var dialogue := label(layer, "", dialogue_text.position, 15, Color("221a2c"))
	dialogue.name = "DialogueText"
	dialogue.size = dialogue_text.size
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.set_meta("qa_container_rect", dialogue_box)
	dialogue.set_meta("qa_text_rect", dialogue_text)
	dialogue.set_meta("qa_min_padding", 8.0)

	plate(layer, "plate", Rect2(16, 352, 928, 70))
	label(layer, "Group understanding", Vector2(28, 358), 12, Color("e6e2d2")).size = Vector2(170, 20)
	var u_bar := bar(layer, Vector2(206, 362), Color("5fbf6a"))
	label(layer, "Who's talking", Vector2(480, 358), 12, Color("e6e2d2")).size = Vector2(170, 20)
	var p_bar := bar(layer, Vector2(660, 362), Color("5b9be0"))
	var status_lbl := label(layer, "Status: can't tell yet. Observe or Probe to find out.", Vector2(28, 382), 12, Color("d5dedb"))
	status_lbl.custom_minimum_size = Vector2(500, 0)
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.add_theme_constant_override("line_spacing", -3)
	status_lbl.size = Vector2(500, 38)
	var reaction_cue := ReactionCue.show_group_cue(layer, null, CUE_POS, understanding, participation, revealed)

	plate(layer, "plate", Rect2(16, 426, 928, 42))
	var vee := TextureRect.new()
	vee.texture = Art.tex("res://assets/portraits/coach_vee_neutral.png")
	vee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vee.position = Vector2(22, 422)
	vee.size = Vector2(44, 46)
	vee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Crisp.on(vee)
	layer.add_child(vee)
	var coach := label(layer, "", Vector2(74, 428), 12, Color("a8d8b0"))
	coach.custom_minimum_size = Vector2(860, 0)
	coach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coach.add_theme_constant_override("line_spacing", -3)
	coach.size = Vector2(860, 38)

	var buttons := []
	var x := 16.0
	for mv in MOVES:
		var button := Button.new()
		button.text = mv[0]
		button.position = Vector2(x, 472)
		button.size = Vector2(180, HubUi.TAP)
		var look: Array = MOVE_LOOK[mv[1]]
		UiKit.style_move_button(button, UiText.fs(14), look[0], "", 0)
		var hint := label(button, look[1], Vector2(10, 38), 11, Color("5a3a26"))
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.pressed.connect(on_move.bind(mv[1]))
		button.set_meta("sfx_press", "commit")
		InputFeel.add_hotkey_badge(button, buttons.size(), 11, Vector2(6, 2))
		layer.add_child(button)
		buttons.append(button)
		x += 187
	var piece: Control = null
	if Hands.on():                               # hands on: pass the talking piece round the table
		piece = TalkingPiece.new()
		piece.row_of = func(): return member_box.get_meta("row", null)
		piece.can_pass = func(): return not (host._busy or host._done)
		piece.passed.connect(func(who):
			host.passed_to = who
			on_move.call("redistribute"))
		layer.add_child(piece)
	return {
		"title": title, "piece": piece, "layer": layer, "member_box": member_box, "status_lbl": status_lbl,
		"reaction_cue": reaction_cue, "u_bar": u_bar, "p_bar": p_bar,
		"dialogue": dialogue, "coach": coach, "buttons": buttons,
	}

static func title_text(shared_concept: String) -> String:
	return "Group check-in  -  %s" % shared_concept

const ROOM := Rect2(20, 44, 920, 238)
const CUE_POS := Vector2(540, 384)

static func populate_members(member_box: HBoxContainer, members: Array) -> void:
	for child in member_box.get_children():
		child.queue_free()
	var row: Node2D = member_box.get_meta("row", null)
	var slot := minf(210.0 if members.size() < 4 else 190.0, 920.0 / maxf(1.0, members.size()))
	if row != null and row.spots.size() == members.size():
		for i in members.size():
			row.spots[i]["pid"] = str(members[i].get("persona_id", ""))
			row.spots[i]["spr"].texture = ClassRow.portrait(row.spots[i]["pid"], "neutral")
	elif row != null and is_instance_valid(row):       # another group size: set the table again
		var fresh: Node2D = ClassRow.new()
		row.get_parent().add_child(fresh)
		row.get_parent().move_child(fresh, row.get_index())
		fresh.build("table", members.map(func(m): return str(m.get("persona_id", ""))), ROOM, "board")
		UiText.keep_centered(fresh)
		member_box.set_meta("row", fresh)
		row.queue_free()
	for member in members:
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(slot, 24)
		member_box.add_child(holder)
		var name_label := Label.new()
		name_label.text = str(member.get("name", "?"))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.custom_minimum_size = Vector2(96, 0)
		name_label.add_theme_font_size_override("font_size", UiText.fs(14))
		name_label.add_theme_color_override("font_color", Color("2a2030"))
		var card := StyleBoxFlat.new()
		card.bg_color = Color("fdf8ea")
		card.border_color = Color("221a2c")
		card.set_border_width_all(2)
		name_label.add_theme_stylebox_override("normal", card)
		holder.add_child(name_label)

static func plate(parent: Node, kind: String, r: Rect2) -> Panel:
	var p := UiKit.panel(kind)
	p.position = r.position
	p.size = r.size
	parent.add_child(p)
	return p

static func label(parent: Node, txt: String, pos: Vector2, fs: int, col: Color) -> Label:
	var out := Label.new()
	out.text = txt
	out.position = pos
	out.add_theme_font_size_override("font_size", UiText.fs(fs))
	out.add_theme_color_override("font_color", col)
	parent.add_child(out)
	return out

static func bar(parent: Node, pos: Vector2, col: Color) -> ColorRect:
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", UiKit.trough())
	bg.position = pos - Vector2(2, 2)
	bg.size = Vector2(224, 16)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var fill := ColorRect.new()
	fill.position = pos
	fill.size = Vector2(0, 12)
	fill.color = col
	parent.add_child(fill)
	return fill
