extends RefCounted
## Chinese Checkers (Sternhalma) on the 121-hole star. Pure rules, no scene.
##
## Holes are numbered row by row from the top. Directions 0..5 run round a hole, and d + 3 is
## the way back. Points are numbered clockwise from the bottom, so the point across is p + 3.
## A game is its move list; the board is always replayed from it.
##
## State: {"n", "first", "turn", "board" (hole -> side or -1), "log" [[from, to], ...],
##         "by" [side, ...], "paths" [[hole, ...], ...], "winner"}.

const SEATS := {2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 6: [0, 1, 2, 3, 4, 5]}
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
## Buttons of yours in the far point from which the rest may trade places with a blocker.
const TRADE_FROM := 5
const TRADE_ROUND := 60  # and from this round on in any case, so no wall holds for ever

static var _cells: Array[Vector2i] = []  # hole -> (q, row); q + row + s = 0
static var _index := {}
static var _beside: Array = []  # hole -> [neighbour or -1] * 6
static var _points: Array = []  # point -> holes, tip first
static var _point_of: PackedInt32Array = []


static func _make() -> void:
	for row in range(-8, 9):
		for q in range(-8, 9):
			var s := -q - row
			var up := q >= -4 and row >= -4 and s >= -4
			var down := q <= 4 and row <= 4 and s <= 4
			if up or down:
				_index[Vector2i(q, row)] = _cells.size()
				_cells.append(Vector2i(q, row))
	_points = [[], [], [], [], [], []]
	for c in _cells:
		_beside.append(DIRS.map(func(d: Vector2i) -> int: return _index.get(c + d, -1)))
		var s := -c.x - c.y
		var p := -1
		if c.y > 4: p = 0
		elif c.x < -4: p = 1
		elif s > 4: p = 2
		elif c.y < -4: p = 3
		elif c.x > 4: p = 4
		elif s < -4: p = 5
		_point_of.append(p)
		if p >= 0:
			_points[p].append(_index[c])
	for p in 6:
		_points[p].sort_custom(func(a: int, b: int) -> bool: return _depth(a) > _depth(b) or (_depth(a) == _depth(b) and a < b))


static func _depth(h: int) -> int:
	var c := _cells[h]
	return maxi(maxi(absi(c.x), absi(c.y)), absi(c.x + c.y))


static func count() -> int:
	if _cells.is_empty():
		_make()
	return _cells.size()


static func row_of(h: int) -> int:
	count()
	return _cells[h].y


static func row_holes(row: int) -> Array:
	return range(count()).filter(func(h: int) -> bool: return _cells[h].y == row)


## Centre of a hole, in hole spacings from the middle of the star.
static func pos(h: int) -> Vector2:
	count()
	return Vector2(_cells[h].x + _cells[h].y / 2.0, _cells[h].y * sqrt(3.0) / 2.0)


static func beside(h: int, d: int) -> int:
	count()
	return _beside[h][d]


static func point(p: int) -> Array:
	count()
	return _points[p]


static func point_of(h: int) -> int:
	count()
	return _point_of[h]


static func opposite(h: int) -> int:
	count()
	return _index[-_cells[h]]


## Steps between two holes on an empty star.
static func distance(a: int, b: int) -> int:
	count()
	var d := _cells[a] - _cells[b]
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))


## Rows between a hole and the tip of a point.
static func rows_left(p: int, h: int) -> int:
	count()
	var c := _cells[h]
	var s := -c.x - c.y
	return 8 - [c.y, -c.x, s, -c.y, c.x, -s][p]


static func start_of(st: Dictionary, side: int) -> int:
	return SEATS[st["n"]][side]


static func goal_of(st: Dictionary, side: int) -> int:
	return (SEATS[st["n"]][side] + 3) % 6


static func new_game(n: int, first: int) -> Dictionary:
	var board := PackedInt32Array()
	board.resize(count())
	board.fill(-1)
	for side in n:
		for h in point(SEATS[n][side]):
			board[h] = side
	return {"n": n, "first": first, "turn": first, "board": board, "log": [], "by": [], "paths": [], "winner": -1}


static func home_count(st: Dictionary, side: int) -> int:
	var c := 0
	for h in point(goal_of(st, side)):
		c += 1 if st["board"][h] == side else 0
	return c


## True once buttons waiting outside may trade places with one that is in the way.
static func trades_open(st: Dictionary, side: int) -> bool:
	var full := true
	for h in point(goal_of(st, side)):
		full = full and st["board"][h] != -1
	return full or home_count(st, side) >= TRADE_FROM or st["log"].size() >= TRADE_ROUND * int(st["n"])


## Moving to `to` trades places with another side's button.
static func is_trade(st: Dictionary, to: int) -> bool:
	return st["board"][to] != -1 and st["board"][to] != st["turn"]


## Every place the button in `h` can end, as {hole: [h, landing, ..., hole]}. The path with
## the fewest hops is kept. Empty when it is not that side's turn.
static func moves_from(st: Dictionary, h: int, trades: Variant = null) -> Dictionary:
	count()
	var side: int = st["turn"]
	var out := {}
	if h < 0 or h >= _cells.size() or st["winner"] != -1 or st["board"][h] != side:
		return out
	var board: PackedInt32Array = st["board"]
	var goal := goal_of(st, side)
	var staying := _point_of[h] == goal
	var trade: bool = trades_open(st, side) if trades == null else trades
	for n in _beside[h]:
		if n >= 0 and _may_end(board, n, side, goal, staying, trade):
			out[n] = [h, n]
	var came := {h: -1}
	var queue: Array[int] = [h]
	var i := 0
	while i < queue.size():
		var here := queue[i]
		i += 1
		for d in 6:
			var over: int = _beside[here][d]
			if over < 0 or over == h or board[over] == -1:
				continue
			var land: int = _beside[over][d]
			if land < 0 or came.has(land):
				continue
			if board[land] == -1:
				came[land] = here
				queue.append(land)
			elif not _may_end(board, land, side, goal, staying, trade):
				continue
			else:
				came[land] = here  # a trade ends the chain
			if not out.has(land) and _may_end(board, land, side, goal, staying, trade):
				var path: Array = [land]
				var at: int = here
				while at != -1:
					path.push_front(at)
					at = came[at]
				out[land] = path
	return out


## An empty hole; or, near the end, a blocked hole of the far point. A button that has
## reached the far point may only move inside it.
static func _may_end(board: PackedInt32Array, to: int, side: int, goal: int, staying: bool, trade: bool) -> bool:
	var inside := _point_of[to] == goal
	if staying and not inside:
		return false
	return board[to] == -1 or (trade and inside and board[to] != side)


static func holes_of(st: Dictionary, side: int) -> Array:
	var out: Array = []
	for h in count():
		if st["board"][h] == side:
			out.append(h)
	return out


## Every move of the side to play, as [from, to, path].
static func all_moves(st: Dictionary) -> Array:
	var out: Array = []
	if st["winner"] != -1:
		return out
	var trade := trades_open(st, st["turn"])
	for h in holes_of(st, st["turn"]):
		var m := moves_from(st, h, trade)
		for to in m:
			out.append([h, to, m[to]])
	return out


static func can_move(st: Dictionary) -> bool:
	var trade := trades_open(st, st["turn"])
	return holes_of(st, st["turn"]).any(func(h: int) -> bool: return not moves_from(st, h, trade).is_empty())


## The state after a move; the same state when the move is not legal.
static func play(st: Dictionary, from: int, to: int) -> Dictionary:
	var m := moves_from(st, from)
	if not m.has(to):
		return st
	var out := st.duplicate(true)
	out["board"] = moved(st["board"], from, to)
	out["log"].append([from, to])
	out["by"].append(st["turn"])
	out["paths"].append(m[to])
	for i in st["n"]:  # the mover first; its trade may also have filled another side's point
		var side: int = (int(st["turn"]) + i) % int(st["n"])
		if home_count(out, side) == 10:
			out["winner"] = side
			return out
	for _i in st["n"]:  # a side with no move at all is passed over
		out["turn"] = (int(out["turn"]) + 1) % int(st["n"])
		if can_move(out):
			break
	return out


static func moved(board: PackedInt32Array, from: int, to: int) -> PackedInt32Array:
	var out := board.duplicate()
	out[from] = board[to]  # empty, or the button that was in the way
	out[to] = board[from]
	return out


static func is_over(st: Dictionary) -> bool:
	return st["winner"] != -1


## Rebuilds a game from its moves. {} when anything in it is not a legal game.
static func replay(n: Variant, first: Variant, log: Variant) -> Dictionary:
	if not n is int or not SEATS.has(n) or not first is int or first < 0 or first >= n or not log is Array:
		return {}
	var st := new_game(n, first)
	for m in log:
		if not m is Array or m.size() != 2 or not m.all(func(v: Variant) -> bool: return (v is int or v is float) and float(v) == floorf(float(v)) and absf(float(v)) < 1000.0):
			return {}
		var next := play(st, int(m[0]), int(m[1]))
		if next["log"].size() == st["log"].size():
			return {}
		st = next
	return st
