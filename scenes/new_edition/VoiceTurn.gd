extends Node
## New edition: say your turn instead of typing it. Push to talk; the words the browser heard go into
## the text box, where you can fix them; nothing is sent until you press Say. The game never receives,
## keeps or sends the sound. The browser does the listening, and some browsers send the sound to their
## maker, so the player is told and asked before the microphone is ever opened.
##
## States: off, asking (the browser's own question), listening, working, heard, and the reasons it did
## not work: denied, silent, offline, unsupported, failed. Typing works in every one of them.
signal changed(state: String)
signal heard(text: String)
const CONSENT := "voice_consent"        # in the new edition's own save
const LIMIT_MS := 45000                 # a forgotten button never leaves the microphone open
const ANSWER_MS := 6000                 # a browser that never answers after "stop" does not hold you up

var state := "off"
var fake = null                         # tests: a stand-in for the browser, {supported, start(), stop(), read()}
var _t0 := 0
var _before := ""
var _opened := false                    # the mic has been on before, so a yes is already given

const JS := """(() => {
 if (window.__chalkTalk) return window.__chalkTalk.supported;
 const R = window.SpeechRecognition || window.webkitSpeechRecognition;
 const s = window.__chalkTalk = {supported: !!R && window.isSecureContext !== false, phase: 'off', text: '', error: '', rec: null, may: ''};
 try { navigator.permissions.query({name: 'microphone'}).then((p) => { s.may = p.state; p.onchange = () => { s.may = p.state; }; }).catch(() => {}); } catch (e) {}
 s.start = (lang) => {
  if (!s.supported) { s.phase = 'done'; s.error = 'unsupported'; return; }
  if (s.rec) { try { s.rec.abort(); } catch (e) {} }
  const rec = new R(); s.rec = rec; s.text = ''; s.error = ''; s.phase = 'asking';
  rec.lang = lang; rec.continuous = true; rec.interimResults = false; rec.maxAlternatives = 1;
  const mine = (f) => (e) => { if (s.rec === rec) f(e); };
  rec.onstart = mine(() => { s.phase = 'listening'; });
  rec.onresult = mine((e) => { let t = ''; for (let i = 0; i < e.results.length; i++) if (e.results[i].isFinal) t += e.results[i][0].transcript + ' '; s.text = t.replace(/\\s+/g, ' ').trim(); });
  rec.onerror = mine((e) => { s.error = String(e.error || 'failed'); });
  rec.onend = mine(() => { s.phase = 'done'; s.rec = null; });
  try { rec.start(); } catch (e) { s.error = 'failed'; s.phase = 'done'; s.rec = null; }
 };
 s.stop = () => { if (s.rec) { if (s.phase === 'listening') s.phase = 'working'; try { s.rec.stop(); } catch (e) {} } };
 s.drop = () => { const r = s.rec; s.rec = null; s.phase = 'off'; s.text = ''; if (r) { try { r.abort(); } catch (e) {} } };
 return s.supported;
})()"""

func supported() -> bool:
	if fake != null:
		return fake.supported
	return OS.has_feature("web") and ClassDB.class_exists("JavaScriptBridge") and bool(JavaScriptBridge.eval(JS, true))

static func agreed() -> bool:
	return bool(GameState.get_setting(CONSENT, false))

func listening() -> bool:
	return state in ["asking", "listening"]

## Still waiting for the player's answer to the browser's own question, and not just for the mic to open.
## A browser that does not tell counts as asking until the mic has been on once.
func undecided() -> bool:
	var may := str((fake.read() if fake != null else _read()).get("may", ""))
	return state == "asking" and (may == "prompt" or (may == "" and not _opened))

func start() -> void:
	if not agreed():
		return
	if not supported():
		_to("unsupported")
		return
	_t0 = Time.get_ticks_msec()
	var lang := "ko-KR" if str(GameState.get_setting("language", "en")) == "ko" else "en-US"
	if fake != null:
		fake.start(lang)
	else:
		JavaScriptBridge.eval("window.__chalkTalk.start(%s)" % JSON.stringify(lang), true)
	_to("asking")

func stop() -> void:
	if not listening():
		return
	if fake != null:
		fake.stop()
	else:
		JavaScriptBridge.eval("window.__chalkTalk.stop()", true)
	_t0 = Time.get_ticks_msec()
	_to("working")

## Drop everything at once: leaving the screen, or going back to the menu.
func cancel() -> void:
	if state in ["asking", "listening", "working"]:
		if fake != null:
			fake.stop()
		else:
			JavaScriptBridge.eval("window.__chalkTalk && window.__chalkTalk.drop()", true)
	_to("off")

func _exit_tree() -> void:
	if state in ["asking", "listening", "working"]:
		cancel()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and state == "listening":
		stop()

func _process(_d: float) -> void:
	if not state in ["asking", "listening", "working"]:
		return
	var now: Dictionary = fake.read() if fake != null else _read()
	var phase := str(now.get("phase", "off"))
	_opened = _opened or phase == "listening"
	if phase == "listening" and state == "asking":
		_t0 = Time.get_ticks_msec()
		_to("listening")
	elif phase == "done":
		var text := str(now.get("text", "")).strip_edges()
		var err := str(now.get("error", ""))
		if text != "":
			heard.emit(text)
			_to("heard")
		else:
			_to(reason(err))
	elif state == "listening" and Time.get_ticks_msec() - _t0 > LIMIT_MS:
		stop()
	elif state == "asking" and Time.get_ticks_msec() - _t0 > LIMIT_MS:
		cancel()
	elif state == "working" and Time.get_ticks_msec() - _t0 > ANSWER_MS:
		var late := str(now.get("text", "")).strip_edges()
		cancel()
		if late != "":
			heard.emit(late)
		_to("heard" if late != "" else "silent")

static func reason(err: String) -> String:
	match err:
		"not-allowed", "service-not-allowed", "audio-capture": return "denied"
		"network", "language-not-supported": return "offline"
		"unsupported": return "unsupported"
		"", "no-speech", "aborted": return "silent"
	return "failed"

func _read() -> Dictionary:
	var raw = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify({phase: window.__chalkTalk.phase, text: window.__chalkTalk.text, error: window.__chalkTalk.error, may: window.__chalkTalk.may})", true)))
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func _to(s: String) -> void:
	if s == state:
		return
	state = s
	changed.emit(s)

## What the player reads beside the button, per state.
static func words(s: String) -> String:
	return {
		"off": "Mic off. Hold the button and speak, or type.",
		"asking": "Your browser is asking about the mic...",
		"listening": "Mic on. Let go or press Stop when you are done.",
		"working": "Mic off. Writing down what you said...",
		"heard": "Mic off. Fix the words if you need to, then press Say.",
		"denied": "Mic blocked by the browser or not found. Type your turn instead.",
		"silent": "Mic off. No words came through. Try again, or type.",
		"offline": "This browser could not reach its speech service. Type your turn instead.",
		"unsupported": "This browser can't turn speech into text. Type your turn instead.",
		"failed": "The mic did not start. Try again, or type.",
	}.get(s, "")
