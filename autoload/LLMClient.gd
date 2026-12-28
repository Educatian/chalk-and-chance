extends Node
const NetGuard = preload("res://scripts/NetGuard.gd")
const Edition = preload("res://scripts/Edition.gd")
const RoleTalk = preload("res://scripts/RoleTalk.gd")
## Wraps the Godot <-> LLM /turn contract (GAME_CONCEPT.md section 7.6).
## In M1 it runs a local STUB whose judge deltas follow the literature-tagged
## rubric of section 7.4. Set use_stub=false (and run tools/llm_backend) for the
## real hybrid backend in Phase 2.

signal reply_ready(response: Dictionary)
signal request_failed(message: String)

@export var endpoint: String = "http://127.0.0.1:8008/turn"
@export var use_stub: bool = false
@export var timeout_seconds: float = 12.0

var _http: HTTPRequest
var _last_payload: Dictionary = {}
var _silent := 0                         # replies in a row that never came
var _rest_until := 0                     # until then nobody asks: the lesson goes on with the built-in lines

func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.timeout = timeout_seconds
	_http.request_completed.connect(_on_request_completed)
	# The web build can't reach the local FastAPI backend, so it talks to the hosted
	# Cloudflare Worker /turn (real Gemini students). Desktop keeps the local backend.
	if OS.has_feature("web"):
		if _web_public_demo_mode():
			use_stub = true
		var base := _read_api_base()
		if base != "":
			endpoint = base.rstrip("/") + "/turn"

func _web_public_demo_mode() -> bool:
	if not OS.has_feature("web"):
		return false
	if ClassDB.class_exists("JavaScriptBridge"):
		var raw := str(JavaScriptBridge.eval("(new URLSearchParams(window.location.search).get('public_demo') || new URLSearchParams(window.location.hash.slice(1)).get('public_demo') || '')", true)).strip_edges().to_lower()
		return raw == "1" or raw == "true" or raw == "yes"
	return false

func _read_api_base() -> String:
	var f := FileAccess.open("res://data/auth_config.json", FileAccess.READ)
	if f == null:
		return ""
	var cfg = JSON.parse_string(f.get_as_text())
	f.close()
	return str(cfg.get("api_base", "")).strip_edges() if typeof(cfg) == TYPE_DICTIONARY else ""

## The player's language ("ko" or "en"). The Worker answers in Korean for "ko" and in
## English otherwise (cloudflare/locale.js); every LLM request carries it.
static func locale() -> String:
	return "ko" if str(GameState.get_setting("language", "en")) == "ko" else "en"

## Ids on every /turn, /group_turn and /lecture_turn so the Worker's server_log rows join to
## telemetry: the telemetry session_id, plus the anon_id for demo play. A signed-in learner
## sends the JWT instead (the Worker logs the verified user_id), never an anon_id.
static func stamp_ids(payload: Dictionary) -> Dictionary:
	payload["session_id"] = Telemetry.session_id
	if Auth.signed_in():
		payload.erase("anon_id")
	else:
		payload["anon_id"] = Telemetry.anon_id
	if Edition.on():
		payload["edition"] = Edition.ID
	return payload

static func request_headers() -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json"])
	if Auth.signed_in():
		h.append("Authorization: Bearer " + Auth.token)
	return h

## payload follows the request shape in GAME_CONCEPT.md 7.6
func send_move(payload: Dictionary) -> void:
	payload["locale"] = locale()
	stamp_ids(payload)
	_last_payload = payload
	if use_stub or not NetGuard.allowed(endpoint):
		call_deferred("_emit_stub", payload)
		return
	if Time.get_ticks_msec() < _rest_until:
		request_failed.emit("resting after two replies that never came")
		call_deferred("_emit_stub", payload)
		return
	var headers := request_headers()
	var body := JSON.stringify(payload)
	var err := _http.request(endpoint, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		push_warning("LLMClient: HTTP request error %d, falling back to stub" % err)
		_emit_stub(payload)

## A server that does not answer would cost twelve seconds at every move. After two in a row it is left
## alone for a minute; then one move tries again.
func _note_silence(silent: bool) -> void:
	_silent = _silent + 1 if silent else 0
	if _silent >= 2:
		_rest_until = Time.get_ticks_msec() + 60000
		_silent = 1

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_note_silence(result == HTTPRequest.RESULT_TIMEOUT)
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		push_warning("LLMClient: backend error (result %d, code %d), falling back to stub" % [result, response_code])
		request_failed.emit("backend error (result %d, code %d)" % [result, response_code])
		_emit_stub(_last_payload)
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("LLMClient: malformed JSON, falling back to stub")
		request_failed.emit("backend returned malformed JSON")
		_emit_stub(_last_payload)
		return
	# The Worker's diag (why a reply was a fixed line) is for checks: printed in debug builds
	# only, ignored by the game. tools/qa/web_run.py records the whole response anyway.
	if OS.is_debug_build() and parsed.has("diag"):
		print("LLM diag: ", JSON.stringify(parsed["diag"]))
	last_offline = false
	reply_ready.emit(parsed)

# --- M1 stub -----------------------------------------------------------------
# Deterministic judge-before-generate rubric. Tag -> meter deltas mirror the
# fixed table in GAME_CONCEPT.md 7.4. understanding only rises on
# targets_misconception moves (anti-sycophancy gate).

const OTHER_WORDS := {
	"elicit": ["So... first I looked at this part here.", "I don't know how to say it. I kind of pictured it.", "Um, I looked at it for a while, and then I just wrote it down."],
	"extend": ["Oh, would it still work then? Let me see.", "Huh. I never thought about that.", "Maybe? Let me try it."],
	"revoice": ["Yeah, that.", "Right. That's how I see it.", "Uh-huh. Kind of like that."],
	"tell": ["Okay.", "So I just write that down?", "If you say so."],
	"praise": ["Oh. Cool.", "You noticed that?", "Heh. Thanks."],
	"redirect": ["Right. Where were we?", "Okay, okay.", "Yeah. I'm on it."],
	"wait": ["...hang on. Let me look at it again.", "...so if I look here... oh.", "...I think I see something."],
}
var _said := {}
var last_offline := false            # the last reply was one of the fixed lines above, not the AI's

func _emit_stub(payload: Dictionary) -> void:
	var move: Dictionary = payload.get("teacher_move", {})
	var tag: String = str(move.get("menu_tag", ""))
	if tag == "" and str(move.get("input_mode", "")) == "free_text":
		tag = _classify_stub_text(str(move.get("text", "")))
	var wait_ms: int = int(move.get("wait_time_ms", 0))
	var wait_ok: bool = wait_ms >= 3000
	var win_moves: Array = payload.get("win_moves", ["elicit", "extend", "revoice", "wait"])

	# "targets" = this is the move that actually works for THIS student (drives resolution).
	var targets := false
	if tag == "wait":
		targets = ("wait" in win_moves) and wait_ok
	elif tag != "tell" and tag != "":
		targets = tag in win_moves

	var deltas := {"understanding": 0.0, "trust": 0.0, "engagement": 0.0, "order": 0.0, "composure": 0.0}
	var text := "..."
	var coach := ""
	var feedback_type := "none"

	match tag:
		"elicit":
			deltas = {"understanding": 0.0, "trust": 0.02, "engagement": 0.06, "order": 0.0, "composure": 0.02}
			feedback_type = "process"
			text = "Okay, um... so how I was thinking was..."
			coach = "You asked how they got it instead of fixing it. Now you know what to work on." if Edition.on() else "You asked how they got it instead of fixing it. Now press on the weak spot."
		"extend":
			deltas = {"understanding": 0.0, "trust": 0.0, "engagement": 0.04, "order": 0.0, "composure": 0.0}
			feedback_type = "process"
			text = "Hmm. Wait. Now I'm not sure."
			coach = "Good push. They're working it out on their own."
		"revoice":
			deltas = {"understanding": 0.04, "trust": 0.10, "engagement": 0.05, "order": 0.0, "composure": 0.0}
			text = "Yeah. That's what I meant."
			coach = "Saying it back builds trust and puts their idea in the room. New teachers skip this one."
		"tell":
			deltas = {"understanding": 0.0, "trust": -0.05, "engagement": -0.10, "order": 0.02, "composure": -0.05}
			text = "Oh. Okay, I guess."
			coach = "You did the thinking for them, and they checked out. Sometimes you have to. Ask first."
		"praise":
			deltas = {"understanding": 0.0, "trust": 0.08, "engagement": 0.02, "order": 0.05, "composure": 0.02}
			text = "...thanks."
			coach = "Name what they actually did. Plain 'good job' barely moves anything."
		"redirect":
			deltas = {"understanding": 0.0, "trust": -0.02, "engagement": 0.0, "order": 0.06, "composure": 0.0}
			text = "Okay, sorry."
			coach = "Short and quiet. That's all it needs. Now back to the math." if Edition.on() else "Quietest fix first. Walk over, or give a look, before you say anything."
		"wait":
			if wait_ok:
				deltas = {"understanding": 0.0, "trust": 0.04, "engagement": 0.06, "order": 0.0, "composure": 0.03}
				text = "...oh wait. Maybe I had it backwards?"
				coach = "The wait worked. They filled the quiet with their own thinking. Three to five seconds."
			else:
				deltas = {"understanding": 0.0, "trust": -0.05, "engagement": -0.02, "order": 0.0, "composure": -0.02}
				text = "..."
				coach = "You jumped in too soon. Hold it at least three seconds."
		_:
			coach = "Pick a teaching move."

	# Offline, two students must not answer with the same words.
	if Edition.on() and OTHER_WORDS.has(tag) and (tag != "wait" or wait_ok):
		# Only a student with the mistake can have had it backwards.
		var role := str(payload.get("role_id", ""))
		var plain: Array = ([] if tag == "wait" and role != "misconception" else [text]) + OTHER_WORDS[tag]
		var who := str(payload.get("active_persona_id", ""))
		var n := int(_said.get(who + tag, 0))
		_said[who + tag] = n + 1
		# First what this kind of student would say, then the plain ones.
		var own: Array = RoleTalk.lines(role, tag)
		n = n % (own.size() + plain.size())
		text = own[n] if n < own.size() else plain[posmod(hash(who) + n, plain.size())]
	# Resolution only advances on the move that works for THIS student (differentiated win).
	deltas["understanding"] = 0.12 if targets else 0.0
	coach = tr(coach)   # offline replies follow the game language
	text = tr(text)
	if not targets and tag != "" and tag != "tell":
		coach += tr("  (Maybe not the move this student needs. Check the goal up top.)")

	var resp := {
		"judge": {
			"move_tags": [tag],
			"targets_misconception": targets,
			"feedback_type": feedback_type,
			"wait_time_ok": wait_ok,
		},
		"meter_deltas": deltas,
		"student_utterance": {"speaker": str(payload.get("display_name", payload.get("active_persona_id", "Student"))), "text": text},
		"coach_tip": coach,
	}
	last_offline = true
	reply_ready.emit(resp)

const SAID := [
	["elicit", ["show me", "how you know", "how do you know", "tell me", "what do you", "can you", "could you", "which one", "보여 줘", "보여줘", "말해 줘", "말해줘", "어떻게 알"]],
	["revoice", ["sounds", "frustrat", "i can see that", "i hear you", "you feel", "you seem", "you look", "that's hard", "that is hard", "속상", "힘들", "답답"]],
	["praise", ["you tried", "did not give up", "didn't give up", "you kept", "you stayed", "you worked", "not give up", "you stuck with", "stuck with it", "effort", "포기하지 않", "끝까지 해"]],
	["elicit", ["side by side", "let's lay", "let's put", "let's look", "let us look", "let's try", "work on it together", "같이 보", "같이 해"]],
]

func _classify_stub_text(text: String) -> String:
	var t := text.to_lower()
	if Edition.on():
		var cues: Array = preload("res://scripts/MoveLabel.gd").hits(text).filter(func(c): return c != "connect")
		if t.strip_edges().ends_with("?") and (cues.is_empty() or cues[0] == "praise"):      # "I like that you checked. Which is bigger?" asks
			var last := RegEx.create_from_string("[^.!?]+\\?$").search(t.strip_edges())
			if last != null and ["which", "what", "how", "why", "어느", "뭐", "무엇", "왜", "어떻게", "몇"].any(func(w): return last.get_string().contains(w)):
				return "extend" if last.get_string().contains("what if") or last.get_string().contains("why") or last.get_string().contains("왜") else "elicit"
		if not cues.is_empty():
			return cues[0]
		for look in SAID:                      # nobody explains anything in these
			if look[1].any(func(w): return t.contains(w)):
				return look[0]
		if not t.contains("?") and not t.contains("show me") and not t.contains("so you"):       # a hint or an explanation, not a question
			return "tell" if t.length() > 24 else "elicit"
	if t.find("walk me through") >= 0 or t.find("how did") >= 0 or t.find("how you got") >= 0 or t.find("explain your thinking") >= 0:
		return "elicit"
	if t.find("what if") >= 0 or t.find("why") >= 0 or t.find("push") >= 0 or t.find("another way") >= 0:
		return "extend"
	if t.find("so you") >= 0 or t.find("what i hear") >= 0 or t.find("you are saying") >= 0 or t.find("restate") >= 0:
		return "revoice"
	if t.find("good") >= 0 or t.find("nice") >= 0 or t.find("i like") >= 0 or t.find("you did") >= 0:
		return "praise"
	if t.find("focus") >= 0 or t.find("back to") >= 0 or t.find("turn") >= 0 or t.find("voice") >= 0:
		return "redirect"
	if t.find("wait") >= 0 or t.find("take your time") >= 0 or t.find("think") >= 0:
		return "wait"
	if Edition.on() and t.contains("?"):
		return "elicit"                # a question asks; "show" or "because" in it explains nothing
	if t.find("because") >= 0 or t.find("show") >= 0 or t.find("answer is") >= 0:
		return "tell"
	return "elicit"
