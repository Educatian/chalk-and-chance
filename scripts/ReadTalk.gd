extends RefCounted
## Which move a typed line is, when no AI reads it: the one-to-one talk offline, the crisis lesson and the
## lecture (these two always). New edition only; the usual edition keeps its own keyword lists.
## The last thing said counts most: "I like that you checked. Which is bigger?" asks.
## Checked against scenes/dev/typed_lines.json (TypedLinesTest).

const WH := "(?:^|, )(?:(?:so|and|but|ok|okay|hey|um+|hm+|well|now|[a-z-]+,)[, ]+)*(?:what|what's|how|how'd|why|which|where|who)\\b(?!ever)"
const FEELS := "(upset|frustrat|mad\\b|angry|annoyed|sad\\b|worried|stressed|tired|nervous|stuck|overwhelmed|lost\\b|hard|tough|rough|unfair|confus|not ready|done with|the worst|giv(?:e|ing) up|awful)"

static var _made := {}

static func _is(text: String, pattern: String) -> bool:
	if not _made.has(pattern):
		_made[pattern] = RegEx.create_from_string(pattern)
	return (_made[pattern] as RegEx).search(text) != null

static func _clean(line: String) -> String:
	return line.to_lower().replace("’", "'").replace("…", " ").strip_edges()

static func _parts(t: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("(?:[^.!?]|\\.(?=[0-9]))+[.!?]*").search_all(t):
		if m.get_string().strip_edges() != "":
			out.append(m.get_string().strip_edges())
	return out if not out.is_empty() else [t]

## elicit, extend, revoice, tell, praise, redirect, wait or connect.
static func move(line: String) -> String:
	var t := _clean(line)
	var parts := _parts(t)
	var last: String = parts[-1]
	if _is(t, "^\\(?(?:waits|waiting|pause|silence|기다린다|기다림)"):
		return "wait"
	if _is(last, "\\?$") or _is(last, WH) or _is(last, "(까|까요|래|래요|나요|가요)[.!]?$|(?:어떻게|왜|뭐|뭘|무슨|어디|어느|누가).*(?:야|어|지|니|데)[.!]?$"):
		return _question(t, last)
	# Said to hear more, although it is no question.
	if _is(last, "^(?:(?:please|now|and|so|okay|ok|then|[a-z-]+,) )*(?:tell|show|walk|talk|take|help|read) (?:me|us)\\b|^(?:please )?point (?:to|at)\\b|^(?:please )?explain (?:your|how|why|that|it|this)|^(?:start|begin) (?:from|at|with)\\b|\\bsay more\\b|\\bi wonder\\b|i'm curious|i'd (?:like|love) to (?:hear|see|know)|말해 ?(?:줘|봐|주세요)|보여 ?(?:줘|주세요)|설명해 ?(?:줘|봐|주세요)|궁금"):
		return "elicit"
	if _is(t, "when(?:ever)? you(?:'re| are) ready|quiet while you|되면 말해|준비되면|\\bi(?:'ll| will) (?:come|be) back|let (?:it|that) sit|시간 (?:충분|많)|take (?:your|all the) time|no rush|no hurry|\\bi(?:'ll| will| can) (?:just )?wait|(?:give|giving) you (?:a |an |some |one )?(?:more )?(?:minute|moment|second|time|space)|\\bsit with (?:it|that|this)|take a (?:breath|moment|minute|second)|천천히|기다려 ?줄|기다릴|서두르지|시간을? ?줄"):
		return "wait"
	if _is(parts[0], "^(?:i (?:can )?(?:see|saw|noticed) )?(?:that )?you (?:kept|stuck with|stayed with|tried|didn't give up|did not give up)"):
		return "praise"
	if _saying_back(last) or _saying_back(parts[0]):
		return "revoice"
	if _is(t, "^(?:(?:good|yes|oh|ok|okay)[, ]+)?you (?:drew|labell?ed|lined|checked|showed|explained|measured|counted|found|noticed)\\b|^(?:oh )?(?:wow|ooh)\\b|\\b(?:love|loving) (?:the way|how|that|your)|꼼꼼|대단|최고|good (?:job|work|thinking|idea|question|point)|\\bnice\\b|\\bgreat\\b|well done|awesome|excellent|\\bi (?:really )?(?:like|love|noticed|appreciate|admire) (?:how|that|the way|your)|thank(?:s| you) for|\\byou (?:kept|stuck|stayed|tried|worked|didn't give up|did not give up|never gave up)|real effort|proud|that (?:was|is|'s) (?:a |an |some |very |really )*(?:clear|good|smart|careful|strong|thoughtful|helpful)|잘 ?했|좋았|좋은|정말 좋|멋지|멋졌|훌륭|포기하지 않|끝까지 (?:했|해냈)|고마워"):
		return "praise"
	if _is(t, "\\blook at\\b.*\\btogether\\b"):
		return "elicit"
	if _is(t, "not (?:right )?now\\b|\\bleave (?:him|her|them|it) alone|\\bpencils?\\b|\\bfeet\\b|\\bface (?:the|me|forward)|your (?:worksheet|seat|work), please|let's (?:work|go|start|begin)[.!]?$|문제 (?:보|하|풀)자|(?:get|go|come|turn|look) back|back to (?:the |your |our |number |work|it)|\\bput (?:that|it|the|your)?.*away|eyes (?:on|up|back|here)|\\bfocus\\b|settle|turn around|pick up your|sit (?:down|up)|(?:it|that) can wait|\\bsave (?:it|that|the)\\b|recess|at lunch|\\bphones?\\b|voices? down|be quiet|quiet down|quiet,? please|stop (?:talking|that|it)|(?:let's|let us) (?:start|do|try|look at|open|get|finish) (?:on |to |started|the |your |our )?(?:number|problem|question|worksheet|work|page|paper|started)|돌아가|돌아와|돌아오|넣어 ?(?:두|둬|놓)|넣자|집중|다시 (?:시작|여기)|시작하자|여기 봐|자리에|조용히 (?:해|하)|그만|이제 문제"):
		return "redirect"
	if _is(t, "\\bwhat if\\b|\\bif (?:there|it|we|they|you) (?:were|was|had|cut)\\b|^(?:now |then )?(?:try|do) [0-9]+/|^(?:now |then )?(?:try|do) (?:it|that|this|the same).*\\b(?:with|for|on)\\b|\\bimagine\\b|\\bsuppose\\b|만약|해 보면|도 해 ?봐"):
		return "extend"
	if _is(t, "side by side|together|\\blet's (?:lay|put|look|see)|let us look|같이 (?:보|해)"):      # nobody explains anything in these
		return "elicit"
	return "tell" if t.length() > 24 or _is(t, "answer|\\bit(?:'s| is)\\b|\\bwrite\\b|\\bactually\\b|because|[0-9]|fourth|eighth|half|분모|분자|조각|답은|답이|이야[.!]?$|거야|작아|커") else "elicit"

## Their own idea or feeling, said back to them.
static func _saying_back(s: String) -> bool:
	return _is(s, "\\bhuh[.!]?$|\\bhuh[.!?] |\\b(?:stinks|sucks)\\b|^(?:(?:so|and|ok|okay|oh|hm+|ah|right)[, ]+)*(?:(?:for|to) you,|you(?:'re| are) (?:saying|thinking|telling)|you (?:think|thought|believe|said|say|mean|feel|felt|want|wanted|compared|picked|chose)|your idea)|^so (?:you|your)\\b|\\b(?:sounds|looks|seems|feels) \\w+ to you\\b|what i(?:'m| am)? hear|\\bi hear (?:you|that)|sounds like|in other words|let me see if i (?:got|get|have|understand)|\\byou(?:'re| are| seem| look| sound| must be| feel)\\b.*" + FEELS \
		+ "|\\b(?:that|this|it) (?:was|is|must be|must feel|feels|looks|sounds)(?: really| so| very| pretty)* " + FEELS + "|that's (?:really |so |very )*" + FEELS) \
		or (_is(s, "네 말은|는 말이지|다는 거|라는 거|다는 거지|라는 뜻|구나[.!?]*$|겠다[.!]*$|겠네[.!]*$|짜증 ?났|속상하지|힘들지|답답하지") and not _is(s, "잘 ?했구나|않았구나"))

static func _question(all: String, q: String) -> String:
	if _is(q, "is that (?:what you mean|right|it)\\?$|(?:do|did) i (?:have|get|hear) (?:that|it|you)(?: right)?\\?$|that's what you mean|이 말이지|그 말이지"):
		return "revoice"
	if _saying_back(q) and not _is(q, "\\b(?:what|why|how|which|where)\\b.*\\?$") and not _is(q, "왜|어떻게|뭐|무엇|어디"):
		return "revoice"
	if _is(q, "\\bif (?:there|it|we|they|you) (?:were|was|had|only|cut)\\b|\\bwhat happens .*\\b(?:if|when)\\b|\\bis there (?:a|any) (?:number|time|case|fraction)|\\b(?:work|look|go|be) (?:with|for) [0-9]|(?:이|라|다)?면\\?$|\\bwhat (?:if|about)\\b|what would (?:happen|change)|\\bwould (?:that|it|this|the)\\b|(?:does|do|is|are|will) (?:that|it|this|they|your \\w+) (?:always|still|also|only|true|work)|for (?:every|all|any)\\b|another way|other way|different way|how (?:could|would|can|might) you (?:check|prove|test|convince|show)|why (?:would|does|is)\\b|만약|다른 방법|항상|똑같을까|언제나|어떨까|도 그럴|확인해|증명|왜 그럴까") or _is(all, "\\bsuppose\\b|\\bimagine\\b|\\bwhat if\\b|만약"):
		return "extend"
	if _is(all, "\\b(?:at home|brothers? or|after school|outside (?:of )?(?:school|class)|weekends?|hobb\\w+|favou?rite|for fun|free time|your (?:family|sister|brother|grandm\\w+|cousins?|dog|cat)|remind you of|do you (?:like|love|play|live with)|pets?|you into)\\b|\\byou like \\w+ing\\b|집에(?:서| 가면)|방과|주말|취미|좋아하|동생|빠져|요즘|게임|학교 밖|학교 끝나"):
		return "connect"
	return "elicit"

## present, ask, wait, reexplain or poll.
static func lecture(line: String) -> String:
	var t := _clean(line)
	var parts := _parts(t)
	var last: String = parts[-1]
	var asks := _is(last, "\\?$")
	if _is(t, "left hand|right hand|동의하면|point to .*every|stand up if|if .*stand up|(?:white)?boards? up|o ?x로|thumb|finger|raise (?:your|a) hand|hands? up|hold (?:it|them|up|your)\\b|\\bvote\\b|\\bpoll\\b|every(?:one|body),? (?:show|write|point|hold|pick|answer)|show me with|엄지|손가락|손을? ?(?:들(?!지)|드)|(?:모두|다 같이) .*(?:보여|들어|써)"):
		return "poll"
	var mine := not asks or _is(last, "\\b(?:let me|let's|i'll|i will|shall i|can i)\\b")
	if mine and _is(t, "let me back up|like this instead|처음부터 다시|\\brewind\\b|same (?:thing|idea),|(?:didn't|did not) (?:land|work|make sense|help).*let me|let me .* instead|다시 갈|이해가 안|(?:another|different|new) way|differently|\\bre-?explain|explain (?:it|that|this) (?:again|once more)|\\b(?:go|went|going) (?:back )?over (?:it|that|this)|say (?:it|that|this) (?:again|once more)|one more time|try (?:again|that again|it again)|more slowly|here it is again|다른 방법으로|다시 (?:한번 |천천히 )*(?:설명|볼|보|해 ?볼|말)|한 번 더|한번 더") and not _is(last, "줄래|줄 사람|볼 사람"):
		return "reexplain"
	if _is(t, "^pause|\\bpause (?:and|for|here)|think time|take (?:a|your|some|one) (?:\\w+ )?(?:moment|minute|second|time)|take your time|(?:give|giving) (?:you|it|everyone|everybody|yourself|yourselves|them) (?:a |an |some |one |ten )?(?:\\w+ )?(?:think|time|moment|minute|second)|(?:don't|do not) (?:answer|say|speak|call)|(?:just|now|quietly) think|(?:quiet|hands?),? .*think|think (?:for a|about (?:it|that|this)|quietly|silently|first|to yourself)\\b[^?]*$|let (?:that|it) sink|\\bi(?:'ll| will) wait|sit with (?:it|that|this)|(?:close your eyes|picture (?:it|this))|먼저 생각|생각만|손 들지 말|잠깐|잠시|생각할 시간|천천히 생각|조용히|기다릴|기다려") and not (asks and _is(last, "\\b(?:what|why|how|which|who|where)\\b|왜|어떻게|몇|얼마|어느|누가|뭐|무엇")):
		return "wait"
	if asks or _is(t, "(?:^|[.!,] |some(?:one|body) )(?:please )?(?:tell (?:me|us)|explain (?:why|how|your|to)|show (?:me|us)|describe|who can|what do you)|\\b(?:what|which|how|why)\\b.* (?:do|did|would|are|can) you\\b") or _is(last, "^(?:who|why|which|how (?:many|much|do|did|is|are)|what (?:is|are|do|does|did)|do|does|did|is|are|can) .*") or _is(last, "(?:까|까요|래|래요|나요|볼 사람|줄 사람|말해 ?보세요|설명해 ?보세요)[.!]?$"):
		return "ask"
	return "present"
