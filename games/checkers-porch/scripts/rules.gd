extends RefCounted
## Checkers Porch rules: American checkers (English draughts). Static, pure, no nodes.
## Board: 32 ints. Index i sits on row (i >> 2) and column 2 * (i & 3) + (1 on even rows).
## Row 0 is the top of the board; index 0 is the top-left dark square.
## Values: 0 empty, 1 dark man, 2 dark king, -1 light man, -2 light king.
## Dark is the player, starts at the bottom (20-31) and moves first. Light starts on 0-11.
## A move is {"path": [from, to, ...], "captures": [jumped indices], "crowns": bool}.
## A history entry is {"board": Array, "side": int (side to move), "progress": bool},
## where progress means the ply that produced the entry was a capture or a man move.

const DARK := 1
const LIGHT := -1
const QUIET_LIMIT := 80
const REPEAT_LIMIT := 3
const KS_ALL: Array = [0, 1, 2, 3]
const KS_DARK: Array = [0, 1]
const KS_LIGHT: Array = [2, 3]
## Direction k: 0 = up-left, 1 = up-right, 2 = down-left, 3 = down-right.
const DIR_ROW: Array = [-1, -1, 1, 1]
const DIR_COL: Array = [-1, 1, -1, 1]
const ROW_OF: Array = [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7]
const COL_OF: Array = [1, 3, 5, 7, 0, 2, 4, 6, 1, 3, 5, 7, 0, 2, 4, 6, 1, 3, 5, 7, 0, 2, 4, 6, 1, 3, 5, 7, 0, 2, 4, 6]
static var _nb: Array = []


static func start() -> Array:
	var b: Array = []
	for i in 32:
		if i < 12:
			b.append(-1)
		elif i >= 20:
			b.append(1)
		else:
			b.append(0)
	return b


static func start_history() -> Array:
	return [entry(start(), DARK, false)]


static func entry(board: Array, side: int, progress: bool) -> Dictionary:
	return {"board": board.duplicate(), "side": side, "progress": progress}


static func row_of(i: int) -> int:
	return i >> 2


static func col_of(i: int) -> int:
	return 2 * (i & 3) + (1 if ((i >> 2) & 1) == 0 else 0)


## Index of the dark square at (row, col), or -1 when off the board or on a light square.
static func index_at(r: int, c: int) -> int:
	if r < 0 or r > 7 or c < 0 or c > 7 or (r + c) % 2 == 0:
		return -1
	return r * 4 + (c >> 1)


## Direction indices a piece of value v may step or jump in.
static func ks(v: int) -> Array:
	if absi(v) == 2:
		return KS_ALL
	return KS_DARK if v > 0 else KS_LIGHT


## Neighbour table: neighbours()[i * 4 + k] is the square one step from i in direction k,
## or -1 when that step leaves the board or lands on a light square.
static func neighbours() -> Array:
	if _nb.is_empty():
		for i in 32:
			for k in 4:
				_nb.append(index_at(row_of(i) + DIR_ROW[k], col_of(i) + DIR_COL[k]))
	return _nb


static func crown_row(side: int) -> int:
	return 0 if side == DARK else 7


static func _crowns(v: int, to: int) -> bool:
	return absi(v) == 1 and row_of(to) == crown_row(signi(v))


static func _move(path: Array, jumped: Array, crowns: bool) -> Dictionary:
	return {"path": path, "captures": jumped, "crowns": crowns}


## Every legal move for `side`. When jumps are required and any exist, only jumps.
static func legal_moves(board: Array, side: int, jumps_required: bool) -> Array:
	var jumps := captures(board, side)
	if jumps_required and not jumps.is_empty():
		return jumps
	return jumps + simple_moves(board, side)


static func simple_moves(board: Array, side: int) -> Array:
	var out: Array = []
	var nb := neighbours()
	for i in 32:
		var v: int = board[i]
		if v == 0 or signi(v) != side:
			continue
		for k in ks(v):
			var j: int = nb[i * 4 + k]
			if j < 0 or board[j] != 0:
				continue
			out.append(_move([i, j], [], _crowns(v, j)))
	return out


## Every complete capture sequence for `side`. A sequence must continue while it can,
## and a man that reaches the far row is crowned and its move ends there.
static func captures(board: Array, side: int) -> Array:
	var out: Array = []
	var work: Array = board.duplicate()
	for i in 32:
		var v: int = work[i]
		if v == 0 or signi(v) != side:
			continue
		# The moving piece leaves its square, so the origin is free for a later landing.
		work[i] = 0
		_extend(work, side, v, [i], [], out)
		work[i] = v
	return out


## Adds every complete sequence that continues from path[-1]. Jumped pieces stay on
## `work` until the move ends, so they cannot be landed on or jumped twice.
static func _extend(work: Array, side: int, v: int, path: Array, taken: Array, out: Array) -> bool:
	var nb := neighbours()
	var at: int = path[path.size() - 1]
	var any := false
	for k in ks(v):
		var mid: int = nb[at * 4 + k]
		if mid < 0:
			continue
		var mv: int = work[mid]
		if mv == 0 or signi(mv) == side or taken.has(mid):
			continue
		var land: int = nb[mid * 4 + k]
		if land < 0 or work[land] != 0:
			continue
		any = true
		var next_path: Array = path + [land]
		var next_taken: Array = taken + [mid]
		var promoted := absi(v) == 1 and row_of(land) == crown_row(side)
		if promoted or not _extend(work, side, v, next_path, next_taken, out):
			out.append(_move(next_path, next_taken, promoted))
	return any


## A new board with the move played. Never mutates `board`.
static func apply(board: Array, move: Dictionary) -> Array:
	var out: Array = board.duplicate()
	var path: Array = move["path"]
	var v: int = out[path[0]]
	out[path[0]] = 0
	for j in move["captures"]:
		out[j] = 0
	if move["crowns"]:
		v = 2 * signi(v)
	out[path[path.size() - 1]] = v
	return out


## 1 if dark wins, -1 if light wins, 0 otherwise. The side to move loses with no move.
static func winner(board: Array, side_to_move: int, jumps_required: bool) -> int:
	if legal_moves(board, side_to_move, jumps_required).is_empty():
		return -side_to_move
	return 0


## Draw: QUIET_LIMIT plies in a row with no capture and no man move, or the last
## position (with the same side to move) occurring REPEAT_LIMIT times.
static func is_draw(history: Array) -> bool:
	if history.is_empty():
		return false
	var last: Dictionary = history[history.size() - 1]
	var quiet := 0
	for k in range(history.size() - 1, 0, -1):
		if history[k]["progress"]:
			break
		quiet += 1
	if quiet >= QUIET_LIMIT:
		return true
	var repeats := 0
	for e in history:
		if e["side"] == last["side"] and e["board"] == last["board"]:
			repeats += 1
	return repeats >= REPEAT_LIMIT


## History after `move` is played from `board`.
static func record(history: Array, board: Array, move: Dictionary) -> Array:
	var path: Array = move["path"]
	var moved: int = board[path[0]]
	var progress := not (move["captures"] as Array).is_empty() or absi(moved) == 1
	var out: Array = history.duplicate()
	out.append({"board": apply(board, move), "side": -signi(moved), "progress": progress})
	return out


## Distinct starting squares of a move list, in order.
static func from_squares(moves: Array) -> Array:
	var out: Array = []
	for m in moves:
		var s: int = m["path"][0]
		if not out.has(s):
			out.append(s)
	return out


## Starting squares of the moves that capture.
static func jumper_squares(moves: Array) -> Array:
	var out: Array = []
	for m in moves:
		var s: int = m["path"][0]
		if not (m["captures"] as Array).is_empty() and not out.has(s):
			out.append(s)
	return out


## Sorted unique indices of `side`'s pieces that the other side could jump next turn.
## Never mutates `board`.
static func at_risk(board: Array, side: int) -> Array:
	var out: Array = []
	for m in captures(board, -side):
		for j in m["captures"]:
			if not out.has(j):
				out.append(j)
	out.sort()
	return out


static func count(board: Array, side: int) -> int:
	var n := 0
	for v in board:
		if v != 0 and signi(v) == side:
			n += 1
	return n


static func kings(board: Array, side: int) -> int:
	var n := 0
	for v in board:
		if absi(v) == 2 and signi(v) == side:
			n += 1
	return n
