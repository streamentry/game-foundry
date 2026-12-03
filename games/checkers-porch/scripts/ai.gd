extends RefCounted
## Computer neighbours (DESIGN §Opponents): alpha-beta negamax with iterative deepening.
## Pure and static: choose() reads a board and returns one legal move. Hard budget per
## move: 25,000 nodes or 250 ms, whichever comes first; the last completed depth wins.
## Levels: 0 June (depth 2, random pick within 40 points of the best), 1 Walt (depth 5),
## 2 Rosa (depth 8).

const R = preload("res://scripts/rules.gd")

const NODE_BUDGET := 25000
const TIME_BUDGET_MS := 250
const MAN := 100
const KING := 160
const ADVANCE := 3
const GUARD := 6
const CENTRE := 4
const MOBILITY := 1
const WIN := 100000
const NEG_INF := -400000


static func config(level: int) -> Dictionary:
	match level:
		0:
			return {"depth": 2, "spread": 40}
		2:
			return {"depth": 8, "spread": 0}
	return {"depth": 5, "spread": 0}


## {"move": Dictionary (empty when none), "score", "depth", "nodes", "ms"} for `side`.
## `rng` is used only by a level with a spread (June); pass a seeded generator for tests.
static func choose(board: Array, side: int, jumps_required: bool, level: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var started := Time.get_ticks_usec()
	var moves: Array = R.legal_moves(board, side, jumps_required)
	var result := {"move": {}, "score": 0, "depth": 0, "nodes": 0, "ms": 0}
	if moves.is_empty():
		result["score"] = -WIN
		return result
	result["move"] = moves[0]
	if moves.size() == 1:
		result["ms"] = _ms(started)
		return result
	var cfg := config(level)
	var spread: int = cfg["spread"]
	var ctx := {"jumps": jumps_required, "nodes": 0, "cap": NODE_BUDGET,
		"deadline": started + TIME_BUDGET_MS * 1000, "aborted": false}
	var scored: Array = []
	var ordered: Array = moves
	for depth in range(1, int(cfg["depth"]) + 1):
		var round_scores := _root(board, side, depth, ordered, spread, ctx)
		if ctx["aborted"]:
			break
		scored = round_scores
		result["depth"] = depth
		scored.sort_custom(func(a, b): return a[0] > b[0])
		ordered = []
		for pair in scored:
			ordered.append(pair[1])
	result["nodes"] = ctx["nodes"]
	result["ms"] = _ms(started)
	if scored.is_empty():
		return result
	var pick: Array = scored[0]
	result["score"] = pick[0]
	if spread > 0 and rng != null:
		# Scores inside the spread window are exact (see _root), so this pool is exact too.
		var pool: Array = []
		for pair in scored:
			if pair[0] >= pick[0] - spread:
				pool.append(pair)
		pick = pool[rng.randi_range(0, pool.size() - 1)]
	result["move"] = pick[1]
	return result


static func _ms(started: int) -> int:
	return int((Time.get_ticks_usec() - started) / 1000)


## Scores every root move at `depth`. Moves are searched with a window that is exact for
## anything within `spread` of the best so far; worse moves may return bounds only.
## Returns [] when the budget ran out mid-depth (the caller keeps the previous depth).
static func _root(board: Array, side: int, depth: int, moves: Array, spread: int, ctx: Dictionary) -> Array:
	var out: Array = []
	var best := NEG_INF
	for m in moves:
		var child: Array = R.apply(board, m)
		var score := -_negamax(child, -side, depth - 1, NEG_INF, -(best - spread - 1), 1, ctx)
		if ctx["aborted"]:
			return []
		out.append([score, m])
		if score > best:
			best = score
	return out


## Leaves are scored statically without generating moves (a side with no move is
## still scored by material, which keeps the per-node cost low in GDScript).
static func _negamax(board: Array, side: int, depth: int, alpha: int, beta: int, ply: int, ctx: Dictionary) -> int:
	ctx["nodes"] = int(ctx["nodes"]) + 1
	if int(ctx["nodes"]) > int(ctx["cap"]) or Time.get_ticks_usec() > int(ctx["deadline"]):
		ctx["aborted"] = true
		return 0
	if depth <= 0:
		return evaluate(board, side)
	var moves: Array = _captures_first(R.legal_moves(board, side, ctx["jumps"]))
	if moves.is_empty():
		return -WIN + ply
	var a := alpha
	var best := NEG_INF
	for m in moves:
		var score := -_negamax(R.apply(board, m), -side, depth - 1, -beta, -a, ply + 1, ctx)
		if ctx["aborted"]:
			return 0
		if score > best:
			best = score
		if best > a:
			a = best
		if a >= beta:
			break
	return best


## Jumps first: they prune best in alpha-beta and are few.
static func _captures_first(moves: Array) -> Array:
	var jumps: Array = []
	var quiet: Array = []
	for m in moves:
		if (m["captures"] as Array).is_empty():
			quiet.append(m)
		else:
			jumps.append(m)
	return jumps + quiet


## Static evaluation from the side to move's point of view.
static func evaluate(board: Array, side: int) -> int:
	var nb := R.neighbours()
	var material := 0
	var mobility := 0
	for i in 32:
		var v: int = board[i]
		if v == 0:
			continue
		var who := signi(v)
		var r: int = R.ROW_OF[i]
		var c: int = R.COL_OF[i]
		var val: int = KING if absi(v) == 2 else MAN
		if absi(v) == 1:
			var advanced: int = (7 - r) if who == R.DARK else r
			val += ADVANCE * advanced
			if r == (7 if who == R.DARK else 0):
				val += GUARD
		if r >= 2 and r <= 5 and c >= 2 and c <= 5:
			val += CENTRE
		material += who * val
		var open := 0
		for k in R.ks(v):
			var j: int = nb[i * 4 + k]
			if j >= 0 and board[j] == 0:
				open += 1
		mobility += who * open
	return (material + MOBILITY * mobility) * side
