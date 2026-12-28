extends Node
## Background music with crossfades on its own "Music" bus. Tracks live in
## assets/audio/music/ (rendered by tools/compose_bgm.py). SceneRouter picks a track
## per scene; scenes may override with Music.play("tension") etc.

const BUS := "Music"
const DIR := "res://assets/audio/music/%s.ogg"
const FADE := 1.2
const BASE_DB := -9.0

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _current := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) == -1:
		# Not add_bus(): in the web build it puts the new bus ahead of Master, which cuts Master
		# off from the speakers and silences the whole game (Godot 4.6). Same in Sfx and TTSClient.
		AudioServer.bus_count += 1
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
	_a = _make_player()
	_b = _make_player()
	_add_master_limiter()
	apply_settings()

func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	p.volume_db = -80.0
	add_child(p)
	return p

func apply_settings() -> void:
	var on := bool(GameState.get_setting("music_enabled", true))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), not on)

func play(track: String) -> void:
	if track == _current:
		return
	var path := DIR % track
	if not ResourceLoader.exists(path):
		return
	var stream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_current = track
	_lean = 0.0
	var incoming := _b if _a.playing and _a.volume_db > -60.0 else _a
	var outgoing := _a if incoming == _b else _b
	incoming.stream = stream
	incoming.pitch_scale = 1.0
	_live = incoming
	incoming.volume_db = -60.0
	incoming.play()
	var t := create_tween().set_parallel(true)
	t.tween_property(incoming, "volume_db", BASE_DB, FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if outgoing.playing:
		t.tween_property(outgoing, "volume_db", -60.0, FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(outgoing.stop)

func stop(fade: float = FADE) -> void:
	_current = ""
	for p in [_a, _b]:
		if p.playing:
			var t := create_tween()
			t.tween_property(p, "volume_db", -60.0, fade)
			t.tween_callback(p.stop)

## Default track per scene file.
func track_for_scene(path: String) -> String:
	if path.contains("GymEncounter"):
		return "tension"
	if path.contains("MissionCinematic"):
		return "cinematic"
	if path.contains("/encounter/") or path.contains("/overworld/") or path.contains("/realclass/"):
		return "classroom"
	if path.contains("/dev/"):
		return ""
	return "hub"

var _live: AudioStreamPlayer = null
var _lean := 0.0
var _lean_tw: Tween = null

## The capstone's music leans in with the room (0 calm, 1 at the edge). The next track starts level.
func intensity(t: float) -> void:
	if _live == null or absf(t - _lean) < 0.02:
		return
	_lean = t
	if _lean_tw != null and _lean_tw.is_valid():
		_lean_tw.kill()
	_lean_tw = create_tween().set_parallel(true)
	_lean_tw.tween_property(_live, "volume_db", BASE_DB + lerpf(-3.0, 3.0, t), 0.8)
	_lean_tw.tween_property(_live, "pitch_scale", 1.0 + 0.05 * t, 0.8)

const DUCK_DB := -8.0
var _duck_tw: Tween = null

## Lower the music bus while a student voice plays; restore after.
func duck(on: bool) -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx == -1:
		return
	if _duck_tw != null and _duck_tw.is_valid():
		_duck_tw.kill()
	var from := AudioServer.get_bus_volume_db(idx)
	var to := DUCK_DB if on else 0.0
	_duck_tw = create_tween()
	_duck_tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(idx, v), from, to, 0.25 if on else 0.6)

## A gentle limiter on Master so stacked cues (win + stamp + music) never clip.
func _add_master_limiter() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
