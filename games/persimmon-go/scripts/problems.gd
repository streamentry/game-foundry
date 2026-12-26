extends RefCounted
## Small Go positions: 60 problems in six chapters of ten (DESIGN.md "Small positions: 60").
## You are black and move first in every position. The data block is written by
## tools/make_problems.py; the solver below is pure (no UI, no autoload) and works on
## rules.gd states. Black moves first in every position; cells: 0 empty, 1 black, 2 white.
##
## Chapter 0, 1, 3 (n = 1, 2, 3): the marked white group is taken by black's n-th move.
## Chapter 2 (save): after black's first move, white cannot take the marked black group
## within its next two moves.
## Chapter 4 (two eyes) and 5 (one eye): play only inside "region"; the marked black (4) or
## white (5) group is decided by a full search in which two passes in a row end the game.

const R = preload("res://scripts/rules.gd")
const CHAPTERS := ["First steps", "Two moves", "Save", "Three moves", "Two eyes", "One eye"]
const PER_CHAPTER := 10
const BLACK := 1
const WHITE := 2
const MAX_STEPS := 20  # the longest saved problem log that is accepted
const PASS := 81

# BEGIN GENERATED PROBLEMS (tools/make_problems.py)
const LIST := [
	{"chapter": 0, "black": [39, 41, 49], "white": [40], "mark": 40, "n": 1},  # 00 First steps
	{"chapter": 0, "black": [63], "white": [72], "mark": 72, "n": 1},  # 01 First steps
	{"chapter": 0, "black": [3, 5], "white": [4], "mark": 4, "n": 1},  # 02 First steps
	{"chapter": 0, "black": [40, 41, 51, 58, 59], "white": [49, 50], "mark": 50, "n": 1},  # 03 First steps
	{"chapter": 0, "black": [22, 30, 32, 39, 49], "white": [31, 40], "mark": 31, "n": 1},  # 04 First steps
	{"chapter": 0, "black": [40, 47, 50, 57, 58], "white": [48, 49], "mark": 49, "n": 1},  # 05 First steps
	{"chapter": 0, "black": [13, 21, 23, 30, 39, 41, 49], "white": [22, 31, 40], "mark": 40, "n": 1},  # 06 First steps
	{"chapter": 0, "black": [20, 30, 37, 39, 46, 48, 56], "white": [29, 38, 47], "mark": 47, "n": 1},  # 07 First steps
	{"chapter": 0, "black": [20, 21, 22, 28, 32, 38, 39], "white": [29, 30, 31], "mark": 29, "n": 1},  # 08 First steps
	{"chapter": 0, "black": [21, 22, 29, 32, 38, 47, 50, 57, 58], "white": [30, 31, 39, 48, 49], "mark": 48, "n": 1},  # 09 First steps
	{"chapter": 1, "black": [45, 46, 56, 63, 65], "white": [54, 55, 64, 73], "mark": 54, "n": 2},  # 10 Two moves
	{"chapter": 1, "black": [60, 61, 68, 77, 79], "white": [69, 70, 71, 78], "mark": 69, "n": 2},  # 11 Two moves
	{"chapter": 1, "black": [1, 3, 12, 19, 21, 29], "white": [2, 9, 10, 11, 20], "mark": 2, "n": 2},  # 12 Two moves
	{"chapter": 1, "black": [53, 61], "white": [62, 71], "mark": 62, "n": 2},  # 13 Two moves
	{"chapter": 1, "black": [5, 15], "white": [6, 7, 8, 16], "mark": 6, "n": 2},  # 14 Two moves
	{"chapter": 1, "black": [43, 51, 61], "white": [44, 52, 53], "mark": 52, "n": 2},  # 15 Two moves
	{"chapter": 1, "black": [46, 54, 56, 65], "white": [55, 64], "mark": 55, "n": 2},  # 16 Two moves
	{"chapter": 1, "black": [10, 20, 28], "white": [9, 18, 19], "mark": 19, "n": 2},  # 17 Two moves
	{"chapter": 1, "black": [7, 13, 15], "white": [5, 6, 14], "mark": 6, "n": 2},  # 18 Two moves
	{"chapter": 1, "black": [3, 13, 15], "white": [4, 5, 6], "mark": 4, "n": 2},  # 19 Two moves
	{"chapter": 2, "black": [41, 42, 50, 51], "white": [24, 32, 34, 43, 49, 52, 59, 60], "mark": 41, "n": 0},  # 20 Save
	{"chapter": 2, "black": [6, 7, 8, 15, 16], "white": [5, 14, 24], "mark": 6, "n": 0},  # 21 Save
	{"chapter": 2, "black": [0, 2, 3, 9], "white": [10, 19, 27], "mark": 0, "n": 0},  # 22 Save
	{"chapter": 2, "black": [55, 64, 72], "white": [45, 46, 56, 63, 65], "mark": 55, "n": 0},  # 23 Save
	{"chapter": 2, "black": [55, 56, 63, 64, 65], "white": [46, 47, 57, 66, 72, 74, 75], "mark": 55, "n": 0},  # 24 Save
	{"chapter": 2, "black": [60, 62, 69, 79, 80], "white": [51, 52, 59, 68, 70, 71], "mark": 60, "n": 0},  # 25 Save
	{"chapter": 2, "black": [69, 70, 71, 77, 79, 80], "white": [52, 59, 60, 62, 68], "mark": 69, "n": 0},  # 26 Save
	{"chapter": 2, "black": [0, 1, 2], "white": [3, 4, 11], "mark": 0, "n": 0},  # 27 Save
	{"chapter": 2, "black": [15, 16, 24, 25], "white": [6, 7, 14, 23, 33, 34, 35], "mark": 15, "n": 0},  # 28 Save
	{"chapter": 2, "black": [5, 14, 15, 16], "white": [7, 13, 17, 23, 24, 25], "mark": 5, "n": 0},  # 29 Save
	{"chapter": 3, "black": [6, 22, 31, 33, 41], "white": [23, 32], "mark": 23, "n": 3},  # 30 Three moves
	{"chapter": 3, "black": [16, 23, 33, 34], "white": [24, 25], "mark": 24, "n": 3},  # 31 Three moves
	{"chapter": 3, "black": [6, 24, 26, 35], "white": [5, 7, 8, 16, 17, 25], "mark": 7, "n": 3},  # 32 Three moves
	{"chapter": 3, "black": [46, 56, 63, 75], "white": [64, 65, 72, 73, 74], "mark": 64, "n": 3},  # 33 Three moves
	{"chapter": 3, "black": [27, 30, 36, 39, 46, 47], "white": [28, 29, 37, 38], "mark": 28, "n": 3},  # 34 Three moves
	{"chapter": 3, "black": [5, 7, 23, 25, 26, 33], "white": [6, 13, 15, 16, 24], "mark": 6, "n": 3},  # 35 Three moves
	{"chapter": 3, "black": [48, 54, 55, 58, 64, 66, 74], "white": [47, 56, 57, 65], "mark": 47, "n": 3},  # 36 Three moves
	{"chapter": 3, "black": [14, 16, 26, 33, 34], "white": [15, 24, 25], "mark": 15, "n": 3},  # 37 Three moves
	{"chapter": 3, "black": [4, 21, 23, 31], "white": [11, 13, 22], "mark": 13, "n": 3},  # 38 Three moves
	{"chapter": 3, "black": [5, 11, 14, 22], "white": [2, 3, 4, 12, 13], "mark": 2, "n": 3},  # 39 Three moves
	{"chapter": 4, "black": [2, 10, 11, 18, 19], "white": [3, 12, 20, 27, 28], "mark": 2, "n": 0, "region": [0, 1, 9]},  # 40 Two eyes
	{"chapter": 4, "black": [68, 69, 70, 71, 77], "white": [59, 60, 61, 62, 67, 76], "mark": 68, "n": 0, "region": [78, 79, 80]},  # 41 Two eyes
	{"chapter": 4, "black": [4, 5, 14, 15, 16, 17, 24], "white": [3, 13, 23, 25, 26, 33], "mark": 4, "n": 0, "region": [6, 7, 8]},  # 42 Two eyes
	{"chapter": 4, "black": [9, 11, 18, 19, 20, 21], "white": [2, 12, 22, 27, 28, 29, 30], "mark": 9, "n": 0, "region": [0, 1, 10]},  # 43 Two eyes
	{"chapter": 4, "black": [59, 60, 61, 62, 69, 71], "white": [50, 51, 52, 53, 58, 68, 78], "mark": 59, "n": 0, "region": [70, 79, 80]},  # 44 Two eyes
	{"chapter": 4, "black": [36, 45, 54, 55, 64, 65, 74], "white": [27, 37, 46, 56, 66, 75], "mark": 36, "n": 0, "region": [63, 72, 73]},  # 45 Two eyes
	{"chapter": 4, "black": [53, 60, 61, 62, 69, 70, 78], "white": [44, 51, 52, 59, 68, 77], "mark": 53, "n": 0, "region": [71, 79, 80]},  # 46 Two eyes
	{"chapter": 4, "black": [45, 46, 47, 55, 64, 73], "white": [36, 37, 38, 48, 56, 65, 74], "mark": 45, "n": 0, "region": [54, 63, 72]},  # 47 Two eyes
	{"chapter": 4, "black": [7, 8, 16, 25, 34, 43, 44], "white": [6, 15, 24, 33, 42, 52, 53], "mark": 7, "n": 0, "region": [17, 26, 35]},  # 48 Two eyes
	{"chapter": 4, "black": [4, 5, 6, 7, 14, 15, 24, 25], "white": [3, 13, 23, 26, 33, 34], "mark": 4, "n": 0, "region": [8, 16, 17]},  # 49 Two eyes
	{"chapter": 5, "black": [5, 14, 24, 34, 35], "white": [6, 15, 16, 25, 26], "mark": 6, "n": 0, "region": [7, 8, 17]},  # 50 One eye
	{"chapter": 5, "black": [4, 13, 23, 24, 25, 26], "white": [5, 14, 15, 16, 17], "mark": 5, "n": 0, "region": [6, 7, 8]},  # 51 One eye
	{"chapter": 5, "black": [51, 52, 53, 59, 68, 78], "white": [60, 61, 62, 69, 71], "mark": 60, "n": 0, "region": [70, 79, 80]},  # 52 One eye
	{"chapter": 5, "black": [45, 46, 56, 57, 67, 76], "white": [54, 55, 63, 64, 65, 66, 75], "mark": 54, "n": 0, "region": [72, 73, 74]},  # 53 One eye
	{"chapter": 5, "black": [4, 12, 21, 27, 28, 29], "white": [2, 3, 10, 11, 18, 19, 20], "mark": 2, "n": 0, "region": [0, 1, 9]},  # 54 One eye
	{"chapter": 5, "black": [5, 14, 22, 26, 32, 33, 34], "white": [6, 7, 15, 23, 24, 25], "mark": 6, "n": 0, "region": [8, 16, 17]},  # 55 One eye
	{"chapter": 5, "black": [51, 52, 59, 62, 67, 76], "white": [60, 61, 68, 69, 77, 78, 79], "mark": 60, "n": 0, "region": [70, 71, 80]},  # 56 One eye
	{"chapter": 5, "black": [43, 44, 51, 59, 68, 77], "white": [52, 53, 60, 61, 62, 69, 70, 78], "mark": 52, "n": 0, "region": [71, 79, 80]},  # 57 One eye
	{"chapter": 5, "black": [44, 52, 59, 60, 61, 67, 76], "white": [53, 62, 68, 69, 70, 71, 77], "mark": 53, "n": 0, "region": [78, 79, 80]},  # 58 One eye
	{"chapter": 5, "black": [6, 14, 23, 33, 42, 44, 52], "white": [7, 15, 16, 24, 25, 34, 35, 43], "mark": 7, "n": 0, "region": [8, 17, 26]},  # 59 One eye
]
# END GENERATED PROBLEMS


## The one first move that works in each position. Proven by tools/verify_problems.py, which also
## compares this list with its own search; tests/test_problems.gd proves it again where it can.
const ANSWERS := [31, 73, 13, 48, 41, 39, 32, 28, 40, 40,
	74, 62, 18, 70, 25, 35, 73, 27, 23, 7,
	40, 25, 1, 54, 73, 61, 76, 18, 5, 26,
	14, 15, 34, 66, 20, 14, 38, 23, 12, 21,
	0, 79, 7, 1, 79, 72, 80, 63, 26, 17,
	8, 7, 79, 73, 0, 17, 71, 80, 79, 17]


static func count() -> int:
	return LIST.size()


static func chapter_of(i: int) -> int:
	return int(LIST[i]["chapter"])


static func start(i: int) -> Dictionary:
	var p: Dictionary = LIST[i]
	return R.from_position(p["black"], p["white"], 0)


## Legal replay of a saved log; {} if anything is garbage or not legal.
static func replay(i: int, log: Variant) -> Dictionary:
	if typeof(log) != TYPE_ARRAY or (log as Array).size() > MAX_STEPS:
		return {}
	var st := start(i)
	for raw in log:
		var code := _code(raw)
		if code < 0:
			return {}
		if code != PASS and (not _in_play(i, code) or R.why_not(st, code) != ""):
			return {}
		st = R.play(st, code)
	return st


static func status(i: int, st: Dictionary) -> String:
	if (st["log"] as Array).is_empty():
		return "play"  # every start has a move that works: proven by tools/verify_problems.py
	var ch := chapter_of(i)
	if _captured(i, st):
		return "solved" if _attacker_wins(ch) else "failed"
	if st["counting"]:
		return "failed"
	if ch == 0 or ch == 1 or ch == 3:
		var k := int(LIST[i]["n"]) - _blacks(st)
		if k <= 0 or (int(st["turn"]) == 0 and _breaths(i, st) > k):
			return "failed"
		if int(st["turn"]) == 0:
			return "play" if _any_work(i, st) else "failed"
		return "play" if _take(i, st, k) else "failed"
	if ch == 2:
		var w := 2 - _whites(st)
		if _whites(st) >= 2:
			return "solved"
		if int(st["turn"]) == 0:
			return "play" if _any_work(i, st) else "failed"
		return "failed" if _save(i, st, w) else "play"
	if int(st["turn"]) == 0:
		return "play" if _any_work(i, st) else "failed"
	var r := _outcome(i, st, _trailing_passes(st), 40)
	if r == 0:
		return "solved" if ch == 4 else "failed"
	if r == 1:
		return "failed" if ch == 4 else "solved"
	return "play"


## Does black's point keep the promise from here (black to move)?
static func works(i: int, st: Dictionary, point: int) -> bool:
	if (st["log"] as Array).is_empty():
		return point == ANSWERS[i]
	if int(st["turn"]) != 0 or point == PASS or st["counting"] or _captured(i, st):
		return false
	if not _in_play(i, point) or R.why_not(st, point) != "":
		return false
	var nst := R.play(st, point)
	var ch := chapter_of(i)
	if ch == 0 or ch == 1 or ch == 3:
		var k := int(LIST[i]["n"]) - _blacks(st)
		return k > 0 and _take(i, nst, k - 1)
	if ch == 2:
		return not _save(i, nst, 2 - _whites(st))
	var r := _outcome(i, nst, 0, 40)
	return r == 0 if ch == 4 else r == 1


## Black's first working point from here, -1 if none.
static func hint(i: int, st: Dictionary) -> int:
	if int(st["turn"]) != 0 or st["counting"]:
		return -1
	if (st["log"] as Array).is_empty():
		return ANSWERS[i]
	for p in _near_first(i, st):
		if p != PASS and works(i, st, p):
			return p
	return -1


## White's reply after black's move: the reply that defeats a failed attempt (easy to see:
## takes black stones, then extends to the most breaths), or the one that lasts longest.
static func answer(i: int, st: Dictionary) -> int:
	if int(st["turn"]) != 1 or st["counting"] or _captured(i, st):
		return PASS
	var ch := chapter_of(i)
	var order: Array = []
	for p in _moves(i, st):
		var child := _child(st, p)
		order.append([_taken_by(st, child) * 100 + _breaths(i, child), p, child])
	order.sort_custom(_by_key)
	# failed attempt: the defeating reply with the highest key (the search stops at the first)
	for e in order:
		if _defeats(i, st, e[2]):
			return int(e[1])
	# the attempt works: the reply that lasts longest
	var best := PASS
	var best_score := -1
	for e in order:
		var child: Dictionary = e[2]
		var p: int = e[1]
		var score := 0
		if ch == 0 or ch == 1 or ch == 3:
			score = _need(i, child, int(LIST[i]["n"]) - _blacks(st)) * 100 + _breaths(i, child)
		elif ch == 2:
			score = _breaths(i, child)
		else:
			score = (1000 if p != PASS else 0) + _region_empty(i, child)
		if score > best_score or (score == best_score and p < best):
			best_score = score
			best = p
	return best


static func _by_key(a: Array, b: Array) -> bool:
	if int(a[0]) != int(b[0]):
		return int(a[0]) > int(b[0])
	return int(a[1]) < int(b[1])


## Why a white reply defeated black: "taken" (white took black stones), "out" (the marked
## white group now has the breaths shown), "dead" (black's marked group cannot be saved),
## "alive" (white's marked group cannot be taken). breaths: marked group, after the reply.
static func why_failed(i: int, before_st: Dictionary, reply: int) -> Dictionary:
	var after := R.play(before_st, reply)
	var ch := chapter_of(i)
	var taken := _taken_by(before_st, after)
	var breaths := _breaths(i, after)
	var kind := "taken"
	if taken == 0:
		kind = "out" if (ch == 0 or ch == 1 or ch == 3) else ("dead" if (ch == 2 or ch == 4) else "alive")
	return {"kind": kind, "breaths": breaths}


## Lines already proven, by position, moves left and log. Only the main thread asks.
static var _known := {}
const KNOWN_MAX := 20000


# ── solver internals (pure functions of rules.gd states) ───────────────────

static func _code(raw: Variant) -> int:
	var t := typeof(raw)
	if t == TYPE_INT:
		var v: int = raw
		return v if v >= 0 and v <= PASS else -1
	if t == TYPE_FLOAT:
		var f: float = raw
		if f == floor(f) and f >= 0.0 and f <= float(PASS):
			return int(f)
	return -1


## The solver's own pass: the turn passes and the log records it, but the game does not
## end after two passes (the Python reference does not end it either; 4 and 5 end on two).
static func _child(st: Dictionary, p: int) -> Dictionary:
	if p != PASS:
		return R.play(st, p)
	var n := {
		"head": st["head"],
		"log": (st["log"] as Array).duplicate(),
		"board": st["board"],
		"turn": 1 - int(st["turn"]),
		"caps": st["caps"],
		"passes": int(st["passes"]) + 1,
		"counting": false,
		"seen": st["seen"],
	}
	(n["log"] as Array).append(PASS)
	return n


static func _tgt(i: int) -> int:
	# the colour of the marked group: black in 2 and 4, white in 0, 1, 3 and 5
	var ch := chapter_of(i)
	return BLACK if (ch == 2 or ch == 4) else WHITE


static func _attacker_wins(ch: int) -> bool:
	# chapters where the marked group must be taken (solved on capture)
	return ch == 0 or ch == 1 or ch == 3 or ch == 5


static func _mark(i: int) -> int:
	return int(LIST[i]["mark"])


static func _captured(i: int, st: Dictionary) -> bool:
	return int(st["board"][_mark(i)]) != _tgt(i)


static func _blacks(st: Dictionary) -> int:
	return int((st["log"] as Array).size() + 1) / 2


static func _whites(st: Dictionary) -> int:
	return int((st["log"] as Array).size()) / 2


static func _trailing_passes(st: Dictionary) -> int:
	var log: Array = st["log"]
	var n := 0
	for k in range(log.size() - 1, -1, -1):
		if int(log[k]) != PASS or n == 2:
			break
		n += 1
	return n


static func _count(board: Array, colour: int) -> int:
	var n := 0
	for v in board:
		if int(v) == colour:
			n += 1
	return n


static func _taken_by(before: Dictionary, after: Dictionary) -> int:
	return maxi(0, _count(before["board"], BLACK) - _count(after["board"], BLACK))


static func _breaths(i: int, st: Dictionary) -> int:
	if _captured(i, st):
		return 0
	var g: Dictionary = R.group(st["board"], _mark(i))
	return (g["breaths"] as Array).size()


static func _region_empty(i: int, st: Dictionary) -> int:
	var n := 0
	for p in _region(i):
		if int(st["board"][p]) == 0:
			n += 1
	return n


## The points a two-eyes or one-eye position is played on; empty for the other chapters.
static func region_of(i: int) -> Array:
	return _region(i)


static func _region(i: int) -> Array:
	return LIST[i].get("region", [])


## Chapters 4 and 5 are played only inside their region.
static func _in_play(i: int, p: int) -> bool:
	var pts := _region(i)
	return pts.is_empty() or pts.has(p)


## Legal points (region only in 4 and 5, nearest the mark first), then PASS.
static func _moves(i: int, st: Dictionary) -> Array:
	var pts: Array = _region(i)
	if pts.is_empty():
		pts = range(81)
	var m := _mark(i)
	var order: Array = []
	for p in pts:
		if R.why_not(st, p) == "":
			var d: int = absi(int(p) / 9 - m / 9) + absi(int(p) % 9 - m % 9)
			order.append([d, int(p)])
	order.sort()
	var out: Array = []
	for pair in order:
		out.append(pair[1])
	out.append(PASS)
	return out


static func _need(i: int, child: Dictionary, k_max: int) -> int:
	# fewest black moves from child (black to move) that take the group, or k_max + 1
	for k in range(1, k_max + 1):
		if _take(i, child, k):
			return k
	return k_max + 1


## Would this white reply defeat the failed black move that led to before?
static func _defeats(i: int, before: Dictionary, child: Dictionary) -> bool:
	var ch := chapter_of(i)
	if ch == 0 or ch == 1 or ch == 3:
		return not _take(i, child, int(LIST[i]["n"]) - _blacks(before))
	if ch == 2:
		return _save(i, child, 2 - _whites(before) - 1)
	var r := _outcome(i, child, _trailing_passes(child), 40)
	return r == 1 if ch == 4 else r == 0


static func _any_work(i: int, st: Dictionary) -> bool:
	return hint(i, st) >= 0


## The moves of a side, those on and next to the marked group's breaths first: most answers are
## found there, and then the others need no proof.
static func _near_first(i: int, st: Dictionary) -> Array:
	var breaths: Array = R.group(st["board"], _mark(i))["breaths"]
	var near: Array = []
	var far: Array = []
	for p in _moves(i, st):
		(near if _beside(p, breaths) else far).append(p)
	return near + far


## Black (attacker, 0-3 and 5 black; in 2 white) takes the marked group within k black
## moves, with black to move when st.turn is 0. Turn 1 means white to move.
static func _take(i: int, st: Dictionary, k: int) -> bool:
	if _captured(i, st):
		return true
	if k <= 0:
		return false
	if k == 1 and int(st["turn"]) == 0:
		return _take_now(i, st, k)
	# The same line is asked about several times in one turn (status, works, answer).
	var key := [i, k, st["log"]]
	if _known.has(key):
		return _known[key]
	var found := _take_now(i, st, k)
	if _known.size() >= KNOWN_MAX:
		_known.clear()
	_known[key] = found
	return found


## Does a legal stone on p take the marked group at once?
static func _takes_mark(st: Dictionary, p: int, m: int) -> bool:
	var pv: Dictionary = R.preview(st, p)
	return pv["why"] == "" and m in pv["takes"]


static func _beside(p: int, breaths: Array) -> bool:
	return p < R.CELLS and (p in breaths or R.neighbours(p).any(func(n: int) -> bool: return n in breaths))


static func _take_now(i: int, st: Dictionary, k: int) -> bool:
	var m := _mark(i)
	if int(st["turn"]) == 0:
		var breaths: Array = (R.group(st["board"], m)["breaths"] as Array)
		if breaths.size() > k:
			return false
		if k == 1:
			for p in breaths:
				if _takes_mark(st, p, m):
					return true
			return false
		for p in _near_first(i, st):
			if _take(i, _child(st, p), k - 1):
				return true
		return false
	for p in _near_first(i, st):
		if not _take(i, _child(st, p), k):
			return false
	return true


## White (attacker in 2) takes the marked black group within w white moves.
static func _save(i: int, st: Dictionary, w: int) -> bool:
	if _captured(i, st):
		return true
	if w <= 0:
		return false
	if int(st["turn"]) == 1:
		if w == 1:
			var breaths: Array = (R.group(st["board"], _mark(i))["breaths"] as Array)
			if breaths.size() != 1:
				return false
			var p: int = breaths[0]
			return _takes_mark(st, p, _mark(i))
		for p in _near_first(i, st):
			if _save(i, _child(st, p), w - 1):
				return true
		return false
	for p in _near_first(i, st):
		if not _save(i, _child(st, p), w):
			return false
	return true


## Region game. 1 = the marked group is taken, 0 = alive at the end (two passes), -1 = the
## depth limit was reached first (never accepted in the data).
static func _outcome(i: int, st: Dictionary, passes: int, depth: int) -> int:
	if _captured(i, st):
		return 1
	if passes >= 2:
		return 0
	if depth == 0:
		return -1
	var attacker_turn := 0 if _attacker_colour(i) == BLACK else 1
	var is_attacker := int(st["turn"]) == attacker_turn
	var unknown := false
	for p in _moves(i, st):
		var np := passes + 1 if p == PASS else 0
		var r := _outcome(i, _child(st, p), np, depth - 1)
		if is_attacker:
			if r == 1:
				return 1
		elif r == 0:
			return 0
		if r == -1:
			unknown = true
	if unknown:
		return -1
	return 0 if is_attacker else 1


static func _attacker_colour(i: int) -> int:
	return WHITE if _tgt(i) == BLACK else BLACK
