extends RefCounted
## Kalah rules for Mancala Shore (DESIGN.md §Rules). Static and pure: no nodes,
## no randomness. Every function returns new values; inputs are never mutated.
##
## Board: 14 ints. Indices 0-5 are side 0's pits (left to right along the bottom),
## 6 is side 0's store, 7-12 are side 1's pits (right to left along the top), and
## 13 is side 1's store. Pit p sits opposite pit 12 - p.


## Each side starts with `stones` in every pit; both stores are empty.
static func start(stones: int) -> Array:
	var b: Array = []
	for i in range(14):
		b.append(0)
	for p in pits_of(0) + pits_of(1):
		b[p] = stones
	return b


static func pits_of(side: int) -> Array:
	if side == 0:
		return [0, 1, 2, 3, 4, 5]
	return [7, 8, 9, 10, 11, 12]


static func store_of(side: int) -> int:
	return 6 if side == 0 else 13


static func opponent_store(side: int) -> int:
	return 13 if side == 0 else 6


static func owns(side: int, pit: int) -> bool:
	if side == 0:
		return pit >= 0 and pit <= 5
	return pit >= 7 and pit <= 12


## Index-based loops, not pits_of(): these run millions of times inside the search.
static func side_stones(board: Array, side: int) -> int:
	var base := 0 if side == 0 else 7
	var total := 0
	for i in range(6):
		total += int(board[base + i])
	return total


## Non-empty pits the side may lift, in index order.
static func legal(board: Array, side: int) -> Array:
	var base := 0 if side == 0 else 7
	var out: Array = []
	for i in range(6):
		if int(board[base + i]) > 0:
			out.append(base + i)
	return out


## Lifts the pit and sows one stone per pit counter-clockwise, skipping the
## opponent's store. Returns board (new array), extra_turn, captured (stones moved
## to the mover's store by the capture, including the capturing stone), last (the
## final pit, -1 for an illegal pick) and path (every pit that received a stone,
## in order).
static func sow(board: Array, side: int, pit: int) -> Dictionary:
	var b: Array = board.duplicate()
	if not owns(side, pit) or int(b[pit]) == 0:
		return {"board": b, "extra_turn": false, "captured": 0, "last": -1, "path": []}
	var path: Array = []
	var n := int(b[pit])
	b[pit] = 0
	var skip := opponent_store(side)
	var p := pit
	while n > 0:
		p = (p + 1) % 14
		if p == skip:
			continue
		b[p] = int(b[p]) + 1
		n -= 1
		path.append(p)
	var store := store_of(side)
	var extra := p == store
	var captured := 0
	# A stone that lands alone in an empty pit on the mover's side takes the stones opposite.
	if not extra and owns(side, p) and int(b[p]) == 1:
		var opp := 12 - p
		if int(b[opp]) > 0:
			captured = 1 + int(b[opp])
			b[store] = int(b[store]) + captured
			b[p] = 0
			b[opp] = 0
	return {"board": b, "extra_turn": extra, "captured": captured, "last": p, "path": path}


## The pit the last stone would land in, or -1 for an illegal pick.
static func landing(board: Array, side: int, pit: int) -> int:
	return int(sow(board, side, pit)["last"])


## True once either side's six pits are all empty.
static func game_over(board: Array) -> bool:
	return side_stones(board, 0) == 0 or side_stones(board, 1) == 0


## End-of-game sweep: each side's remaining stones go to its own store.
## Call it when game_over() is true; the result has no stones in any pit.
static func finish(board: Array) -> Array:
	var b: Array = board.duplicate()
	for side in [0, 1]:
		var remaining := side_stones(b, side)
		for p in pits_of(side):
			b[p] = 0
		b[store_of(side)] = int(b[store_of(side)]) + remaining
	return b


## Side with more stones in its store (0 or 1), or -1 for a draw.
## Only meaningful on a finished board (after finish()).
static func winner(board: Array) -> int:
	var a := int(board[6])
	var c := int(board[13])
	if a == c:
		return -1
	return 0 if a > c else 1


## Stones in a side's store: its score.
static func score_of(board: Array, side: int) -> int:
	return int(board[store_of(side)])


static func total_stones(board: Array) -> int:
	var total := 0
	for v in board:
		total += int(v)
	return total


## Shape check for a board loaded from a save: 14 non-negative ints, with the
## stone total fixed by the setting (12 pits' worth, `stones` per pit).
static func valid_board(board: Variant, stones: int) -> bool:
	if not board is Array or board.size() != 14:
		return false
	for v in board:
		if not (v is int) or v < 0:
			return false
	return total_stones(board) == 12 * stones
