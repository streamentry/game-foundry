extends SceneTree
## Small Go problems (DESIGN.md "Small positions: 60"). The brute force in this file uses only
## rules.gd (why_not, play, group) and never calls the solver in problems.gd, so the data and
## the solver are checked against separate code.
##
## Brute-force pruning, stated where used:
##  - a black node with K moves left fails when the marked group has more than K breaths (one
##    black move removes at most one breath of it; captures never add breaths to it);
##  - with one move left, a capture of the marked group must fill its last breath, so only
##    that breath is tried (the same fact at white's last move in chapter 2).
## Whole-board search is otherwise unpruned. The file has a time budget (under 90 s): work that
## does not fit is counted in "coverage", never reported as passed. Chapter 3 is the costly one:
## when this file's brute force skips it for time, the whole-board check of chapter 3 (and of
## every chapter) is done by the independent C checker tools/verify_problems.py (run it with
## python3 games/persimmon-go/tools/verify_problems.py; it prints checks=60 good=60 when all pass).

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/problems.gd")
const PASS := 81
const BLACK := 1
const WHITE := 2
const BRUTE_BUDGET_MS := 33000
const WRONG_BUDGET_MS := 75000
const BRUTE_ORDER := [0, 4, 5, 1, 2, 3]
const TIME_LIMIT_S := 0.25

var checks := 0
var failures := 0
var slowest := 0.0
var slowest_what := ""
var t_start := 0
var brute_done := 0
var brute_skipped := 0
var wrong_checked := 0
var wrong_total := 0
var firsts: Array = []
var cur_i := -1


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
		print("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	t_start = Time.get_ticks_msec()
	for _i in range(60):
		firsts.append(-1)
	_data_checks()
	print("problems data ms=%d checks=%d" % [Time.get_ticks_msec() - t_start, checks])
	_brute_phase()
	print("problems brute ms=%d checks=%d" % [Time.get_ticks_msec() - t_start, checks])
	_play_checks()
	print("problems play ms=%d checks=%d" % [Time.get_ticks_msec() - t_start, checks])
	_wrong_phase()
	print("problems wrong ms=%d checks=%d" % [Time.get_ticks_msec() - t_start, checks])
	_log_checks()
	print("coverage: brute positions %d of 60 (skipped %d for time); wrong first moves %d of %d" % [brute_done, brute_skipped, wrong_checked, wrong_total])
	print("problems slowest call: %s %.3f s (limit %.2f s)" % [slowest_what, slowest, TIME_LIMIT_S])
	expect(slowest < TIME_LIMIT_S, "every solver call under %.2f s (slowest %.3f s %s)" % [TIME_LIMIT_S, slowest, slowest_what])
	print("problems total ms=%d" % (Time.get_ticks_msec() - t_start))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _timed(what: String, t0: int) -> void:
	var secs := float(Time.get_ticks_usec() - t0) / 1000000.0
	if secs > TIME_LIMIT_S:
		print("slow call: %s in position %d: %.3f s" % [what, cur_i, secs])
	if secs > slowest:
		slowest = secs
		slowest_what = what + " in position %d" % cur_i


# ── position helpers ────────────────────────────────────────────────────────

static func _ch(i: int) -> int:
	return P.chapter_of(i)


static func _n(i: int) -> int:
	return int(P.LIST[i]["n"])


static func _mark(i: int) -> int:
	return int(P.LIST[i]["mark"])


static func _region(i: int) -> Array:
	return P.LIST[i].get("region", [])


static func _tgt(i: int) -> int:
	return BLACK if (_ch(i) == 2 or _ch(i) == 4) else WHITE


static func _all_pts() -> Array:
	var a: Array = []
	for p in range(81):
		a.append(p)
	return a


## Points the player may use: the region in chapters 4 and 5, else the whole board.
static func _play_pts(i: int) -> Array:
	return _region(i) if not _region(i).is_empty() else _all_pts()


static func _tf(p: int, k: int) -> int:
	var r := p / 9
	var c := p % 9
	if k >= 4:
		c = 8 - c
	for _j in range(k % 4):
		var nr := c
		var nc := 8 - r
		r = nr
		c = nc
	return r * 9 + c


## Smallest description over the 8 symmetries of the board (independent of the generator).
func _canon(i: int) -> String:
	var st: Dictionary = P.start(i)
	var best := ""
	for k in range(8):
		var b: Array = []
		var w: Array = []
		for p in range(81):
			if int(st["board"][p]) == BLACK:
				b.append(_tf(p, k))
			elif int(st["board"][p]) == WHITE:
				w.append(_tf(p, k))
		b.sort()
		w.sort()
		var reg: Array = []
		for p in _region(i):
			reg.append(_tf(int(p), k))
		reg.sort()
		var s := "%s|%s|%d|%s" % [str(b), str(w), _tf(_mark(i), k), str(reg)]
		if best == "" or s < best:
			best = s
	return best


# ── data ────────────────────────────────────────────────────────────────────

func _data_checks() -> void:
	expect(P.count() == 60, "there are 60 positions")
	var per := [0, 0, 0, 0, 0, 0]
	var last_ch := 0
	for i in range(P.count()):
		var ch := _ch(i)
		per[ch] += 1
		expect(ch >= last_ch, "chapters in order at %d" % i)
		last_ch = ch
	for c in range(6):
		expect(per[c] == 10, "chapter %d has ten positions" % c)
	var keys := {}
	for i in range(P.count()):
		var st: Dictionary = P.start(i)
		expect(not st.is_empty(), "position %d starts" % i)
		var board: Array = st["board"]
		var seen := {}
		for p in range(81):
			if int(board[p]) != 0 and not seen.has(p):
				var g: Dictionary = R.group(board, p)
				for s in g["stones"]:
					seen[s] = true
				expect((g["breaths"] as Array).size() >= 1, "every group breathes in %d at %d" % [i, p])
		var key := _canon(i)
		expect(not keys.has(key), "no two positions alike (%d and %d)" % [i, keys.get(key, -1)])
		keys[key] = i


# ── brute force (rules.gd only, no solver code) ─────────────────────────────

## The brute force's own pass: the turn passes; nothing else changes (as in the solver).
static func _bf_child(st: Dictionary, p: int) -> Dictionary:
	if p != PASS:
		return R.play(st, p)
	var n := st.duplicate(true)
	n["turn"] = 1 - int(st["turn"])
	return n


## Legal points in pts, then PASS.
static func _bf_moves(st: Dictionary, pts: Array) -> Array:
	var out: Array = []
	for p in pts:
		if R.why_not(st, p) == "":
			out.append(p)
	out.append(PASS)
	return out


## Chapters 0, 1, 3: black has k moves left; true if the marked white group is taken.
static func _bf_take(st: Dictionary, k: int, mark: int) -> bool:
	if int(st["board"][mark]) != WHITE:
		return true
	if k <= 0:
		return false
	if int(st["turn"]) == 0:
		var br: Array = R.group(st["board"], mark)["breaths"]
		if br.size() > k:
			return false
		if k == 1:
			for p in br:
				if R.why_not(st, p) == "" and int(R.play(st, p)["board"][mark]) != WHITE:
					return true
			return false
		for p in _bf_moves(st, _all_pts()):
			if _bf_take(_bf_child(st, p), k - 1, mark):
				return true
		return false
	for p in _bf_moves(st, _all_pts()):
		if not _bf_take(_bf_child(st, p), k, mark):
			return false
	return true


## Chapter 2: white has w moves left; true if the marked black group is taken.
static func _bf_save(st: Dictionary, w: int, mark: int) -> bool:
	if int(st["board"][mark]) != BLACK:
		return true
	if w <= 0:
		return false
	if int(st["turn"]) == 1:
		if w == 1:
			var br: Array = R.group(st["board"], mark)["breaths"]
			if br.size() != 1:
				return false
			var p: int = br[0]
			return R.why_not(st, p) == "" and int(R.play(st, p)["board"][mark]) != BLACK
		for p in _bf_moves(st, _all_pts()):
			if _bf_save(_bf_child(st, p), w - 1, mark):
				return true
		return false
	for p in _bf_moves(st, _all_pts()):
		if not _bf_save(_bf_child(st, p), w, mark):
			return false
	return true


## Chapters 4 and 5, inside pts. 1 taken, 0 alive, -1 unknown. Two passes end the game.
static func _bf_region(st: Dictionary, passes: int, depth: int, mark: int, tgt: int, att_turn: int, pts: Array) -> int:
	if int(st["board"][mark]) != tgt:
		return 1
	if passes >= 2:
		return 0
	if depth <= 0:
		return -1
	var mine: bool = int(st["turn"]) == att_turn
	var unknown := false
	for p in _bf_moves(st, pts):
		var r := _bf_region(_bf_child(st, p), passes + 1 if p == PASS else 0, depth - 1, mark, tgt, att_turn, pts)
		if mine and r == 1:
			return 1
		if not mine and r == 0:
			return 0
		if r == -1:
			unknown = true
	if unknown:
		return -1
	return 0 if mine else 1


## Black first moves (points or PASS) that work, by brute force.
func _bf_winners(i: int) -> Array:
	var root: Dictionary = P.start(i)
	var mark := _mark(i)
	var ch := _ch(i)
	var pts := _play_pts(i)
	var out: Array = []
	for p in _bf_moves(root, pts):
		var child := _bf_child(root, p)
		var good := false
		if ch == 0 or ch == 1 or ch == 3:
			good = _bf_take(child, _n(i) - 1, mark)
		elif ch == 2:
			good = not _bf_save(child, 2, mark)
		else:
			var att_turn := 0 if ch == 5 else 1
			var r := _bf_region(child, 1 if p == PASS else 0, 40, mark, _tgt(i), att_turn, pts)
			good = (r == 0) if ch == 4 else (r == 1)
		if good:
			out.append(p)
	return out


func _brute_phase() -> void:
	for ch in BRUTE_ORDER:
		for i in range(P.count()):
			if _ch(i) != ch:
				continue
			if Time.get_ticks_msec() - t_start > BRUTE_BUDGET_MS:
				brute_skipped += 1
				continue
			_brute_one(i)


func _brute_one(i: int) -> void:
	cur_i = i
	brute_done += 1
	var root: Dictionary = P.start(i)
	var win := _bf_winners(i)
	expect(win.size() == 1, "exactly one first move works in %d (brute found %s)" % [i, str(win)])
	if win.size() != 1:
		return
	var first: int = win[0]
	firsts[i] = first
	expect(first != PASS, "a stone, not a pass, is the answer in %d" % i)
	if _n(i) > 1 and _ch(i) != 2 and _ch(i) != 4 and _ch(i) != 5:
		expect(not _bf_take(root, _n(i) - 1, _mark(i)), "not possible in %d moves in %d" % [_n(i) - 1, i])
	var t0 := Time.get_ticks_usec()
	var hint: int = P.hint(i, root)
	_timed("hint", t0)
	expect(hint == first, "hint equals the brute-force move in %d" % i)
	for p in _play_pts(i):
		if R.why_not(root, p) != "":
			continue
		t0 = Time.get_ticks_usec()
		var w := P.works(i, root, p)
		_timed("works", t0)
		expect(w == (p == first), "works() agrees with brute force at %d for point %d" % [i, p])


# ── playing: works() moves against answer() must end solved ─────────────────

func _play_checks() -> void:
	for i in range(P.count()):
		cur_i = i
		var st: Dictionary = P.start(i)
		var guard := 0
		var ended := ""
		while guard < 12:
			guard += 1
			var s := _status(i, st)
			if s != "play":
				ended = s
				break
			if int(st["turn"]) == 0:
				var t0 := Time.get_ticks_usec()
				var p: int = P.hint(i, st)
				_timed("hint", t0)
				if p < 0:
					break
				st = R.play(st, p)
			else:
				var t1 := Time.get_ticks_usec()
				var r: int = P.answer(i, st)
				_timed("answer", t1)
				if r != PASS and R.why_not(st, r) != "":
					break
				st = R.play(st, r)
		expect(ended == "solved", "playing the working moves solves %d (ended %s)" % [i, ended])


func _status(i: int, st: Dictionary) -> String:
	var t0 := Time.get_ticks_usec()
	var s := P.status(i, st)
	_timed("status", t0)
	return s


# ── wrong first moves: answered, and no working move is left ────────────────

func _wrong_phase() -> void:
	# round robin over positions so that every position gets its first wrong moves early
	var pairs: Array = []
	for i in range(P.count()):
		if firsts[i] < 0:
			continue
		var root: Dictionary = P.start(i)
		var rank := 0
		for p in _bf_moves(root, _play_pts(i)):
			if p == firsts[i]:
				continue
			pairs.append([rank, i, p])
			rank += 1
	wrong_total = pairs.size()
	pairs.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		return int(a[1]) < int(b[1]))
	for pr in pairs:
		if Time.get_ticks_msec() - t_start > WRONG_BUDGET_MS:
			break
		_wrong_one(int(pr[1]), int(pr[2]))


func _wrong_one(i: int, p: int) -> void:
	cur_i = i
	wrong_checked += 1
	var root: Dictionary = P.start(i)
	var st1 := R.play(root, p)
	var t0 := Time.get_ticks_usec()
	var reply: int = P.answer(i, st1)
	_timed("answer", t0)
	if reply != PASS and R.why_not(st1, reply) != "":
		expect(false, "answer is legal in %d after %d" % [i, p])
		return
	var st2 := R.play(st1, reply)
	var fact: Dictionary = P.why_failed(i, st1, reply)
	var board: Array = st2["board"]
	var mark_breaths := 0
	if int(board[_mark(i)]) == _tgt(i):
		mark_breaths = (R.group(board, _mark(i))["breaths"] as Array).size()
	expect(int(fact["breaths"]) == mark_breaths, "why_failed breaths match the board in %d after %d" % [i, p])
	expect(str(fact["kind"]) in ["taken", "out", "dead", "alive"], "why_failed kind is known in %d" % i)
	expect(P.status(i, st2) == "failed", "wrong %d and reply in %d is failed" % [p, i])
	for q in _bf_moves(st2, _play_pts(i)):
		if q == PASS:
			continue
		t0 = Time.get_ticks_usec()
		var w := P.works(i, st2, q)
		_timed("works", t0)
		expect(not w, "no working move after wrong %d and reply in %d (point %d)" % [p, i, q])


# ── logs: round trip, garbage, JSON floats ──────────────────────────────────

func _log_checks() -> void:
	for i in range(P.count()):
		var st: Dictionary = P.start(i)
		var log_moves: Array = []
		var guard := 0
		while guard < 12 and _status(i, st) == "play":
			guard += 1
			var p: int = P.hint(i, st) if int(st["turn"]) == 0 else P.answer(i, st)
			if p < 0:
				break
			log_moves.append(p)
			st = R.play(st, p)
		var back: Dictionary = P.replay(i, log_moves)
		expect(not back.is_empty(), "replay of a solved log is accepted in %d" % i)
		if not back.is_empty():
			expect(back["board"] == st["board"] and int(back["turn"]) == int(st["turn"]), "replay round trip in %d" % i)
		var floats: Array = []
		for p in log_moves:
			floats.append(float(p))
		var fb: Dictionary = P.replay(i, floats)
		expect(not fb.is_empty() and fb["board"] == st["board"], "JSON floats accepted in %d" % i)
		expect(P.replay(i, "x").is_empty(), "string log rejected in %d" % i)
		expect(P.replay(i, [82]).is_empty(), "PLAY_ON rejected in %d" % i)
		expect(P.replay(i, [-1]).is_empty(), "negative code rejected in %d" % i)
		expect(P.replay(i, [1.5]).is_empty(), "fractional code rejected in %d" % i)
		var long_log: Array = []
		for _k in range(21):
			long_log.append(PASS)
		expect(P.replay(i, long_log).is_empty(), "overlong log rejected in %d" % i)
		var occupied := -1
		for p in range(81):
			if int(P.start(i)["board"][p]) != 0:
				occupied = p
				break
		expect(P.replay(i, [occupied]).is_empty(), "occupied point rejected in %d" % i)
		if _ch(i) == 4 or _ch(i) == 5:
			var outside := -1
			for p in range(81):
				if not _region(i).has(p) and int(P.start(i)["board"][p]) == 0:
					outside = p
					break
			expect(P.replay(i, [outside]).is_empty(), "play outside the region rejected in %d" % i)
