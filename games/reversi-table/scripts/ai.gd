extends RefCounted
## Computer neighbours (DESIGN §Opponents): alpha-beta negamax with iterative deepening.
## Pure and static. Levels: 0 Iris (depth 1, random pick within 30 points of the best, seeded),
## 1 Marek (depth 4), 2 Odile (depth 7). Hard budget per move: 30,000 nodes or 250 ms; the
## last completed depth wins. Depth 1 always completes.
## Evaluation: positional weights + 5 x mobility difference, disc difference (10 per disc)
## only with 10 or fewer empty cells, and exact disc difference (x 1000) in the last 8 empties.

const R = preload("res://scripts/rules.gd")

const LEVEL_DEPTH: Array = [1, 4, 7]
const LEVEL_SPREAD: Array = [30, 0, 0]
const NODE_BUDGET := 30000
const TIME_BUDGET_MS := 250
const EXACT_EMPTIES := 8
const DISC_EMPTIES := 10
const MOBILITY_WEIGHT := 5
const DISC_WEIGHT := 10
const DISC_SCALE := 1000
const NEG_INF := -1000000000
const POS_INF := 1000000000
const FALLBACK_REASON := "It is the strongest move Odile sees."
## Built once on first use, one entry per cell.
static var _w: Array = []


## Positional weight of a cell: corners +100, X-squares -25, C-squares -10,
## the middle of each edge +10 (positions 2 and 5) or +5 (positions 3 and 4), centre 0.
static func weight(cell: int) -> int:
	var r: int = cell >> 3
	var c: int = cell & 7
	var corner_row: bool = r == 0 or r == 7
	var corner_col: bool = c == 0 or c == 7
	if corner_row and corner_col:
		return 100
	if (r == 1 or r == 6) and (c == 1 or c == 6):
		return -25
	if (corner_row and (c == 1 or c == 6)) or (corner_col and (r == 1 or r == 6)):
		return -10
	if corner_row or corner_col:
		var p: int = c if corner_row else r
		return 10 if (p == 2 or p == 5) else 5
	return 0


static func weights() -> Array:
	if _w.is_empty():
		for cell in 64:
			_w.append(weight(cell))
	return _w


static func evaluate(board: Array, side: int) -> int:
	var w: Array = weights()
	var pos := 0
	var discs := 0
	var empty := 0
	for i in 64:
		var v: int = board[i]
		if v == 0:
			empty += 1
		elif v == side:
			var wi: int = w[i]
			pos += wi
			discs += 1
		else:
			var wo: int = w[i]
			pos -= wo
			discs -= 1
	var mobility: int = R.legal_moves(board, side).size() - R.legal_moves(board, -side).size()
	var score := pos + MOBILITY_WEIGHT * mobility
	if empty <= DISC_EMPTIES:
		score += DISC_WEIGHT * discs
	return score


## Final score from `side`'s point of view when neither side can move.
static func _final(board: Array, side: int) -> int:
	return (R.count(board, side) - R.count(board, -side)) * DISC_SCALE


## Strongest cells first: helps alpha-beta cut early.
static func _order(moves: Array) -> void:
	var w: Array = weights()
	moves.sort_custom(func(a, b): return int(w[a["cell"]]) > int(w[b["cell"]]))


## {"nodes", "armed", "aborted", "iter", "deadline"} shared through one search.
static func _search(board: Array, side: int, depth: int, alpha: int, beta: int, ctx: Dictionary) -> int:
	ctx["nodes"] = int(ctx["nodes"]) + 1
	if bool(ctx["armed"]) and (int(ctx["nodes"]) > NODE_BUDGET or Time.get_ticks_usec() > int(ctx["deadline"])):
		ctx["aborted"] = true
		return 0
	var d := depth
	# Exact endgame: only from the second iteration on, so depth 1 stays cheap and always completes.
	if int(ctx["iter"]) >= 2 and R.empties(board) <= EXACT_EMPTIES:
		d = maxi(d, 64)
	var moves: Array = R.legal_moves(board, side)
	if moves.is_empty() and not R.has_move(board, -side):
		return _final(board, side)
	if d <= 0:
		return evaluate(board, side)
	if moves.is_empty():
		return -_search(board, -side, d - 1, -beta, -alpha, ctx)
	_order(moves)
	var best := NEG_INF
	var a := alpha
	for m in moves:
		var child: Array = R.place(board, side, m)
		var score := -_search(child, -side, d - 1, -beta, -a, ctx)
		if bool(ctx["aborted"]):
			return 0
		if score > best:
			best = score
		if best > a:
			a = best
		if a >= beta:
			break
	return best


## Scores every root move at `depth`, in the order given. Moves are searched with a window
## that is exact for anything within `spread` of the best so far; weaker moves may return bounds.
## Returns [] when the budget ran out mid-depth.
static func _root(board: Array, side: int, depth: int, moves: Array, spread: int, ctx: Dictionary) -> Array:
	var out: Array = []
	var best := NEG_INF
	for m in moves:
		var floor_score: int = NEG_INF if best == NEG_INF else best - spread - 1
		var child: Array = R.place(board, side, m)
		var score := -_search(child, -side, depth - 1, NEG_INF, -floor_score, ctx)
		if bool(ctx["aborted"]):
			return []
		out.append([score, m])
		if score > best:
			best = score
	return out


## The cell Iris, Marek or Odile plays, or -1 when `side` has no legal move.
## `rng` is used only by a level with a spread (Iris); pass a seeded generator for repeatable picks.
static func choose(board: Array, side: int, level: int, rng: RandomNumberGenerator = null) -> int:
	var moves: Array = R.legal_moves(board, side)
	if moves.is_empty():
		return -1
	if moves.size() == 1:
		return int(moves[0]["cell"])
	var idx := clampi(level, 0, 2)
	var max_depth: int = LEVEL_DEPTH[idx]
	var spread: int = LEVEL_SPREAD[idx]
	var started := Time.get_ticks_usec()
	var ctx := {"nodes": 0, "armed": false, "aborted": false, "iter": 1,
		"deadline": started + TIME_BUDGET_MS * 1000}
	_order(moves)
	var scored: Array = []
	var ordered: Array = moves
	for depth in range(1, max_depth + 1):
		ctx["iter"] = depth
		var round_scores: Array = _root(board, side, depth, ordered, spread, ctx)
		if bool(ctx["aborted"]):
			break
		round_scores.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
		scored = round_scores
		ordered = []
		for pair in scored:
			ordered.append(pair[1])
		ctx["armed"] = true
	if scored.is_empty():
		return int(moves[0]["cell"])
	var pick: Array = scored[0]
	if spread > 0 and rng != null:
		# Scores inside the spread window are exact (see _root), so this pool is exact too.
		var pool: Array = []
		for pair in scored:
			if int(pair[0]) >= int(pick[0]) - spread:
				pool.append(pair)
		pick = pool[rng.randi_range(0, pool.size() - 1)]
	return int(pick[1]["cell"])


## One plain sentence on why `cell` is a good move for `side`, checked in this order:
## corner; the most flips among edge moves; the fewest opponent replies; otherwise the fallback.
static func best_move_reason(board: Array, side: int, cell: int) -> String:
	var moves: Array = R.legal_moves(board, side)
	var mine: Dictionary = {}
	for m in moves:
		if int(m["cell"]) == cell:
			mine = m
	if mine.is_empty():
		return FALLBACK_REASON
	if cell == 0 or cell == 7 or cell == 56 or cell == 63:
		return "It takes a corner."
	if _is_edge(cell):
		var most := 0
		for m in moves:
			var mc: int = m["cell"]
			if _is_edge(mc) and not _is_corner(mc):
				most = maxi(most, (m["flips"] as Array).size())
		if (mine["flips"] as Array).size() == most:
			return "It takes the most discs on an edge."
	var fewest := POS_INF
	var mine_replies := POS_INF
	for m in moves:
		var replies: int = R.legal_moves(R.place(board, side, m), -side).size()
		fewest = mini(fewest, replies)
		if int(m["cell"]) == cell:
			mine_replies = replies
	if mine_replies == fewest:
		return "It leaves your opponent the fewest moves."
	return FALLBACK_REASON


static func _is_corner(cell: int) -> bool:
	return cell == 0 or cell == 7 or cell == 56 or cell == 63


static func _is_edge(cell: int) -> bool:
	var r: int = cell >> 3
	var c: int = cell & 7
	return r == 0 or r == 7 or c == 0 or c == 7
