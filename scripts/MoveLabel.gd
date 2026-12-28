extends RefCounted
## How sure the game can be about the name it gives a typed or spoken teacher turn. A move picked from
## the menu is what it is. Your own words are read by the AI, or by a keyword guess when offline, and
## either can be wrong, so the label is only called sure when the words themselves point the same way.
const CUES := {
	"elicit": ["how did you", "how'd you", "how you got", "walk me through", "tell me more", "what were you thinking", "what made you",
		"what did you", "which did you", "which one did you", "why did you",
		"explain your", "can you show me", "show me how", "show me on", "show me your", "show me where", "tell me how", "tell me what", "what do you think", "어떻게", "설명해", "말해 줄", "말해줄", "보여 줄", "보여줄", "어떤 생각"],
	"extend": ["what if", "what would happen", "another way", "how could you check", "does that always", "what about", "why would", "why does", "why is",
		"만약", "다른 방법", "그러면 만약", "항상 그럴", "왜 그럴", "확인해 볼"],
	"revoice": ["so you're saying", "so you are saying", "you're saying", "you are saying", "what i hear", "so you think", "in other words", "sounds like", "so your idea",
		"그러니까 네", "그러니까 너", "네 말은", "는 말이지", "다는 거지", "라는 거지"],
	"tell": ["the answer is", "let me show", "let me explain", "here's how", "remember that", "you have to", "you need to", "is bigger because", "is smaller because",
		"정답은", "답은", "알려 줄게", "알려줄게", "왜냐하면", "해야 돼", "해야 해"],
	"praise": ["good job", "nice", "great", "well done", "i like how", "i noticed you", "real effort", "stuck with it", "you kept at it", "잘했", "좋아", "훌륭", "멋지"],
	"redirect": ["that can wait", "it can wait", "come back in", "phone away", "try number", "back to", "eyes on", "focus", "let's get", "put that away", "집중", "다시 여기", "이제 문제"],
	"wait": ["take your time", "no rush", "i'll wait", "i can wait", "천천히", "기다릴게", "서두르지"],
	"connect": ["at home", "outside of school", "you like", "remind you of", "your favorite", "좋아하는", "집에서", "취미"],
}

static func hits(text: String) -> Array:
	var t := text.to_lower().replace("’", "'")
	var out: Array = []
	for tag in CUES:
		for cue in CUES[tag]:
			if t.contains(cue):
				out.append(tag)
				break
	return out

## {sure, also}: also = the other move it could just as well be, or "".
static func certainty(text: String, tag: String, tags: Array = []) -> Dictionary:
	if text.strip_edges() == "":
		return {"sure": true, "also": ""}
	var h := hits(text)
	var others: Array = (h + tags).filter(func(x): return str(x) != tag and str(x) != "")
	return {"sure": tag in h and others.is_empty(), "also": str(others[0]) if not others.is_empty() else ""}
