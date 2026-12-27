extends RefCounted
## The page a stuck pupil has in front of them, and what is the matter with it. Three things can be:
##   lines  the bar was divided by hand and two of the lines are in the wrong place
##   count  the bottom number was counted wrong: only the parts that are not shaded, or one too many or too few
##   fine   nothing is wrong, finished or with a part or two still to do; all it needs is your tick
## How a page is drawn says nothing about which it is: any of them can be divided by hand or in print.
## You do a bit, the pupil does the rest. Doing their bit as well is possible, and counted in `over`.
## Pure rules: no nodes, no saves, no score.
const KINDS := ["lines", "count", "fine"]
const SNAP := 0.2                      # how near, in parts, counts as put right

var kind := ""
var parts := 6
var top := 3
var wrote := 6                         # the bottom number as it stands on the page
var by_hand := true                     # the bar was divided with a pencil
var want: Array = []                   # the parts that get shaded
var lines: Array = []                  # where each dividing line stands, in parts from the left
var off: Array = []                    # the lines that are still wrong
var cells := {}                        # shaded parts -> true if the pupil did it
var touched: Array = []                # parts counted so far, in order
var ticked := false
var tick_before := false               # a tick that turned out to be too soon
var yours := 0                         # what you have put right
var first := 6                         # the bottom number as they had it
var _last_yours := false
var over := 0                          # what you did that was theirs to do

func setup(kind_: String, parts_: int, look: int) -> RefCounted:
	kind = kind_
	parts = parts_
	wrote = parts
	lines = range(1, parts).map(func(i): return float(i))
	match kind:
		"lines":
			top = 2 + look % (parts - 2)
			var pairs := []
			for i in parts - 1:
				for j in range(i + 2, parts - 1):
					pairs.append([i, j])
			off = pairs[(look / 7) % pairs.size()].duplicate()
			for n in 2:
				lines[off[n]] += 0.44 * (1.0 if (look / (31 + n * 34)) % 2 == 0 else -1.0)
		"count":
			top = 2 + look % (parts - 3)
			var said := [parts - 1, parts + 1]
			if parts - top > top:                  # what most of them do
				said += [parts - top, parts - top]
			wrote = said[(look / 11) % said.size()]
			by_hand = (look / 5) % 2 == 0
		"fine":
			top = 2 + look % (parts - 2)
			by_hand = (look / 5) % 2 == 0
	first = wrote
	want = range(top)
	if (look / 3) % 3 == 0:                    # not always from the left
		want = range(parts - top, parts)
	elif (look / 3) % 3 == 1 and top * 2 <= parts + 1:
		want = range(top).map(func(i): return i * 2)
	for i in (maxi(1, top - (look / 13) % 3) if kind == "fine" else top):
		cells[want[i]] = true
	return self

func is_done() -> bool:
	match kind:
		"lines":
			return off.is_empty()
		"count":
			return wrote == parts
	return cells.size() >= top and (ticked or over > 0)

## You have done enough for the pupil to go on without you.
func ready() -> bool:
	if is_done():
		return false
	match kind:
		"lines":
			return yours > 0
		"count":
			return touched.size() >= 3           # past the ones they counted
	return ticked or over > 0

## A line under your finger; it never passes the ones beside it.
func hold(i: int, at: float) -> void:
	lines[i] = clampf(at, (float(lines[i - 1]) if i > 0 else 0.0) + 0.25, (float(lines[i + 1]) if i < lines.size() - 1 else float(parts)) - 0.25)

## Let go of it. True if that put it right. A line that was right to begin with goes back by itself.
func drop(i: int) -> bool:
	if i in off and absf(float(lines[i]) - (i + 1)) > SNAP:
		return false
	lines[i] = float(i + 1)
	if not i in off:
		return false
	off.erase(i)
	yours += 1
	_last_yours = true
	if off.is_empty():
		over += 1                             # the second one was theirs
	return true

## A finger on a part. Returns its number, or 0 if it has been counted.
func touch(i: int) -> int:
	if i in touched:
		return 0
	touched.append(i)
	return touched.size()

## You write the number for them.
func write() -> bool:
	if kind != "count" or is_done():
		return false
	wrote = parts
	yours += 1
	_last_yours = true
	over += 1
	return true

func shade(i: int) -> bool:
	if kind != "fine" or cells.has(i) or not i in want:
		return false
	cells[i] = false
	over += 1
	_last_yours = true
	return true

func tick() -> void:
	ticked = true

## The pupil's next small move, done at once: [what, which], or [] when there is nothing they can do yet.
func theirs() -> Array:
	if not ready():
		return []
	match kind:
		"lines":
			return ["line", off[0]]
		"count":
			for i in parts:
				if not i in touched:
					return ["count", i]
			return ["write", 0]
	for i in want:
		if not cells.has(i):
			return ["shade", i]
	return []

## The last bit was theirs, and you did it.
func all_yours() -> bool:
	return over > 0 and is_done() and _last_yours

func they_do(move: Array) -> void:
	_last_yours = false
	match str(move[0]):
		"line":
			lines[move[1]] = float(int(move[1]) + 1)
			off.erase(move[1])
		"count":
			touch(move[1])
		"write":
			wrote = parts
		"shade":
			cells[move[1]] = true

## Left alone with it: they finish if you got them going, and otherwise it stays as it is.
func alone() -> bool:
	while ready():
		they_do(theirs())
	if not is_done():
		tick_before = tick_before or ticked
		ticked = false
	return is_done()
