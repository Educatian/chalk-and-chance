extends RefCounted
## One clear pattern in a finished talk, said in one sentence with the turns it rests on. It only says
## what the turns show. Turns: {n, tag, fit, spent, cut, sure, reply}.

## {id, text (already in the player's language), turns: [n, ...]}
static func find(turns: Array, child: String) -> Dictionary:
	var t := func(s: String) -> String: return str(TranslationServer.translate(s))
	var name_of := func(tag: String) -> String: return str(TranslationServer.translate(tag.capitalize()))
	var pick := func(f: Callable) -> Array: return turns.filter(f).map(func(x): return int(x["n"]))
	if turns.size() < 2:
		return {"id": "short", "text": t.call("One turn is too short to show a pattern."), "turns": []}
	var cut: Array = pick.call(func(x): return bool(x.get("cut", false)))
	if cut.size() >= 2:
		return {"id": "cut", "text": t.call("You spoke into the quiet %d times. Each time %s lost the thought.") % [cut.size(), child], "turns": cut}
	var spent: Array = pick.call(func(x): return bool(x.get("spent", false)))
	if not spent.is_empty():
		var tag := str(turns.filter(func(x): return bool(x.get("spent", false)))[0]["tag"])
		return {"id": "repeat", "text": t.call("You used %s again before any other move had landed. The second time did nothing.") % name_of.call(tag),
			"turns": pick.call(func(x): return bool(x.get("spent", false)) and str(x["tag"]) == tag)}
	var tell: Array = pick.call(func(x): return str(x["tag"]) == "tell")
	if tell.size() >= 2:
		return {"id": "tell", "text": t.call("You explained %d times. None of those turns moved %s's own thinking.") % [tell.size(), child], "turns": tell}
	var early: Array = pick.call(func(x): return str(x.get("fit", "")) == "early")
	if early.size() >= 2:
		return {"id": "early", "text": t.call("%d times you had the right idea too soon. Get their thinking out first.") % early.size(), "turns": early}
	var landed: Array = turns.filter(func(x): return str(x.get("fit", "")) == "advance")
	var kinds := {}
	for x in landed:
		kinds[str(x["tag"])] = true
	if kinds.size() >= 3:
		return {"id": "range", "text": t.call("You changed moves as the talk changed. %d different moves worked.") % kinds.size(), "turns": landed.map(func(x): return int(x["n"]))}
	var asked: Array = pick.call(func(x): return str(x["tag"]) in ["elicit", "extend"] and str(x.get("fit", "")) == "advance")
	if asked.size() >= 2:
		return {"id": "ask", "text": t.call("Asking is what worked here. %d of your questions landed.") % asked.size(), "turns": asked}
	if landed.is_empty():
		return {"id": "none", "text": t.call("No move has landed yet. Start with what %s wrote, and ask about that.") % child, "turns": []}
	return {"id": "few", "text": t.call("%d of %d turns landed. Look at what came right before them.") % [landed.size(), turns.size()],
		"turns": landed.map(func(x): return int(x["n"]))}
