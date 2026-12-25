extends RefCounted
## Reversi Table rules: disc flipping on 8 x 8, four-disc start, passes allowed.
## Static, pure, no nodes. Board: 64 ints, index = row * 8 + col, row 0 at the top.
## Values: 0 empty, 1 Ink (the player, moves first), -1 Bone (the opponent).
## A move is {"cell": int, "flips": Array of int sorted ascending}. Passes are not moves:
## next_side() tells the caller who moves next, and the same side again after a pass.

const INK := 1
const BONE := -1
## Row and column steps for the eight directions.
const DR: Array = [-1, -1, -1, 0, 0, 1, 1, 1]
const DC: Array = [-1, 0, 1, -1, 1, -1, 0, 1]
## _rays[cell * 8 + k] lists the cells one step at a time from `cell` in direction k.
static var _rays: Array = []


static func start() -> Array:
	var b: Array = []
	b.resize(64)
	b.fill(0)
	b[27] = BONE
	b[36] = BONE
	b[28] = INK
	b[35] = INK
	return b


static func rays() -> Array:
	if _rays.is_empty():
		for cell in 64:
			var r: int = cell >> 3
			var c: int = cell & 7
			for k in 8:
				var ray: Array = []
				var rr: int = r + DR[k]
				var cc: int = c + DC[k]
				while rr >= 0 and rr < 8 and cc >= 0 and cc < 8:
					ray.append(rr * 8 + cc)
					rr += DR[k]
					cc += DC[k]
				_rays.append(ray)
	return _rays


## Cells that `side` would flip by placing on `cell`, sorted. Empty when the move is illegal.
static func flips_at(board: Array, side: int, cell: int) -> Array:
	var out: Array = []
	if board[cell] != 0:
		return out
	var table: Array = rays()
	for k in 8:
		var ray: Array = table[cell * 8 + k]
		var run: Array = []
		for idx in ray.size():
			var j: int = ray[idx]
			var v: int = board[j]
			if v == -side:
				run.append(j)
				continue
			if v == side and not run.is_empty():
				out.append_array(run)
			break
	out.sort()
	return out


## Every legal move for `side`, in ascending cell order.
static func legal_moves(board: Array, side: int) -> Array:
	var out: Array = []
	for cell in 64:
		var f: Array = flips_at(board, side, cell)
		if not f.is_empty():
			out.append({"cell": cell, "flips": f})
	return out


## The legal move for `side` onto `cell`, or {} when there is none.
static func move_for(board: Array, side: int, cell: int) -> Dictionary:
	var f: Array = [] if side == 0 or cell < 0 else flips_at(board, side, cell)
	return {} if f.is_empty() else {"cell": cell, "flips": f}


static func has_move(board: Array, side: int) -> bool:
	for cell in 64:
		if not flips_at(board, side, cell).is_empty():
			return true
	return false


## The board with a known legal move played. Never mutates `board`.
static func place(board: Array, side: int, move: Dictionary) -> Array:
	var out: Array = board.duplicate()
	out[move["cell"]] = side
	for i in move["flips"]:
		out[i] = side
	return out


## A new board with `side` playing `cell`. Returns an unchanged copy when the move is illegal.
static func apply(board: Array, side: int, cell: int) -> Array:
	var f: Array = flips_at(board, side, cell)
	if f.is_empty():
		return board.duplicate()
	return place(board, side, {"cell": cell, "flips": f})


static func is_over(board: Array) -> bool:
	return not has_move(board, INK) and not has_move(board, BONE)


## The side to move after `side_just_moved` has played: the opponent, or the same side
## again when the opponent must pass. 0 when the game is over.
static func next_side(board: Array, side_just_moved: int) -> int:
	if is_over(board):
		return 0
	var opp := -side_just_moved
	if has_move(board, opp):
		return opp
	return side_just_moved


static func count(board: Array, side: int) -> int:
	var n := 0
	for v in board:
		if v == side:
			n += 1
	return n


static func empties(board: Array) -> int:
	var n := 0
	for v in board:
		if v == 0:
			n += 1
	return n


## 1 if Ink has more discs, -1 if Bone does, 0 for a draw. 0 while the game is not over.
static func winner(board: Array) -> int:
	if not is_over(board):
		return 0
	return signi(count(board, INK) - count(board, BONE))
