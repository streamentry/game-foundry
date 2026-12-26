extends SceneTree
## Mill problems. The brute force here is a light copy of the board that uses rules.gd
## (R.steps-style moves, R.mills_closed, R.in_mill, R.adjacent). It never calls the solver in
## problems.gd, so the solver and the data are checked against separate code.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/problems.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("problems watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_data()
	print("problems data checks=%d ms=%d" % [checks, Time.get_ticks_msec() - t0])
	t0 = Time.get_ticks_msec()
	_brute_verify()
	print("problems brute checks=%d ms=%d" % [checks, Time.get_ticks_msec() - t0])
	t0 = Time.get_ticks_msec()
	_solver_agrees()
	print("problems solver checks=%d ms=%d" % [checks, Time.get_ticks_msec() - t0])
	t0 = Time.get_ticks_msec()
	_plans()
	print("problems plans checks=%d ms=%d" % [checks, Time.get_ticks_msec() - t0])
	print("problems checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ── light brute force (rules.gd only) ───────────────────────────────────────


## Legal steps for side (0 pale, 1 dark) on a light board.
func bf_steps(board: Array, side: int, hand: int) -> Array:
	var out: Array = []
	var who := side + 1
	if hand > 0:
		for p in R.N:
			if board[p] == 0:
				out.append(p)
		return out
	var fly := board.count(who) == 3
	for a in R.N:
		if board[a] != who:
			continue
		for b in R.N:
			if board[b] != 0 or b == a:
				continue
			if fly or b in R.adjacent(a):
				out.append(R.move_code(a, b))
	return out


func bf_after(board: Array, side: int, code: int) -> Array:
	var nb := board.duplicate()
	if R.kind(code) == "move":
		nb[R.from(code)] = 0
	nb[R.to(code)] = side + 1
	return nb


func bf_closes(board: Array, side: int, code: int) -> bool:
	return not R.mills_closed(board, side, R.from(code), R.to(code)).is_empty()


## Stones of value `victim` that may be taken now.
func bf_takes(board: Array, victim: int) -> Array:
	var all: Array = []
	var free: Array = []
	for p in R.N:
		if board[p] == victim:
			all.append(p)
			if not R.in_mill(board, p):
				free.append(p)
	return free if not free.is_empty() else all


## Every full dark turn: [board, dark hand].
func bf_replies(board: Array, hd: int) -> Array:
	var out: Array = []
	for m in bf_steps(board, 1, hd):
		var nb := bf_after(board, 1, m)
		var nhd := hd - (1 if R.kind(m) == "place" else 0)
		if bf_closes(board, 1, m):
			var takes := bf_takes(nb, 1)
			if not takes.is_empty():
				for t in takes:
					var tb := nb.duplicate()
					tb[t] = 0
					out.append([tb, nhd])
				continue
		out.append([nb, nhd])
	return out


func bf_win(board: Array, hp: int, hd: int, n: int) -> bool:
	if board.count(1) + hp < 3 or board.count(2) + hd < 3:
		return false
	var moves := bf_steps(board, 0, hp)
	if moves.is_empty():
		return false
	for m in moves:
		if bf_closes(board, 0, m):
			return true
	if n <= 1:
		return false
	for m in moves:
		if bf_keeps(board, hp, hd, m, n):
			return true
	return false


func bf_keeps(board: Array, hp: int, hd: int, m: int, n: int) -> bool:
	if bf_closes(board, 0, m):
		return true
	var nb := bf_after(board, 0, m)
	var nhp := hp - (1 if R.kind(m) == "place" else 0)
	var replies := bf_replies(nb, hd)
	if replies.is_empty():
		return false
	for r in replies:
		if not bf_win(r[0], nhp, r[1], n - 1):
			return false
	return true


## Dark to move on board: can dark stop pale within n_left turns? No reply counts as stopped.
func bf_refuted(board: Array, hp: int, hd: int, n_left: int) -> bool:
	var replies := bf_replies(board, hd)
	if replies.is_empty():
		return true
	for r in replies:
		if not bf_win(r[0], hp, r[1], n_left):
			return true
	return false


## Non-closing first steps that are not solutions and that would let pale close a mill if dark
## passed. Dark must have a reply, so that dark is the one who can stop it.
func bf_tempting(board: Array, hp: int, hd: int, sol: int) -> int:
	var count := 0
	for c in bf_steps(board, 0, hp):
		if c == sol or bf_closes(board, 0, c):
			continue
		var nb := bf_after(board, 0, c)
		var nhp := hp - (1 if R.kind(c) == "place" else 0)
		if bf_replies(nb, hd).is_empty():
			continue
		for m in bf_steps(nb, 0, nhp):
			if bf_closes(nb, 0, m):
				count += 1
				break
	return count


func board_of(st: Dictionary) -> Array:
	return st["board"]


func _checked(st: Dictionary, code: int) -> Dictionary:
	expect(R.is_legal(st, code), "step %d is legal" % code)
	return R.play(st, code)


## A closing step for the side to move, or -1.
func _closing_step(st: Dictionary) -> int:
	var side: int = st["turn"]
	for c in R.steps(st):
		if R.kind(c) != "take" and R.closes_mill(st["board"], side, R.from(c), R.to(c)):
			return c
	return -1


# ── checks ──────────────────────────────────────────────────────────────────


func _data() -> void:
	expect(P.count() == 4 * P.PER_CHAPTER, "48 problems (%d)" % P.count())
	expect(P.CHAPTERS.size() == 4 and P.PER_CHAPTER == 12, "four chapters of twelve")
	var keys := {}
	var rings_ok := {}
	var kinds := {}
	var landings := {}
	var placing_type := 0
	var moving_type := 0
	var previous := ["", -1, -1]
	for i in P.count():
		var row: Dictionary = P.LIST[i]
		var chapter := i / P.PER_CHAPTER
		var st: Dictionary = P.start(i)
		var board: Array = board_of(st)
		var hp: int = st["hand"][0]
		var hd: int = st["hand"][1]
		var pc: int = board.count(1)
		var dc: int = board.count(2)
		var n: int = row["n"]
		var legal := R.steps(st).size()
		for p in R.N:
			expect(not R.in_mill(board, p), "problem %d has no mill on the start board" % i)
		expect(pc + hp >= 3 and dc + hd >= 3, "problem %d: both sides have at least 3 stones" % i)
		var s_code: int = row["s"]
		var tempt := bf_tempting(board, hp, hd, s_code)
		match chapter:
			0:
				expect(n == 2 and hp == hd and hp >= 2 and hp <= 6, "problem %d: placing, equal hands 2..6, n 2" % i)
				expect(pc == dc and pc + hp == 9 and dc + hd == 9, "problem %d: 9 stones a side" % i)
				expect(hp > 0, "problem %d is a placing position" % i)
			1:
				expect(n == 2 and hp == 0 and hd == 0, "problem %d: moving, hands empty, n 2" % i)
				expect(pc >= 4 and pc <= 7 and dc >= 4 and dc <= 7, "problem %d: 4 to 7 stones a side" % i)
			2:
				expect(n == 2 and hp == 0 and hd == 0, "problem %d: flying, hands empty, n 2" % i)
				expect(pc == 3 and dc >= 4 and dc <= 7, "problem %d: pale 3, dark 4 to 7" % i)
			3:
				expect(n == 3, "problem %d: three turns" % i)
				if hp > 0:
					placing_type += 1
					expect(hp == hd and hp >= 2 and hp <= 6 and pc == 9 - hp and dc == 9 - hd, "problem %d: placing-type counts" % i)
				else:
					moving_type += 1
					expect(pc >= 3 and pc <= 7 and dc >= 4 and dc <= 7, "problem %d: moving-type counts" % i)
		if chapter == 3 and i % P.PER_CHAPTER >= 3:
			expect(tempt >= 1, "problem %d (from the 4th of its chapter) has a tempting step" % i)
		# ordering inside a chapter: (tempting, legal) ascending
		if i % P.PER_CHAPTER > 0:
			var ordered: bool = previous[1] < tempt or (previous[1] == tempt and previous[2] <= legal)
			expect(ordered, "problem %d keeps the (tempting, legal) order in its chapter" % i)
		previous = [str(chapter), tempt, legal]
		var key := _sym_key(board, hp, hd, n)
		expect(not keys.has(key), "problem %d is not a symmetry copy of another" % i)
		keys[key] = true
		var land := _landing(s_code)
		var ring := land / 8
		var chapter_key := str(chapter)
		rings_ok[chapter_key] = rings_ok.get(chapter_key, {})
		rings_ok[chapter_key][ring] = true
		kinds[chapter_key] = kinds.get(chapter_key, {})
		kinds[chapter_key][R.adjacent(land).size()] = true
		landings[chapter_key] = landings.get(chapter_key, {})
		landings[chapter_key][land] = int(landings[chapter_key].get(land, 0)) + 1
	expect(placing_type == 6 and moving_type == 6, "chapter 3 mixes 6 placing and 6 moving positions")
	for c in 4:
		var k := str(c)
		expect(rings_ok[k].size() >= 2, "chapter %d: solutions on at least two rings" % c)
		expect(kinds[k].size() >= 2, "chapter %d: solutions on at least two kinds of point" % c)
		for land in landings[k]:
			expect(landings[k][land] <= 4, "chapter %d: at most 4 solutions land on point %d" % [c, land])


func _landing(code: int) -> int:
	return R.to(code)


func _sym_key(board: Array, hp: int, hd: int, n: int) -> String:
	var best := ""
	for flip in 2:
		for rot in 4:
			for swap in 2:
				var nb: Array = []
				nb.resize(R.N)
				for p in R.N:
					var ring := p / 8
					var spot := p % 8
					var s := (2 - spot) % 8 if flip == 1 else spot
					s = (s + 2 * rot) % 8
					var r := 2 - ring if swap == 1 else ring
					nb[r * 8 + s] = board[p]
				var key := "%s|%d|%d|%d" % [str(nb), hp, hd, n]
				if best == "" or key < best:
					best = key
	return best


func _brute_verify() -> void:
	for i in P.count():
		var row: Dictionary = P.LIST[i]
		var st: Dictionary = P.start(i)
		var board := board_of(st)
		var hp: int = st["hand"][0]
		var hd: int = st["hand"][1]
		var n: int = row["n"]
		expect(bf_win(board, hp, hd, n), "problem %d is solvable in %d" % [i, n])
		expect(not bf_win(board, hp, hd, n - 1), "problem %d is not solvable in %d" % [i, n - 1])
		var sols: Array = []
		for c in R.steps(st):
			if bf_keeps(board, hp, hd, c, n):
				sols.append(c)
		expect(sols == [row["s"]], "problem %d has exactly one first step %s, expected %d" % [i, str(sols), row["s"]])


func _random_position(rng: RandomNumberGenerator) -> Dictionary:
	var board: Array = []
	board.resize(R.N)
	board.fill(0)
	var pc := rng.randi_range(3, 6)
	var dc := rng.randi_range(3, 6)
	for side in [[1, pc], [2, dc]]:
		var placed := 0
		while placed < side[1]:
			var p := rng.randi_range(0, R.N - 1)
			if board[p] == 0:
				board[p] = side[0]
				placed += 1
	var hp := rng.randi_range(0, 9 - pc)
	var hd := rng.randi_range(0, 9 - dc)
	return R.position(board, 0, [hp, hd], true)


func _solver_agrees() -> void:
	for i in P.count():
		var row: Dictionary = P.LIST[i]
		var n: int = row["n"]
		var st: Dictionary = P.start(i)
		_compare(st, n, "problem %d" % i, true)
		expect(not P.can_force(st, 0), "problem %d: nothing can be done in no turns" % i)
		var quiet: Array = R.steps(st).filter(func(c: int) -> bool: return not bf_closes(board_of(st), 0, c))
		expect(quiet.all(func(c: int) -> bool: return not P.keeps(st, c, 1)), "problem %d: on the last turn only a mill keeps the promise" % i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	for k in 200:
		var st := _random_position(rng)
		_compare(st, 2, "random %d" % k, false)


## Solver against brute force on one position: can_force, keeps and reply/refuted.
func _compare(st: Dictionary, n: int, label: String, full: bool) -> void:
	var board := board_of(st)
	var hp: int = st["hand"][0]
	var hd: int = st["hand"][1]
	expect(P.can_force(st, n) == bf_win(board, hp, hd, n), "%s: can_force %d" % [label, n])
	expect(P.can_force(st, n - 1) == bf_win(board, hp, hd, n - 1), "%s: can_force %d" % [label, n - 1])
	for c in R.steps(st):
		expect(P.keeps(st, c, n) == bf_keeps(board, hp, hd, c, n), "%s: keeps step %d in %d" % [label, c, n])
		if R.kind(c) == "take" or bf_closes(board, 0, c):
			continue
		var st2 := R.play(st, c)
		var b2 := bf_after(board, 0, c)
		var hp2 := hp - (1 if R.kind(c) == "place" else 0)
		var refut := bf_refuted(b2, hp2, hd, n - 1)
		expect(P.refuted(st2, n - 1) == refut, "%s: refuted after %d" % [label, c])
		var codes: Array = P.reply(st2, n - 1)
		if codes.is_empty():
			expect(R.is_over(st2), "%s: no reply means the game is over after %d" % [label, c])
			continue
		var fin := st2
		for x in codes:
			fin = _checked(fin, x)
		if refut:
			expect(not P.can_force(fin, n - 1), "%s: a refuting reply to %d leaves no force" % [label, c])
		else:
			expect(P.can_force(fin, n - 1), "%s: a non-refuting reply to %d keeps the force" % [label, c])


## Each problem solved by its first step, the replies the solver gives, and the wrong steps.
func _plans() -> void:
	for i in P.count():
		var row: Dictionary = P.LIST[i]
		var n: int = row["n"]
		var st0: Dictionary = P.start(i)
		_plan(i, st0, n, int(row["s"]))
		for c in R.steps(st0):
			if c == row["s"] or bf_closes(board_of(st0), 0, c):
				continue
			var st2 := _checked(st0, c)
			var codes: Array = P.reply(st2, n - 1)
			if codes.is_empty():
				expect(R.is_over(st2), "problem %d: wrong step %d ends the game" % [i, c])
				continue
			var fin := st2
			for x in codes:
				fin = _checked(fin, x)
			expect(not P.can_force(fin, n - 1), "problem %d: wrong step %d leaves pale no force" % [i, c])


func _plan(i: int, st0: Dictionary, n: int, first: int) -> void:
	var st := _checked(st0, first)
	var left := n - 1
	var won := false
	for _round in 12:
		var codes: Array = P.reply(st, left)
		if codes.is_empty():
			expect(false, "problem %d: a kept line has a dark reply" % i)
			return
		for c in codes:
			st = _checked(st, c)
		if R.is_over(st):
			expect(false, "problem %d: the game ended before pale closed a mill" % i)
			return
		var closing := _closing_step(st)
		if closing >= 0:
			st = _checked(st, closing)
			var takes := R.steps(st)
			expect(not takes.is_empty(), "problem %d: pale has a stone to take" % i)
			if not takes.is_empty():
				st = _checked(st, takes[0])
			won = true
			break
		if left <= 1:
			break
		var pick := -1
		for c in R.steps(st):
			if P.keeps(st, c, left):
				pick = c
				break
		if pick < 0:
			break
		st = _checked(st, pick)
		left -= 1
	expect(won, "problem %d: pale closes a mill within %d turns against every reply" % [i, n])
