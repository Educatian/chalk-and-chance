extends RefCounted

## One lesson, move by move: what you did, whether it helped, why, and what the student did.
static func trace_detail_text(rec: Dictionary) -> String:
	var lines: Array = [t("Grade %s, %d points: %s") % [str(rec.get("rank", "-")), int(rec.get("score", 0)), load("res://scripts/UiText.gd").mission_name(str(rec.get("title", "Lesson")))]]
	var focus := practice(rec)
	if focus != "":
		lines.append(focus)
	var raw_steps = rec.get("evidence_trace_steps", [])
	var steps: Array = raw_steps if typeof(raw_steps) == TYPE_ARRAY else []
	if not steps.is_empty() and typeof(steps[0]) == TYPE_DICTIONARY and int(steps[0].get("turn", 1)) > 1:
		lines.append(t({"Group": "The last %d moves at this table:", "1:1 Encounter": "The last %d moves of this talk:"}.get(str(rec.get("mode", "")), "The last %d moves of this lesson:")) % steps.size())
	for i in steps.size():
		var step = steps[i]
		if typeof(step) != TYPE_DICTIONARY:
			continue
		lines.append("")
		var helped := str(step.get("outcome", "")) in ["worked", "evidence gained"]
		lines.append(t("Move %d  %s  ->  it helped" if helped else "Move %d  %s  ->  it didn't help yet") % [int(step.get("turn", i + 1)), t(str(step.get("move", "Move")))])
		for part in ["signal", "reaction"]:
			var said := str(step.get(part, ""))
			if said != "":
				lines.append("    " + truncate(t(said), 90))
	if steps.is_empty():
		lines.append("")
		lines.append(t("This run is too old to have turn-by-turn notes."))
	lines.append("")
	var next_step := str(rec.get("coach_next", ""))
	lines.append(t(next_step if next_step != "" else Game.evidence_practice_target(false)))
	return "\n".join(lines)

## "Next to practice: Waiting", from a record that also holds a percentage.
static func practice(rec: Dictionary) -> String:
	var focus := str(rec.get("coach_focus", ""))
	if focus == "" or focus == "Nothing yet":
		return ""
	var at := focus.rfind(" ")
	if focus.ends_with("%") and at > 0:
		focus = focus.substr(0, at)
	return t("Weakest skill over all lessons: %s" if load("res://scripts/Edition.gd").on() else "Next to practice: %s") % t(focus)

static func t(s: String) -> String:
	return str(TranslationServer.translate(s))

static func truncate(text: String, max_len: int) -> String:
	if text.length() <= max_len:
		return text
	return text.substr(0, max(0, max_len - 3)) + "..."
