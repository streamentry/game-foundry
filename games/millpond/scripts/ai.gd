extends RefCounted
## The computer and the hint. It sees only the board, the hands and whose turn it is: the
## same things the player sees. See ../DESIGN.md › The computer.
##
## Lotte (gentle) looks one move ahead and overlooks things the way a casual player does.
## Emil (steady) looks two moves ahead. Gerda (sharp) searches deeper every round until a
## fixed number of positions is spent, so the same position always gets the same answer.
## One Search object is used by one thread at a time.

const R = preload("res://scripts/rules.gd")

const LEVELS := ["gentle", "steady", "sharp"]
## Positions the sharp level and the hint may look at, and a clock that only matters on a
## very slow device.
const SHARP_NODES := 50000
const HINT_NODES := 6000
const TIME_CAP_MS := 4000
const MAX_DEPTH := 10
const WIN := 100000
const NONE := -1


class Search:
	extends RefCounted
	var b := PackedByteArray()
	var hand := [0, 0]
	var cnt := [0, 0]
	var fly := true
	var nodes := 0
	var budget := 0
	var deadline := 0
	var stopped := false
	var cancel := false
	var adj: Array = []
	var lines_at: Array = []
	var lines: Array = []

	func _init() -> void:
		for p in R.N:
			adj.append(PackedInt32Array(R.adjacent(p)))
			var pair: Array = []
			for line in R.lines_at(p):
				pair.append(PackedInt32Array(line.filter(func(q: int) -> bool: return q != p)))
			lines_at.append(pair)
		for line in R.lines():
			lines.append(PackedInt32Array(line))

	func load_state(st: Dictionary) -> void:
		b = PackedByteArray(st["board"])
		hand = st["hand"].duplicate()
		cnt = [st["board"].count(1), st["board"].count(2)]
		fly = st["fly"]

	func key(side: int) -> String:
		var s := ""
		for v in b:
			s += str(v)
		return s + str(side)

	func closes(who: int, a: int, to_p: int) -> bool:
		for pair in lines_at[to_p]:
			if b[pair[0]] == who and b[pair[1]] == who and pair[0] != a and pair[1] != a:
				return true
		return false

	func in_mill(p: int) -> bool:
		var who := b[p]
		for pair in lines_at[p]:
			if b[pair[0]] == who and b[pair[1]] == who:
				return true
		return false

	func takeable(them: int) -> PackedInt32Array:
		var free := PackedInt32Array()
		var all := PackedInt32Array()
		for p in R.N:
			if b[p] == them:
				all.append(p)
				if not in_mill(p):
					free.append(p)
		return all if free.is_empty() else free

	## Whole turns for `side`: (from + 1) | to << 5 | (taken + 1) << 10. Mills come first.
	func turns(side: int) -> PackedInt32Array:
		var who := side + 1
		var quiet := PackedInt32Array()
		var loud := PackedInt32Array()
		var prey := PackedInt32Array()
		var have_prey := false
		var placing: bool = hand[side] > 0
		var flying: bool = not placing and fly and cnt[side] == 3
		for a in (1 if placing else R.N):
			if not placing and b[a] != who:
				continue
			var from_p := NONE if placing else a
			var spots: PackedInt32Array
			if placing or flying:
				spots = PackedInt32Array()
				for p in R.N:
					if b[p] == 0:
						spots.append(p)
			else:
				spots = adj[a]
			for to_p in spots:
				if b[to_p] != 0:
					continue
				var base := (from_p + 1) | (to_p << 5)
				if closes(who, from_p, to_p):
					if not have_prey:
						prey = takeable(3 - who)
						have_prey = true
					if prey.is_empty():
						loud.append(base)
					for r in prey:
						loud.append(base | ((r + 1) << 10))
				else:
					quiet.append(base)
		loud.append_array(quiet)
		return loud

	func make(m: int, side: int) -> void:
		var a := (m & 31) - 1
		var r := (m >> 10) - 1
		if a >= 0:
			b[a] = 0
		else:
			hand[side] -= 1
			cnt[side] += 1
		b[(m >> 5) & 31] = side + 1
		if r >= 0:
			b[r] = 0
			cnt[1 - side] -= 1

	func unmake(m: int, side: int) -> void:
		var a := (m & 31) - 1
		var r := (m >> 10) - 1
		if r >= 0:
			b[r] = 2 - side
			cnt[1 - side] += 1
		b[(m >> 5) & 31] = 0
		if a >= 0:
			b[a] = side + 1
		else:
			hand[side] += 1
			cnt[side] -= 1

	func mobility(side: int) -> int:
		if hand[side] > 0 or (fly and cnt[side] == 3):
			return 8
		var who := side + 1
		var n := 0
		for p in R.N:
			if b[p] == who:
				for q in adj[p]:
					if b[q] == 0:
						n += 1
		return n

	## How good the board is for `side`, without looking ahead.
	func score(side: int) -> int:
		var me := side + 1
		var s: int = 100 * ((cnt[side] + hand[side]) - (cnt[1 - side] + hand[1 - side]))
		for line in lines:
			var mine := 0
			var theirs := 0
			for p in line:
				if b[p] == me:
					mine += 1
				elif b[p] != 0:
					theirs += 1
			if mine == 3:
				s += 14
			elif theirs == 3:
				s -= 14
			elif mine == 2 and theirs == 0:
				s += 9
			elif theirs == 2 and mine == 0:
				s -= 9
		if hand[0] == 0 and hand[1] == 0:
			s += 3 * (mobility(side) - mobility(1 - side))
		else:
			for p in [9, 11, 13, 15]:
				if b[p] == me:
					s += 3
				elif b[p] != 0:
					s -= 3
		return s

	func negamax(depth: int, alpha: int, beta: int, side: int) -> int:
		nodes += 1
		if nodes > budget or cancel or (nodes & 255 == 0 and Time.get_ticks_msec() > deadline):
			stopped = true
			return 0
		if cnt[side] + hand[side] < 3:
			return -WIN - depth
		if depth <= 0:
			if hand[side] == 0 and not (fly and cnt[side] == 3) and mobility(side) == 0:
				return -WIN
			return score(side)
		var list := turns(side)
		if list.is_empty():
			return -WIN - depth
		var best := -WIN * 2
		for m in list:
			make(m, side)
			var v := -negamax(depth - 1, -beta, -alpha, 1 - side)
			unmake(m, side)
			if stopped:
				return 0
			if v > best:
				best = v
			if v > alpha:
				alpha = v
			if alpha >= beta:
				break
		return best


# ── root ────────────────────────────────────────────────────────────────────
static func _steps_of(m: int) -> Array:
	var a := (m & 31) - 1
	var to_p := (m >> 5) & 31
	var r := (m >> 10) - 1
	var out: Array = [R.place_code(to_p) if a < 0 else R.move_code(a, to_p)]
	if r >= 0:
		out.append(R.take_code(r))
	return out


## The choices at the root: whole turns, or just the stone to take when a mill is closed.
static func _root(s: Search, st: Dictionary) -> Array:
	var side: int = st["turn"]
	var out: Array = []
	if st["taking"]:
		for p in R.can_take(st):
			out.append({"take": p, "steps": [R.take_code(p)]})
		return out
	for m in s.turns(side):
		out.append({"turn": m, "steps": _steps_of(m)})
	return out


static func _apply(s: Search, c: Dictionary, side: int) -> void:
	if c.has("take"):
		s.b[c["take"]] = 0
		s.cnt[1 - side] -= 1
	else:
		s.make(c["turn"], side)


static func _revert(s: Search, c: Dictionary, side: int) -> void:
	if c.has("take"):
		s.b[c["take"]] = 2 - side
		s.cnt[1 - side] += 1
	else:
		s.unmake(c["turn"], side)


## Scores every root choice to `depth` with a full window, so the numbers can be compared.
## False when the budget ran out first.
static func _score_all(s: Search, st: Dictionary, choices: Array, depth: int) -> bool:
	var side: int = st["turn"]
	for c in choices:
		_apply(s, c, side)
		var seen_before: int = st["seen"].get(s.key(1 - side), 0) if s.hand[0] == 0 and s.hand[1] == 0 else 0
		var v := -s.negamax(depth - 1, -WIN * 2, WIN * 2, 1 - side)
		_revert(s, c, side)
		if s.stopped:
			return false
		# A third visit is a draw; a second is a step towards one.
		if seen_before >= R.REPEAT_LIMIT - 1:
			v = 0
		elif seen_before == 1 and v > 0:
			v -= mini(v, 6)
		c["next"] = v
	return true


## Searches deeper each round, best first, until the budget is spent. The answer is the best
## choice of the last finished round.
static func _deepen(s: Search, st: Dictionary, choices: Array, budget: int) -> Dictionary:
	var side: int = st["turn"]
	s.nodes = 0
	s.budget = budget
	s.stopped = false
	s.deadline = Time.get_ticks_msec() + TIME_CAP_MS
	for c in choices:
		c["score"] = 0
	var best: Dictionary = choices[0]
	var reached := 0
	for depth in range(1, MAX_DEPTH + 1):
		var alpha := -WIN * 2
		var round_best: Dictionary = {}
		for c in choices:
			_apply(s, c, side)
			var seen_before: int = st["seen"].get(s.key(1 - side), 0) if s.hand[0] == 0 and s.hand[1] == 0 else 0
			var v := -s.negamax(depth - 1, -WIN * 2, -alpha, 1 - side)
			_revert(s, c, side)
			if s.stopped:
				break
			if seen_before >= R.REPEAT_LIMIT - 1:
				v = 0
			elif seen_before == 1 and v > 0:
				v -= mini(v, 6)
			c["score"] = v
			if round_best.is_empty() or v > alpha:
				alpha = v
				round_best = c
		if s.stopped:
			break
		best = round_best
		reached = depth
		if absi(alpha) >= WIN:
			break
		# Best first next round. A stable sort keeps the answer the same every time.
		var order: Array = [best]
		for c in choices:
			if c != best:
				order.append(c)
		choices = order
	return {"steps": best["steps"], "score": best["score"], "depth": reached, "nodes": s.nodes}


## One whole turn for the side to move: {"steps": [step, optional take], ...}. With a mill
## already closed, the single step is the take.
static func choose(st: Dictionary, level: String, rng: RandomNumberGenerator, s: Search = null, sharp_nodes: int = SHARP_NODES) -> Dictionary:
	if s == null:
		s = Search.new()
	s.load_state(st)
	var choices := [] if st["over"] else _root(s, st)
	if choices.is_empty():
		return {"steps": []}
	match level:
		"sharp":
			return _deepen(s, st, choices, sharp_nodes)
		"steady":
			return _steady(s, st, choices, rng)
	return _gentle(s, st, choices, rng)


static func _budget_free(s: Search) -> void:
	s.nodes = 0
	s.budget = 1 << 30
	s.stopped = false
	s.deadline = Time.get_ticks_msec() + TIME_CAP_MS


## Two moves ahead, exactly; among choices that are nearly as good, one is picked by the seed.
static func _steady(s: Search, st: Dictionary, choices: Array, rng: RandomNumberGenerator) -> Dictionary:
	_budget_free(s)
	if not _score_all(s, st, choices, 2):
		_score_all(s, st, choices, 1)
	var top := -WIN * 3
	for c in choices:
		top = maxi(top, c.get("next", -WIN * 3))
	var near: Array = choices.filter(func(c: Dictionary) -> bool: return c.get("next", -WIN * 3) >= top - 4)
	var pick: Dictionary = near[rng.randi() % near.size()]
	return {"steps": pick["steps"], "score": pick.get("next", 0), "depth": 2, "nodes": s.nodes}


## One move ahead, with a casual player's blind spots: now and then it does not see its own
## mill, more often it does not see yours, and it never plans a trap. It does not play at
## random: every choice is weighed.
static func _gentle(s: Search, st: Dictionary, choices: Array, rng: RandomNumberGenerator) -> Dictionary:
	_budget_free(s)
	var side: int = st["turn"]
	var sees_own := rng.randf() < 0.9
	var sees_yours := rng.randf() < 0.6
	var danger := threats(st, 1 - side)
	var best: Dictionary = {}
	var top := -1e9
	for c in choices:
		_apply(s, c, side)
		var v := float(s.score(side)) + rng.randf_range(-14.0, 14.0)
		_revert(s, c, side)
		var first: int = c["steps"][0]
		if c["steps"].size() > 1 or c.has("take"):
			# A mill is worth a stone (100) in the score already; overlooking it undoes that.
			v += 60.0 if sees_own else -100.0
		if sees_yours and not c.has("take") and R.to(first) in danger:
			v += 70.0
		if v > top:
			top = v
			best = c
	return {"steps": best["steps"], "score": int(top), "depth": 1, "nodes": s.nodes}


# ── what a position holds, for hints and for the gentle level ───────────────
## Empty points where `side` could close a mill with one legal step.
static func threats(st: Dictionary, side: int) -> Array:
	var who := side + 1
	var board: Array = st["board"]
	var mode := R.phase(st, side)
	var out: Array = []
	for p in R.N:
		if board[p] != 0:
			continue
		for line in R.lines_at(p):
			var rest: Array = line.filter(func(q: int) -> bool: return q != p)
			if board[rest[0]] != who or board[rest[1]] != who:
				continue
			var reach := mode != "move"
			if not reach:
				for q in R.adjacent(p):
					if board[q] == who and not q in rest:
						reach = true
			if reach and not p in out:
				out.append(p)
	return out


## Lines through `p` that hold two stones of `side` and one empty point, once `p` is theirs.
static func pairs_through(board: Array, side: int, p: int) -> int:
	var who := side + 1
	var n := 0
	for line in R.lines_at(p):
		var mine := 0
		var empty := 0
		for q in line:
			if q == p or board[q] == who:
				mine += 1
			elif board[q] == 0:
				empty += 1
		if mine == 2 and empty == 1:
			n += 1
	return n


## The step to show as a hint, and why, from facts that can be checked on the board:
## {"steps": [...], "kind": "mill" | "block" | "pair" | "take_pair" | "take" | "ahead", "depth": n}.
static func hint(st: Dictionary, s: Search = null) -> Dictionary:
	if s == null:
		s = Search.new()
	s.load_state(st)
	var choices := [] if st["over"] else _root(s, st)
	if choices.is_empty():
		return {"steps": [], "kind": "", "depth": 0}
	var found := _deepen(s, st, choices, HINT_NODES)
	var side: int = st["turn"]
	var first: int = found["steps"][0]
	var p := R.to(first)
	var why := "ahead"
	if R.kind(first) == "take":
		var before: Array = st["board"]
		why = "take_pair" if pairs_through(before, 1 - side, p) > 0 and before[p] == 2 - side else "take"
	elif R.closes_mill(st["board"], side, R.from(first), p):
		why = "mill"
	elif p in threats(st, 1 - side):
		why = "block"
	else:
		var after: Array = st["board"].duplicate()
		if R.from(first) >= 0:
			after[R.from(first)] = 0
		if pairs_through(after, side, p) > 0:
			why = "pair"
	return {"steps": found["steps"], "kind": why, "depth": found["depth"]}
