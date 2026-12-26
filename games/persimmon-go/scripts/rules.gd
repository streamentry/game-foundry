extends RefCounted
## Pure 9x9 Go rules for Persimmon Go. Static functions only; no UI, no randomness.
## Spec: DESIGN.md "Rules as built" > Code contract.
##
## Point p = row * 9 + col (row 0 at the top). Cells: 0 empty, 1 black, 2 white.
## side: 0 black, 1 white. Log codes: PASS = 81, PLAY_ON = 82.

const N := 9
const CELLS := 81
const PASS := 81
const PLAY_ON := 82
const EMPTY := 0
const BLACK := 1
const WHITE := 2
const HEADS := [0, 2, 3, 4]
## Head-start points as p = row * 9 + col, indexed by head size:
## (2,6), (6,2), then (6,6) for 3 and (2,2) for 4. Black stones.
const HEAD_POINTS := [[], [], [24, 56], [24, 56, 60], [24, 56, 60, 20]]

## Neighbour table, built once. Each entry is an Array of the orthogonal neighbours of p.
static var _NB: Array = _build_neighbours()


@warning_ignore("integer_division")
static func _build_neighbours() -> Array:
	var table: Array = []
	for p in CELLS:
		var row: int = p / N
		var col: int = p % N
		var list: Array = []
		if row > 0:
			list.append(p - N)
		if row < N - 1:
			list.append(p + N)
		if col > 0:
			list.append(p - 1)
		if col < N - 1:
			list.append(p + 1)
		table.append(list)
	return table


static func _empty_board() -> Array:
	var board: Array = []
	board.resize(CELLS)
	board.fill(EMPTY)
	return board


## Position key for "seen": the 81 cells as a String of digits.
static func _key(board: Array) -> String:
	var bytes := PackedByteArray()
	bytes.resize(CELLS)
	for p in CELLS:
		bytes[p] = 48 + int(board[p])
	return bytes.get_string_from_ascii()


static func new_game(head: int = 0) -> Dictionary:
	var h: int = head if HEADS.has(head) else 0
	var board := _empty_board()
	for p in HEAD_POINTS[h]:
		board[p] = BLACK
	var st := {
		"head": h,
		"log": [],
		"board": board,
		"turn": 1 if h > 0 else 0,
		"caps": [0, 0],
		"passes": 0,
		"counting": false,
		"seen": {},
	}
	st["seen"][_key(board)] = true
	return st


## A position for problems. Head 0, empty log. Invalid entries are ignored.
static func from_position(black: Array, white: Array, turn: int = 0) -> Dictionary:
	var board := _empty_board()
	for p in black:
		if typeof(p) == TYPE_INT and p >= 0 and p < CELLS:
			board[p] = BLACK
	for p in white:
		if typeof(p) == TYPE_INT and p >= 0 and p < CELLS:
			board[p] = WHITE
	var st := {
		"head": 0,
		"log": [],
		"board": board,
		"turn": 1 if turn == 1 else 0,
		"caps": [0, 0],
		"passes": 0,
		"counting": false,
		"seen": {},
	}
	st["seen"][_key(board)] = true
	return st


## Connected group of the stone at start; start must hold a stone (callers check).
## Returns {"stones", "breaths"} unsorted. Iterative flood fill.
## Bit 1 of mark = stone visited, bit 2 = empty point already counted as a breath.
static func _group(board: Array, start: int) -> Dictionary:
	var colour: int = board[start]
	var stones: Array = []
	var breaths: Array = []
	var mark := PackedByteArray()
	mark.resize(CELLS)
	mark.fill(0)
	var stack: Array = [start]
	mark[start] = 1
	while not stack.is_empty():
		var q: int = stack.pop_back()
		stones.append(q)
		for n in _NB[q]:
			var v: int = board[n]
			if v == colour:
				if mark[n] == 0:
					mark[n] = 1
					stack.append(n)
			elif v == EMPTY and (mark[n] & 2) == 0:
				mark[n] = mark[n] | 2
				breaths.append(n)
	return {"stones": stones, "breaths": breaths}


static func _refused(why: String) -> Dictionary:
	return {"why": why, "takes": [], "board": [], "breaths": [], "key": ""}


## Evaluates a point move without changing st. Used by why_not, play and preview.
## Order: range, counting, taken, breath (suicide after captures), repeat (superko).
static func _try(st: Dictionary, p: int) -> Dictionary:
	if p < 0 or p >= CELLS:
		return _refused("range")
	if st["counting"]:
		return _refused("counting")
	var before: Array = st["board"]
	if before[p] != EMPTY:
		return _refused("taken")
	var colour: int = int(st["turn"]) + 1
	var foe: int = 3 - colour
	var board: Array = before.duplicate()
	board[p] = colour
	var takes: Array = []
	for n in _NB[p]:
		if board[n] == foe:
			var foe_group: Dictionary = _group(board, n)
			var foe_breaths: Array = foe_group["breaths"]
			if foe_breaths.is_empty():
				for s in foe_group["stones"]:
					board[s] = EMPTY
					takes.append(s)
	takes.sort()
	var own: Dictionary = _group(board, p)
	var breaths: Array = own["breaths"]
	breaths.sort()
	if breaths.is_empty():
		return {"why": "breath", "takes": takes, "board": board, "breaths": breaths, "key": ""}
	var key: String = _key(board)
	if st["seen"].has(key):
		return {"why": "repeat", "takes": takes, "board": board, "breaths": breaths, "key": key}
	return {"why": "", "takes": takes, "board": board, "breaths": breaths, "key": key}


static func _copy(st: Dictionary) -> Dictionary:
	return {
		"head": st["head"],
		"log": (st["log"] as Array).duplicate(),
		"board": (st["board"] as Array).duplicate(),
		"turn": st["turn"],
		"caps": (st["caps"] as Array).duplicate(),
		"passes": st["passes"],
		"counting": st["counting"],
		"seen": (st["seen"] as Dictionary).duplicate(),
	}


## Returns a new state, or the very same st object when the move is not legal.
## Never mutates st. Codes: a point 0..80, PASS, PLAY_ON.
static func play(st: Dictionary, code: int) -> Dictionary:
	if code == PASS:
		if st["counting"]:
			return st
		var passed := _copy(st)
		passed["log"].append(PASS)
		passed["passes"] = int(st["passes"]) + 1
		passed["turn"] = 1 - int(st["turn"])
		passed["counting"] = int(passed["passes"]) >= 2
		return passed
	if code == PLAY_ON:
		if not st["counting"]:
			return st
		var resumed := _copy(st)
		resumed["log"].append(PLAY_ON)
		resumed["counting"] = false
		resumed["passes"] = 0
		return resumed
	var t: Dictionary = _try(st, code)
	if t["why"] != "":
		return st
	var moved := _copy(st)
	var mover: int = int(st["turn"])
	var caps: Array = moved["caps"]
	caps[mover] += (t["takes"] as Array).size()
	moved["board"] = t["board"]
	moved["seen"][t["key"]] = true
	moved["passes"] = 0
	moved["turn"] = 1 - mover
	moved["log"].append(code)
	return moved


## Reason a point is refused: "" legal | "taken" | "breath" | "repeat" | "counting" | "range".
## Points only; PASS and PLAY_ON are handled by play().
static func why_not(st: Dictionary, p: int) -> String:
	var t: Dictionary = _try(st, p)
	return t["why"]


## Replays a log from a fresh game. {} if anything is not legal. Accepts JSON floats.
static func replay(head: int, log: Variant) -> Dictionary:
	if typeof(log) != TYPE_ARRAY or not HEADS.has(head):
		return {}
	var st: Dictionary = new_game(head)
	for entry in log:
		var code: int = _as_code(entry)
		if code < 0:
			return {}
		var nxt: Dictionary = play(st, code)
		if is_same(nxt, st):
			return {}
		st = nxt
	return st


## Integer code for an int or an integral float in 0..82, otherwise -1.
static func _as_code(v: Variant) -> int:
	match typeof(v):
		TYPE_INT:
			var i: int = v
			return i if i >= 0 and i <= PLAY_ON else -1
		TYPE_FLOAT:
			var f: float = v
			if is_nan(f) or is_inf(f) or f < 0.0 or f > float(PLAY_ON) or f != floor(f):
				return -1
			return int(f)
		_:
			return -1


## Stones of the group at p with its breaths, both sorted. Empty arrays on an empty point.
static func group(board: Array, p: int) -> Dictionary:
	if p < 0 or p >= CELLS or board[p] == EMPTY:
		return {"stones": [], "breaths": []}
	var g: Dictionary = _group(board, p)
	var stones: Array = g["stones"]
	var breaths: Array = g["breaths"]
	stones.sort()
	breaths.sort()
	return {"stones": stones, "breaths": breaths}


## What a move would do. takes = points captured; breaths = breaths of the stone's group after
## the move (captures included). For range, counting and taken points both lists are empty.
static func preview(st: Dictionary, p: int) -> Dictionary:
	var t: Dictionary = _try(st, p)
	var why: String = t["why"]
	if why == "range" or why == "counting" or why == "taken":
		return {"why": why, "takes": [], "breaths": []}
	return {"why": why, "takes": t["takes"], "breaths": t["breaths"]}


static func neighbours(p: int) -> Array:
	return (_NB[p] as Array).duplicate()


static func legal_moves(st: Dictionary) -> Array:
	var moves: Array = []
	if st["counting"]:
		return moves
	var board: Array = st["board"]
	for p in CELLS:
		if board[p] == EMPTY and _try(st, p)["why"] == "":
			moves.append(p)
	return moves


## Last played point (passes skipped), or -1.
static func last_point(st: Dictionary) -> int:
	var log: Array = st["log"]
	for i in range(log.size() - 1, -1, -1):
		var code: int = log[i]
		if code < PASS:
			return code
	return -1


static func komi(head: int) -> float:
	return 6.5 if head == 0 else 0.5


## Area count after taking the dead stones: their points become empty like any other. Empty regions reached by one
## colour belong to it; regions reached by both or neither count for nobody.
## owner: 0 neutral, 1 black, 2 white (live stones keep their colour).
static func count(board: Array, dead: Array, head: int) -> Dictionary:
	var b: Array = board.duplicate()
	for d in dead:
		if typeof(d) != TYPE_INT or d < 0 or d >= CELLS:
			continue
		var at: int = d
		b[at] = EMPTY
	var owner: Array = _empty_board()
	for p in CELLS:
		if b[p] != EMPTY:
			owner[p] = b[p]
	var mark := PackedByteArray()
	mark.resize(CELLS)
	mark.fill(0)
	for start in CELLS:
		if b[start] != EMPTY or mark[start] != 0:
			continue
		var region: Array = []
		var touch := 0
		var stack: Array = [start]
		mark[start] = 1
		while not stack.is_empty():
			var q: int = stack.pop_back()
			region.append(q)
			for n in _NB[q]:
				var v: int = b[n]
				if v == EMPTY:
					if mark[n] == 0:
						mark[n] = 1
						stack.append(n)
				else:
					touch = touch | v
		var o := 0
		if touch == BLACK:
			o = BLACK
		elif touch == WHITE:
			o = WHITE
		for q in region:
			owner[q] = o
	var black := 0
	var white_points := 0
	for p in CELLS:
		if owner[p] == BLACK:
			black += 1
		elif owner[p] == WHITE:
			white_points += 1
	var white: float = float(white_points) + komi(head)
	var margin: float = absf(float(black) - white)
	var winner := 0 if float(black) > white else 1
	return {"black": black, "white": white, "owner": owner, "winner": winner, "margin": margin}
