extends RefCounted
## One plain sentence for the last hint, shown under "Why?" in the help sheet (DESIGN §Core loop).
## explain() checks the reasons in a fixed order and returns the first true one as an English
## template with its arguments, so the caller can translate the template and then fill it. Every
## sentence states a fact on the board that a player can check. Pure and static; never mutates
## its inputs.

const AI = preload("res://scripts/ai.gd")
const R = preload("res://scripts/rules.gd")

## The exact margin is solved only when the board after the move has this many empties or fewer.
## With 7 the slowest position took 0.37 s on a Mac, which an older phone would feel as a freeze.
const EXACT_MAX_EMPTIES := 6
const CORNERS: Array = [0, 7, 56, 63]

const KIND_ILLEGAL := "illegal"
const KIND_CORNER := "corner"
const KIND_MARGIN_WIN := "margin_win"
const KIND_MARGIN_DRAW := "margin_draw"
const KIND_MARGIN_LOSS := "margin_loss"
const KIND_PASS := "pass"
const KIND_GUARD := "guard"
const KIND_FEWEST := "fewest"
const KIND_SAFE := "safe"
const KIND_EDGE := "edge"
const KIND_COUNT := "count"

const TEXT_ILLEGAL := "That cell is not a legal move."
const TEXT_CORNER := "It takes a corner. A corner can never be turned back."
const TEXT_MARGIN_WIN := "With best play on both sides, it wins by %d."
const TEXT_MARGIN_DRAW := "With best play on both sides, it ends in a draw."
const TEXT_MARGIN_LOSS := "Every move loses from here. This one loses by the least: %d."
const TEXT_PASS := "The other side has no move after it, so you play again."
const TEXT_GUARD := "It keeps the other side out of a corner."
const TEXT_FEWEST := "It leaves the other side only %d moves, the fewest you can."
const TEXT_FEWEST_ONE := "It leaves the other side only one move."
const TEXT_SAFE := "It does not open a corner. Some other moves do."
## A disc on a non-corner edge square has only one line through it with discs on both sides,
## the edge itself, so it can be turned only along that edge.
const TEXT_EDGE := "It takes an edge square, so its disc can be turned only along that edge."
const TEXT_COUNT := "It turns over %d discs."
const TEXT_COUNT_ONE := "It turns over one disc."


## The first true reason for `side` playing `cell`, as {"kind", "text", "args"}. `text` is a
## template with at most one %d and `args` holds its values (empty when the text has none).
static func explain(board: Array, side: int, cell: int) -> Dictionary:
	var moves: Array = R.legal_moves(board, side)
	var mine: Dictionary = {}
	for m in moves:
		if int(m["cell"]) == cell:
			mine = m
	if mine.is_empty():
		return _result(KIND_ILLEGAL, TEXT_ILLEGAL, [])
	if CORNERS.has(cell):
		return _result(KIND_CORNER, TEXT_CORNER, [])
	var after: Array = R.place(board, side, mine)
	var margin: Dictionary = _margin_reason(board, side, cell, moves, after)
	if not margin.is_empty():
		return margin
	if not R.is_over(after) and not R.has_move(after, -side):
		return _result(KIND_PASS, TEXT_PASS, [])
	if _has_corner_move(board, -side) and not _has_corner_move(after, -side):
		return _result(KIND_GUARD, TEXT_GUARD, [])
	var fewest: Dictionary = _fewest_reason(board, side, cell, moves)
	if not fewest.is_empty():
		return fewest
	if not _has_corner_move(after, -side) and _other_move_opens_corner(board, side, cell, moves):
		return _result(KIND_SAFE, TEXT_SAFE, [])
	if _is_edge(cell):
		return _result(KIND_EDGE, TEXT_EDGE, [])
	var flips: int = (mine["flips"] as Array).size()
	if flips == 1:
		return _result(KIND_COUNT, TEXT_COUNT_ONE, [])
	return _result(KIND_COUNT, TEXT_COUNT, [flips])


## The sentence for `explain`, with its values filled in. Kept for callers that do not translate.
static func reason(board: Array, side: int, cell: int) -> String:
	var r: Dictionary = explain(board, side, cell)
	var text: String = r["text"]
	var args: Array = r["args"]
	return text if args.is_empty() else text % args


## Exact final margin, only when the board after the move is nearly full. The cell must be the
## best move by exact margin; otherwise this reason does not apply.
static func _margin_reason(board: Array, side: int, cell: int, moves: Array, after: Array) -> Dictionary:
	if R.empties(after) > EXACT_MAX_EMPTIES:
		return {}
	var mine_margin: int = AI.exact_margin(board, side, cell)
	var best: int = mine_margin
	for m in moves:
		best = maxi(best, AI.exact_margin(board, side, int(m["cell"])))
	if mine_margin < best:
		return {}
	if mine_margin > 0:
		return _result(KIND_MARGIN_WIN, TEXT_MARGIN_WIN, [mine_margin])
	if mine_margin == 0:
		return _result(KIND_MARGIN_DRAW, TEXT_MARGIN_DRAW, [])
	return _result(KIND_MARGIN_LOSS, TEXT_MARGIN_LOSS, [-mine_margin])


## Applies when this move leaves the opponent the fewest replies of all `side`'s moves, and
## some other move leaves them more. Needs at least one reply, since zero means a pass or the end.
static func _fewest_reason(board: Array, side: int, cell: int, moves: Array) -> Dictionary:
	var fewest := 1000000
	var most := -1
	var mine_replies := 0
	for m in moves:
		var replies: int = R.legal_moves(R.place(board, side, m), -side).size()
		fewest = mini(fewest, replies)
		most = maxi(most, replies)
		if int(m["cell"]) == cell:
			mine_replies = replies
	if mine_replies < 1 or mine_replies != fewest or fewest >= most:
		return {}
	if mine_replies == 1:
		return _result(KIND_FEWEST, TEXT_FEWEST_ONE, [])
	return _result(KIND_FEWEST, TEXT_FEWEST, [mine_replies])


static func _other_move_opens_corner(board: Array, side: int, cell: int, moves: Array) -> bool:
	for m in moves:
		if int(m["cell"]) != cell and _has_corner_move(R.place(board, side, m), -side):
			return true
	return false


## True when `side` has a legal move on one of the four corners.
static func _has_corner_move(board: Array, side: int) -> bool:
	for c in CORNERS:
		if not R.flips_at(board, side, c).is_empty():
			return true
	return false


static func _is_edge(cell: int) -> bool:
	var r: int = cell >> 3
	var c: int = cell & 7
	return r == 0 or r == 7 or c == 0 or c == 7


static func _result(kind: String, text: String, args: Array) -> Dictionary:
	return {"kind": kind, "text": text, "args": args}
