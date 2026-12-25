extends RefCounted
## Computer neighbours (DESIGN §Opponents): alpha-beta negamax with iterative deepening.
## Pure and static. Levels: 0 Iris (depth 1, random pick within 30 points of the best, seeded),
## 1 Marek (depth 4), 2 Odile (depth 7). Hard budget per move: 30,000 nodes or 250 ms; the
## last completed depth wins. Depth 1 always completes.
## Search runs on 64-bit bitboards (bit = cell index) for speed; choose() converts the board
## once. Legal moves and flips are cross-checked against rules.gd in the rules test.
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
## Column masks and logical-shift masks (Godot ints are signed 64-bit).
const NOT_A := -72340172838076674
const NOT_H := 0x7F7F7F7F7F7F7F7F
const LOW_55 := 0x007FFFFFFFFFFFFF
const LOW_56 := 0x00FFFFFFFFFFFFFF
const LOW_57 := 0x01FFFFFFFFFFFFFF
## Built once by _tables().
static var _w: Array = []
static var _order: Array = []
static var _bit_cell: Dictionary = {}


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


static func _tables() -> void:
	if not _w.is_empty():
		return
	for cell in 64:
		_w.append(weight(cell))
		_bit_cell[1 << cell] = cell
	var order: Array = []
	for cell in 64:
		order.append(cell)
	order.sort_custom(func(a, b): return int(_w[a]) > int(_w[b]))
	_order = order


## One bitboard step from every set bit of x in direction k. Directions: 0 NW, 1 N, 2 NE,
## 3 W, 4 E, 5 SW, 6 S, 7 SE. Column masks stop wrap-around; right shifts are masked so
## sign-extended bits never appear.
static func _step(x: int, k: int) -> int:
	match k:
		0:
			return (x >> 9) & LOW_55 & NOT_H
		1:
			return (x >> 8) & LOW_56
		2:
			return (x >> 7) & LOW_57 & NOT_A
		3:
			return (x >> 1) & NOT_H
		4:
			return (x << 1) & NOT_A
		5:
			return (x << 7) & NOT_H
		6:
			return x << 8
	return (x << 9) & NOT_A


## Empty cells where `p` (the mover) can place: an run of `o` discs, then a `p` disc.
static func _legal_bits(p: int, o: int) -> int:
	var empty := ~(p | o)
	var moves := 0
	for k in 8:
		var t := _step(p, k) & o
		for _i in 5:
			t |= _step(t, k) & o
		moves |= _step(t, k) & empty
	return moves


## Discs flipped when the mover (p, opponent o) plays the single-bit square `m`.
static func _flips_bits(p: int, o: int, m: int) -> int:
	var flips := 0
	for k in 8:
		var run := 0
		var x := _step(m, k)
		while (x & o) != 0:
			run |= x
			x = _step(x, k)
		if run != 0 and (x & p) != 0:
			flips |= run
	return flips


static func _pop(x: int) -> int:
	var n := 0
	var y := x
	while y != 0:
		y &= y - 1
		n += 1
	return n


static func _weight_sum(x: int) -> int:
	var total := 0
	var y := x
	while y != 0:
		var low: int = y & -y
		total += int(_w[int(_bit_cell[low])])
		y &= y - 1
	return total


## Set cells of `moves`, strongest squares first.
static func _cells(moves: int) -> Array:
	var out: Array = []
	for cell in _order:
		if ((moves >> int(cell)) & 1) != 0:
			out.append(int(cell))
	return out


static func _bits(board: Array, side: int) -> int:
	var x := 0
	for cell in 64:
		if int(board[cell]) == side:
			x |= 1 << cell
	return x


static func _evaluate(mine: int, theirs: int) -> int:
	var score := _weight_sum(mine) - _weight_sum(theirs)
	var mobility := _pop(_legal_bits(mine, theirs)) - _pop(_legal_bits(theirs, mine))
	score += MOBILITY_WEIGHT * mobility
	if 64 - _pop(mine | theirs) <= DISC_EMPTIES:
		score += DISC_WEIGHT * (_pop(mine) - _pop(theirs))
	return score


## Negamax from the mover's point of view. `ctx` holds nodes, armed, aborted, iter, deadline.
static func _search(mine: int, theirs: int, depth: int, alpha: int, beta: int, ctx: Dictionary) -> int:
	ctx["nodes"] = int(ctx["nodes"]) + 1
	if bool(ctx["armed"]) and (int(ctx["nodes"]) > NODE_BUDGET or Time.get_ticks_usec() > int(ctx["deadline"])):
		ctx["aborted"] = true
		return 0
	var d := depth
	# Exact endgame from the second iteration on, so depth 1 stays cheap and always completes.
	if int(ctx["iter"]) >= 2 and 64 - _pop(mine | theirs) <= EXACT_EMPTIES:
		d = maxi(d, 64)
	var moves := _legal_bits(mine, theirs)
	if moves == 0:
		if _legal_bits(theirs, mine) == 0:
			return (_pop(mine) - _pop(theirs)) * DISC_SCALE
		if d <= 0:
			return _evaluate(mine, theirs)
		return -_search(theirs, mine, d - 1, -beta, -alpha, ctx)
	if d <= 0:
		return _evaluate(mine, theirs)
	var a := alpha
	var best := NEG_INF
	for cell in _cells(moves):
		var bit: int = 1 << cell
		var f := _flips_bits(mine, theirs, bit)
		var score := -_search(theirs & ~f, mine | bit | f, d - 1, -beta, -a, ctx)
		if bool(ctx["aborted"]):
			return 0
		if score > best:
			best = score
		if best > a:
			a = best
		if a >= beta:
			break
	return best


## Scores every root cell at `depth`, in the order given. Cells are searched with a window
## exact for anything within `spread` of the best so far; weaker cells may return bounds.
## Returns [] when the budget ran out mid-depth.
static func _root(mine: int, theirs: int, depth: int, cells: Array, spread: int, ctx: Dictionary) -> Array:
	var out: Array = []
	var best := NEG_INF
	for cell in cells:
		var bit: int = 1 << int(cell)
		var f := _flips_bits(mine, theirs, bit)
		var floor_score: int = NEG_INF if best == NEG_INF else best - spread - 1
		var score := -_search(theirs & ~f, mine | bit | f, depth - 1, NEG_INF, -floor_score, ctx)
		if bool(ctx["aborted"]):
			return []
		out.append([score, int(cell)])
		if score > best:
			best = score
	return out


## The cell Iris, Marek or Odile plays, or -1 when `side` has no legal move.
## `rng` is used only by a level with a spread (Iris); pass a seeded generator for repeatable picks.
static func choose(board: Array, side: int, level: int, rng: RandomNumberGenerator = null) -> int:
	_tables()
	var mine := _bits(board, side)
	var theirs := _bits(board, -side)
	var cells: Array = _cells(_legal_bits(mine, theirs))
	if cells.is_empty():
		return -1
	if cells.size() == 1:
		return int(cells[0])
	var idx := clampi(level, 0, 2)
	var max_depth: int = LEVEL_DEPTH[idx]
	var spread: int = LEVEL_SPREAD[idx]
	var started := Time.get_ticks_usec()
	var ctx := {"nodes": 0, "armed": false, "aborted": false, "iter": 1,
		"deadline": started + TIME_BUDGET_MS * 1000}
	var scored: Array = []
	var ordered: Array = cells
	for depth in range(1, max_depth + 1):
		ctx["iter"] = depth
		var round_scores: Array = _root(mine, theirs, depth, ordered, spread, ctx)
		if bool(ctx["aborted"]):
			break
		round_scores.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
		scored = round_scores
		ordered = []
		for pair in scored:
			ordered.append(pair[1])
		ctx["armed"] = true
	if scored.is_empty():
		return int(cells[0])
	var pick: Array = scored[0]
	if spread > 0 and rng != null:
		# Scores inside the spread window are exact (see _root), so this pool is exact too.
		var pool: Array = []
		for pair in scored:
			if int(pair[0]) >= int(pick[0]) - spread:
				pool.append(pair)
		pick = pool[rng.randi_range(0, pool.size() - 1)]
	return int(pick[1])


## Legal cells for `side`, ascending. For cross-checking the bitboard generator against rules.gd.
static func legal_cells(board: Array, side: int) -> Array:
	var moves := _legal_bits(_bits(board, side), _bits(board, -side))
	var out: Array = []
	for cell in 64:
		if ((moves >> cell) & 1) != 0:
			out.append(cell)
	return out


## Flipped cells for `side` playing `cell`, ascending. Empty when the cell is not legal.
static func flips_cells(board: Array, side: int, cell: int) -> Array:
	var mine := _bits(board, side)
	var theirs := _bits(board, -side)
	if ((_legal_bits(mine, theirs) >> cell) & 1) == 0:
		return []
	var flips := _flips_bits(mine, theirs, 1 << cell)
	var out: Array = []
	for i in 64:
		if ((flips >> i) & 1) != 0:
			out.append(i)
	return out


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
	if _is_corner(cell):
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


## Final disc margin for `side` (its discs minus the opponent's) when `side` plays `cell` and
## both sides then play perfectly for that margin. Plain alpha-beta over the bitboards with no
## time or node limit, so use it only in the last few empties. Returns 0 for an illegal cell.
static func exact_margin(board: Array, side: int, cell: int) -> int:
	var mine := _bits(board, side)
	var theirs := _bits(board, -side)
	var bit: int = 1 << cell
	if (_legal_bits(mine, theirs) & bit) == 0:
		return 0
	var f := _flips_bits(mine, theirs, bit)
	return -_solve(theirs & ~f, mine | bit | f, NEG_INF, POS_INF)


## Exact disc difference from the mover's point of view, with passes. Negamax with alpha-beta.
static func _solve(mine: int, theirs: int, alpha: int, beta: int) -> int:
	var moves := _legal_bits(mine, theirs)
	if moves == 0:
		if _legal_bits(theirs, mine) == 0:
			return _pop(mine) - _pop(theirs)
		return -_solve(theirs, mine, -beta, -alpha)
	var a := alpha
	var best := NEG_INF
	var rest := moves
	while rest != 0:
		var bit: int = rest & -rest
		rest &= rest - 1
		var f := _flips_bits(mine, theirs, bit)
		var score := -_solve(theirs & ~f, mine | bit | f, -beta, -a)
		if score > best:
			best = score
		if best > a:
			a = best
		if a >= beta:
			break
	return best


static func _is_corner(cell: int) -> bool:
	return cell == 0 or cell == 7 or cell == 56 or cell == 63


static func _is_edge(cell: int) -> bool:
	var r: int = cell >> 3
	var c: int = cell & 7
	return r == 0 or r == 7 or c == 0 or c == 7
