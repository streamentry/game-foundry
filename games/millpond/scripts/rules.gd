extends RefCounted
## Nine Men's Morris, pure rules. A game is its list of steps; everything else is replayed
## from it. See ../DESIGN.md › Rules as built.
##
## Points: ring * 8 + spot. Ring 0 is the outer square, 1 the middle, 2 the inner. Spots run
## clockwise from the top left corner: 0 TL, 1 top, 2 TR, 3 right, 4 BR, 5 bottom, 6 BL, 7 left.
## Sides are 0 and 1; the board holds 0 (empty), 1 (side 0) or 2 (side 1).
## A step is one whole number: placing on p is p; moving a to b is 100 + a * 24 + b; taking
## the stone on p is 1000 + p. Closing a mill keeps the turn until a stone is taken.

const N := 24
const STONES := 9
## The same position, with the same side to move, for the third time is a draw.
const REPEAT_LIMIT := 3
## 100 moves in a row (50 by each side) with no mill closed is a draw. Counted once both
## hands are empty.
const QUIET_LIMIT := 100

static var _adjacent: Array = []
static var _lines: Array = []
static var _lines_at: Array = []


static func _build() -> void:
	if not _lines.is_empty():
		return
	for ring in 3:
		for side in 4:
			_lines.append([ring * 8 + side * 2, ring * 8 + side * 2 + 1, ring * 8 + (side * 2 + 2) % 8])
	for spot in [1, 3, 5, 7]:
		_lines.append([spot, 8 + spot, 16 + spot])
	for p in N:
		var ring := p / 8
		var spot := p % 8
		var near: Array = [ring * 8 + (spot + 1) % 8, ring * 8 + (spot + 7) % 8]
		if spot % 2 == 1:
			if ring > 0:
				near.append(p - 8)
			if ring < 2:
				near.append(p + 8)
		near.sort()
		_adjacent.append(near)
		_lines_at.append(_lines.filter(func(line: Array) -> bool: return p in line))


static func adjacent(p: int) -> Array:
	_build()
	return _adjacent[p]


static func lines() -> Array:
	_build()
	return _lines


static func lines_at(p: int) -> Array:
	_build()
	return _lines_at[p]


## Where a point sits, in steps of one from the centre: x and y run from -3 to 3.
static func coord(p: int) -> Vector2:
	var half := 3 - p / 8
	return [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)][p % 8] * half


# ── steps ───────────────────────────────────────────────────────────────────
static func place_code(p: int) -> int:
	return p


static func move_code(a: int, b: int) -> int:
	return 100 + a * N + b


static func take_code(p: int) -> int:
	return 1000 + p


static func kind(code: int) -> String:
	if code >= 0 and code < N:
		return "place"
	if code >= 100 and code < 100 + N * N:
		return "move"
	if code >= 1000 and code < 1000 + N:
		return "take"
	return ""


## The point a moving stone leaves; -1 for other steps.
static func from(code: int) -> int:
	return (code - 100) / N if kind(code) == "move" else -1


## The point a step lands on, or takes from.
static func to(code: int) -> int:
	match kind(code):
		"place":
			return code
		"move":
			return (code - 100) % N
		"take":
			return code - 1000
	return -1


# ── state ───────────────────────────────────────────────────────────────────
static func new_game(first: int, fly: bool) -> Dictionary:
	var board: Array = []
	board.resize(N)
	board.fill(0)
	return {"board": board, "turn": first, "first": first, "fly": fly, "hand": [STONES, STONES],
		"taking": false, "mills": [], "log": [], "by": [], "seen": {}, "quiet": 0,
		"over": false, "winner": -1, "reason": ""}


## A game that starts from a given board, for tests, the computer and help pictures. It has
## no log to replay from.
static func position(board: Array, turn: int, hand: Array, fly: bool) -> Dictionary:
	var st := new_game(turn, fly)
	st["board"] = board.duplicate()
	st["hand"] = hand.duplicate()
	_note_position(st)
	return st


static func count(st: Dictionary, side: int) -> int:
	return st["board"].count(side + 1)


## Stones a side still owns: on the board and in the hand.
static func total(st: Dictionary, side: int) -> int:
	return count(st, side) + int(st["hand"][side])


## "place" while stones are in the hand, "fly" with three left (when flying is on), else "move".
static func phase(st: Dictionary, side: int) -> String:
	if st["hand"][side] > 0:
		return "place"
	if st["fly"] and count(st, side) == 3:
		return "fly"
	return "move"


static func in_mill(board: Array, p: int) -> bool:
	var who: int = board[p]
	if who == 0:
		return false
	for line in lines_at(p):
		if board[line[0]] == who and board[line[1]] == who and board[line[2]] == who:
			return true
	return false


## The lines a stone of `side` would complete on `to`, coming from `from` (-1 when placed).
static func mills_closed(board: Array, side: int, from_p: int, to_p: int) -> Array:
	var who := side + 1
	var out: Array = []
	for line in lines_at(to_p):
		var full := true
		for q in line:
			if q != to_p and (board[q] != who or q == from_p):
				full = false
		if full:
			out.append(line)
	return out


static func closes_mill(board: Array, side: int, from_p: int, to_p: int) -> bool:
	return not mills_closed(board, side, from_p, to_p).is_empty()


## Stones of the other side that may be taken now: those outside mills, or all of them when
## every one is in a mill.
static func can_take(st: Dictionary) -> Array:
	var them: int = 2 - int(st["turn"])
	var free: Array = []
	var all: Array = []
	for p in N:
		if st["board"][p] == them:
			all.append(p)
			if not in_mill(st["board"], p):
				free.append(p)
	return free if not free.is_empty() else all


## Stones of the other side that may not be taken now, because they are in a mill and a
## free stone exists.
static func shielded(st: Dictionary) -> Array:
	var ok := can_take(st)
	var them: int = 2 - int(st["turn"])
	var out: Array = []
	for p in N:
		if st["board"][p] == them and not p in ok:
			out.append(p)
	return out


## Where the stone on `from_p` may go for the side to move.
static func targets(st: Dictionary, from_p: int) -> Array:
	var side: int = st["turn"]
	if st["over"] or st["taking"] or from_p < 0 or from_p >= N or st["board"][from_p] != side + 1:
		return []
	var mode := phase(st, side)
	if mode == "place":
		return []
	var out: Array = []
	if mode == "fly":
		for p in N:
			if st["board"][p] == 0:
				out.append(p)
		return out
	for p in adjacent(from_p):
		if st["board"][p] == 0:
			out.append(p)
	return out


## The stones the side to move may move now.
static func sources(st: Dictionary) -> Array:
	var out: Array = []
	for p in N:
		if not targets(st, p).is_empty():
			out.append(p)
	return out


## Every legal step for the side to move.
static func steps(st: Dictionary) -> Array:
	var out: Array = []
	if st["over"]:
		return out
	if st["taking"]:
		for p in can_take(st):
			out.append(take_code(p))
		return out
	if phase(st, st["turn"]) == "place":
		for p in N:
			if st["board"][p] == 0:
				out.append(place_code(p))
		return out
	for a in N:
		for b in targets(st, a):
			out.append(move_code(a, b))
	return out


static func is_legal(st: Dictionary, code: int) -> bool:
	if st["over"]:
		return false
	var p := to(code)
	match kind(code):
		"take":
			return st["taking"] and p in can_take(st)
		"place":
			return not st["taking"] and phase(st, st["turn"]) == "place" and st["board"][p] == 0
		"move":
			return not st["taking"] and p in targets(st, from(code))
	return false


## The state after one step. An illegal step returns the state unchanged.
static func play(st: Dictionary, code: int) -> Dictionary:
	if not is_legal(st, code):
		return st
	var next := st.duplicate(true)
	var side: int = st["turn"]
	var p := to(code)
	next["log"].append(code)
	next["by"].append(side)
	next["mills"] = []
	if kind(code) == "take":
		next["board"][p] = 0
		next["taking"] = false
		_pass_turn(next)
		return next
	var a := from(code)
	var closed := mills_closed(st["board"], side, a, p)
	if a >= 0:
		next["board"][a] = 0
	else:
		next["hand"][side] -= 1
	next["board"][p] = side + 1
	var moving: bool = next["hand"][0] == 0 and next["hand"][1] == 0 and a >= 0
	if not closed.is_empty():
		next["mills"] = closed
		next["quiet"] = 0
		next["taking"] = count(next, 1 - side) > 0
		if next["taking"]:
			return next
	elif moving:
		next["quiet"] += 1
	_pass_turn(next)
	return next


static func _key(st: Dictionary) -> String:
	return "".join(st["board"].map(func(v: int) -> String: return str(v))) + str(st["turn"])


static func _note_position(st: Dictionary) -> int:
	if st["hand"][0] > 0 or st["hand"][1] > 0:
		return 0
	var k := _key(st)
	st["seen"][k] = int(st["seen"].get(k, 0)) + 1
	return st["seen"][k]


static func _end(st: Dictionary, winner_side: int, why: String) -> void:
	st["over"] = true
	st["winner"] = winner_side
	st["reason"] = why


## The turn goes to the other side, and the game is checked for its end. A win counts
## before a draw.
static func _pass_turn(st: Dictionary) -> void:
	var mover: int = st["turn"]
	var next_side := 1 - mover
	st["turn"] = next_side
	if total(st, next_side) < 3:
		_end(st, mover, "few")
		return
	if steps(st).is_empty():
		_end(st, mover, "blocked")
		return
	var times := _note_position(st)
	if times >= REPEAT_LIMIT:
		_end(st, -1, "repeat")
	elif st["quiet"] >= QUIET_LIMIT:
		_end(st, -1, "quiet")


static func is_over(st: Dictionary) -> bool:
	return st["over"]


## 0 or 1, or -1 for a draw or a game still in play.
static func winner(st: Dictionary) -> int:
	return st["winner"]


## The game a log describes, or {} when the log is not a legal game.
static func replay(first: Variant, fly: Variant, moves: Variant) -> Dictionary:
	if not (first is int or first is float) or not float(first) in [0.0, 1.0] or not fly is bool or not moves is Array:
		return {}
	var st := new_game(int(first), fly)
	for m in moves:
		if not (m is int or m is float) or float(m) != floorf(float(m)):
			return {}
		var next := play(st, int(m))
		if next["log"].size() == st["log"].size():
			return {}
		st = next
	return st


## How many steps of the log belong to turns before the last turn of `side` began. Undo
## cuts the log here. -1 when that side has not played.
static func last_turn_start(st: Dictionary, side: int) -> int:
	var i: int = st["by"].size() - 1
	while i >= 0:
		if st["by"][i] == side and kind(st["log"][i]) != "take":
			return i
		i -= 1
	return -1


## The steps of the most recent finished turn of `side`: one step, or two with a take.
static func last_turn(st: Dictionary, side: int) -> Array:
	var at := last_turn_start(st, side)
	if at < 0:
		return []
	var out: Array = [st["log"][at]]
	if at + 1 < st["log"].size() and st["by"][at + 1] == side and kind(st["log"][at + 1]) == "take":
		out.append(st["log"][at + 1])
	return out
