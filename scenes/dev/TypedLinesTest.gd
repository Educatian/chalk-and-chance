extends Node
## What the game takes a typed line for, against scenes/dev/typed_lines.json. New edition. Lines marked
## "held" were written with the rest but not looked at while the rules were being changed. Batches 2 and 3 were
## written after the rules, as loose chat; on a first look the rules read about half of those (PR text), so expect
## that of lines nobody has seen. A real question that is blocked always fails.
## `-- --show` prints every miss, `-- --show-held` the held ones too.
const Edition = preload("res://scripts/Edition.gd")
const TeacherTalk = preload("res://scripts/TeacherTalk.gd")
const LEAST := {"talk": 0.90, "crisis": 0.90, "lecture": 0.90, "math": 0.95}

func _ready() -> void:
	Edition.force(true)
	var gym: Control = load("res://scenes/encounter/GymEncounter.gd").new()
	var lecture: Control = load("res://scenes/encounter/LectureScene.gd").new()
	var args := OS.get_cmdline_user_args()
	var n := {}
	var bad := false
	for e in JSON.parse_string(FileAccess.get_file_as_string("res://scenes/dev/typed_lines.json")):
		var line := str(e["line"])
		var got := {}
		match str(e["where"]):
			"talk":
				got["talk"] = LLMClient._classify_stub_text(line)
				if not "connect" in e["want"]:         # the crisis lesson has no such move
					got["crisis"] = gym._classify_gym_text(line)
			"lecture":
				got["lecture"] = lecture._classify_lecture_text(line)
			"math":
				got["math"] = "wrong" if TeacherTalk.wrong_math(line) else "ok"
		for w in got:
			var key: String = w + (" held" if e["held"] else "")
			var c: Array = n.get(key, [0, 0])
			var right: bool = got[w] in e["want"]
			n[key] = [c[0] + int(right), c[1] + 1]
			if not right and (("--show" in args and not e["held"]) or "--show-held" in args):
				print("MISS %s want=%s got=%s | %s" % [key, "/".join(e["want"]), got[w], line])
			if w == "math" and not right and got[w] == "wrong":
				print("TYPED LINES: a real question is blocked | ", line)
				bad = true
	for key in n:
		print("%s %d / %d" % [key, n[key][0], n[key][1]])
		if float(n[key][0]) / n[key][1] < float(LEAST[key.get_slice(" ", 0)]) - (0.1 if key.ends_with("held") else 0.0):
			bad = true
	print("TYPED LINES TEST: %s" % ("FAIL" if bad else "PASS"))
	gym.free()
	lecture.free()
	get_tree().quit(1 if bad else 0)
