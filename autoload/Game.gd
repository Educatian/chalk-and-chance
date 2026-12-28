extends Node
## Tiny global holding which scenario the overworld should load. A mission-select hub will
## set this later; for now keys 1/2 in the overworld switch scenes for testing.

const GameCoach = preload("res://autoload/GameCoach.gd")

var current_scenario_id := "discussion_fractions"

## Persistent in-period lesson state so the period, composure, off-task and equity carry
## across the overworld<->encounter scene swaps (a lesson is one continuous period).
## Keyed by persona_id. Empty/active=false means "start a fresh period".
var lesson := {}

## Resolve a scenario id to its file: built-ins in res://, imported customs in user://.
func scenario_path(id: String) -> String:
	var r := "res://data/scenarios/%s.json" % id
	if FileAccess.file_exists(r):
		return r
	return "user://scenarios/%s.json" % id

func start_lesson(scenario_id: String, period_seconds: float) -> void:
	lesson = {
		"active": true, "scenario_id": scenario_id,
		"period_left": period_seconds, "composure": GameState.max_composure(), "disruptions": 0,
		"offtask": {}, "visited": {}, "voiced": {}, "moves": [],
	}

## B8: {scenario_id, metric} of the objective the last debrief named as the next target.
## Session memory only (not saved): it carries into the next attempt of that mission.
var retry_focus: Dictionary = {}

func clear_lesson() -> void:
	lesson = {}

func lesson_active(scenario_id: String) -> bool:
	return lesson.get("active", false) and lesson.get("scenario_id", "") == scenario_id

## Record that a student was engaged (called on) and log a teaching move for scoring.
func note_visit(persona_id: String) -> void:
	if not lesson.get("active", false):
		return
	var v: Dictionary = lesson.get("visited", {})
	v[persona_id] = int(v.get(persona_id, 0)) + 1
	lesson["visited"] = v

## B6: this student's thinking was heard (an Elicit/Revoice landed, or a productive group
## Probe/Redistribute in their pod). engaged_min counts these, not visits.
func note_voiced(persona_id: String) -> void:
	if not lesson.get("active", false) or persona_id == "":
		return
	var v: Dictionary = lesson.get("voiced", {})
	v[persona_id] = int(v.get(persona_id, 0)) + 1
	lesson["voiced"] = v

func voiced_count() -> int:
	return (lesson.get("voiced", {}) as Dictionary).size()

func log_move(tag: String, wait_ok: bool, targets: bool) -> void:
	if not lesson.get("active", false):
		return
	var m: Array = lesson.get("moves", [])
	m.append({"tag": tag, "wait_ok": wait_ok, "targets": targets})
	lesson["moves"] = m

## Missions shown in the select hub, in order.
const SCENARIOS := [
	"discussion_fractions",
	"lecture_fractions",
	"group_work_fractions",
	"independent_fractions",
	"reading_main_idea",
	"science_force_motion",
	"culturally_responsive_intro",
	"gym_capstone",
]

## One-line research/gameplay signature for mission cards and lesson previews.
## The point is to foreground Chalk & Chance's edge over avatar-only rehearsal:
## classroom orchestration, differentiated student needs, and construct-level evidence.
func scenario_signature(cfg: Dictionary) -> String:
	return GameCoach.scenario_signature(cfg)

func scenario_edge_label(cfg: Dictionary) -> String:
	return GameCoach.scenario_edge_label(cfg)

func practice_recommendation() -> String:
	# The new edition's hallway follows the story, so the tip names the same next lesson as the door does.
	var by_story := SCENARIOS.duplicate()
	if preload("res://scripts/Edition.gd").on():
		var story := load("res://scripts/Narrative.gd")
		by_story.sort_custom(func(a, b): return int(story.chapter(a).get("chapter", 99)) < int(story.chapter(b).get("chapter", 99)))
	return GameCoach.practice_recommendation(by_story)

func adaptive_difficulty(skills: Array) -> Dictionary:
	return GameCoach.adaptive_difficulty(skills)

func adaptive_level_for(prob: float, evidence: int) -> Dictionary:
	return GameCoach.adaptive_level_for(prob, evidence)

func adaptive_difficulty_label(d: Dictionary) -> String:
	return GameCoach.adaptive_difficulty_label(d)

func evidence_trace_from_moves(moves: Array, limit: int = 6) -> String:
	return GameCoach.evidence_trace_from_moves(moves, limit)

func evidence_trace_steps_from_moves(moves: Array, limit: int = 6) -> Array:
	return GameCoach.evidence_trace_steps_from_moves(moves, limit)

func evidence_practice_target(verbose := true) -> String:
	return GameCoach.evidence_practice_target(verbose)
