extends Node
## Keyboard focus on any page: Tab always reaches something, and while a card lies over the page neither
## Tab nor the arrows can slip to the buttons underneath it. A mouse or a finger is not affected.
const TABS := ["ui_focus_next", "ui_focus_prev"]
const CARDS := ["ResultsCard", "BellCard", "NeedsList", "MomentReplay", "TalkReview"]
const ARROWS := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventJoypadButton) or not e.is_pressed():
		return
	var way := ""
	for a in TABS + ARROWS.keys():
		if e.is_action_pressed(a, true, true):
			way = a
	if way == "":
		return
	var now := get_viewport().gui_get_focus_owner()
	if way in ARROWS and (now is LineEdit or now is TextEdit or now is Range and way in ["ui_left", "ui_right"]):
		return
	var all: Array = []
	var card := _collect(get_tree().root, all)
	if card == null and SceneRouter.active_scene_name().contains("/realclass/"):
		return                                       # that mode has its own keys
	var here: Array = all.filter(func(c): return card == null or card.is_ancestor_of(c))
	if here.is_empty() or (now in here and card == null) or (card == null and way in ARROWS and not _is_menu()):
		return                                       # the ordinary way works, or the arrows walk
	get_viewport().set_input_as_handled()
	if not now in here:
		(here[0] as Control).grab_focus()
	elif way in TABS:
		here[posmod(here.find(now) + (1 if way == "ui_focus_next" else -1), here.size())].grab_focus()
	else:
		var from: Vector2 = now.get_global_rect().get_center()
		var best: Control = null
		var least := INF
		for c in here:
			var d: Vector2 = c.get_global_rect().get_center() - from
			var on: float = d.dot(ARROWS[way])
			var off: float = absf(d.dot(ARROWS[way].orthogonal()))
			if c != now and on > 4.0 and on + off * 3.0 < least and off <= on * 4.0:
				least = on + off * 3.0
				best = c
		if best != null:
			best.grab_focus()

func _is_menu() -> bool:
	var at := SceneRouter.active_scene_name()
	return at.contains("/Hub") or at.contains("/Login")

## Everything a key can choose, in page order, and the last card that lies over the page (or null).
func _collect(n: Node, out: Array) -> Node:
	var card: Node = null
	for c in n.get_children():
		if (c is CanvasItem or c is CanvasLayer) and not c.visible or c.is_queued_for_deletion():
			continue
		if c is Control:
			if c.has_meta("card") and c.get_meta("card") is bool or str(c.name) in CARDS or str(c.name).ends_with("Overlay"):
				card = c
			if c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled) and not (c is ScrollContainer or c is ScrollBar):
				out.append(c)
		var deeper := _collect(c, out)
		if deeper != null:
			card = deeper
	return card
