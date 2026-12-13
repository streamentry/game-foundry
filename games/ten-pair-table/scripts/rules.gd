extends RefCounted
## Ten Pair Table rules, pure and UI-free. A board is a flat array of digits 1-9 in reading
## order, COLS to a row (0 = cleared). Two tiles clear when they are equal or add to 10 and
## see each other along a line: reading order (a row, wrapping from the end of one row to the
## start of the next), a column, or a diagonal, with only cleared tiles between them. Rows
## that are completely cleared drop out, so the line of sight is always what the player sees.
## "Add rows" copies every tile still on the board, in order, onto the end.
## A game is a deal number plus the list of moves played, so undo is an exact replay.

const COLS := 8
const START_ROWS := 3
const ADDS_MAX := 4  ## Add-rows presses a board allows (plus one spare when you are stuck).
const WITNESS_ADDS := 3  ## Every dealt board is proven clearable with this many adds or fewer.
const ADD := -1
const SPARE := -2
const MAX_BOARD := 12000  ## deal numbers 1..MAX_BOARD

static var _cache: Dictionary = {}


# ── geometry ────────────────────────────────────────────────────────────────
## Tiles a tile at index i can see in the four forward directions (reading order,
## down, down-right, down-left), skipping cleared tiles.
static func sight(cells: Array, i: int) -> Array:
	var out: Array = []
	var n := cells.size()
	var j := i + 1
	while j < n and cells[j] == 0:
		j += 1
	if j < n:
		out.append(j)
	var r := i / COLS
	var c := i % COLS
	for dc in [0, 1, -1]:
		var k := 1
		while true:
			var cc: int = c + dc * k
			var idx: int = (r + k) * COLS + cc
			if cc < 0 or cc >= COLS or idx >= n:
				break
			if cells[idx] != 0:
				if not out.has(idx):
					out.append(idx)
				break
			k += 1
	return out


static func matches(x: int, y: int) -> bool:
	return x > 0 and y > 0 and (x == y or x + y == 10)


static func can_pair(cells: Array, a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= cells.size() or b >= cells.size():
		return false
	if not matches(cells[a], cells[b]):
		return false
	var lo := mini(a, b)
	var hi := maxi(a, b)
	return sight(cells, lo).has(hi)


## Every legal pair [lo, hi], lowest first tile first.
static func legal_pairs(cells: Array) -> Array:
	var out: Array = []
	for i in cells.size():
		if cells[i] == 0:
			continue
		for j in sight(cells, i):
			if matches(cells[i], cells[j]):
				out.append([i, j])
	return out


## Drops rows that are completely cleared, and trailing cleared tiles of a partial last row.
static func collapse(cells: Array) -> Array:
	var out: Array = []
	var r := 0
	while r * COLS < cells.size():
		var row: Array = cells.slice(r * COLS, mini((r + 1) * COLS, cells.size()))
		var any := false
		for v in row:
			any = any or v != 0
		if any:
			out.append_array(row)
		r += 1
	return out


# ── state ───────────────────────────────────────────────────────────────────
static func fresh(number: int, cells: Array) -> Dictionary:
	return {"number": number, "cells": cells, "adds": 0, "spare": false, "moves": []}


static func copy(st: Dictionary) -> Dictionary:
	return {"number": st["number"], "cells": (st["cells"] as Array).duplicate(), "adds": st["adds"],
		"spare": st["spare"], "moves": (st["moves"] as Array).duplicate(true)}


static func adds_left(st: Dictionary) -> int:
	return ADDS_MAX - int(st["adds"])


static func won(st: Dictionary) -> bool:
	return (st["cells"] as Array).is_empty()


static func stuck(st: Dictionary) -> bool:
	return not won(st) and legal_pairs(st["cells"]).is_empty()


## An add is allowed while pips remain, or once per board as the spare when no pair is left.
static func can_add(st: Dictionary) -> bool:
	if won(st):
		return false
	if adds_left(st) > 0:
		return true
	return not st["spare"] and stuck(st)


static func moves_last_is_spare(st: Dictionary) -> bool:
	var m: Array = st["moves"]
	return not m.is_empty() and m.back()[0] == SPARE


static func remaining(st: Dictionary) -> int:
	var n := 0
	for v in st["cells"]:
		if v != 0:
			n += 1
	return n


static func take(st: Dictionary, a: int, b: int) -> Dictionary:
	if not can_pair(st["cells"], a, b):
		return {}
	var nx := copy(st)
	var cells: Array = nx["cells"]
	cells[a] = 0
	cells[b] = 0
	nx["cells"] = collapse(cells)
	(nx["moves"] as Array).append([mini(a, b), maxi(a, b)])
	return nx


static func add_rows(st: Dictionary) -> Dictionary:
	if not can_add(st):
		return {}
	var nx := copy(st)
	var spare_use: bool = adds_left(st) <= 0
	var cells: Array = nx["cells"]
	for v in (st["cells"] as Array):
		if v != 0:
			cells.append(v)
	if spare_use:
		nx["spare"] = true
		(nx["moves"] as Array).append([SPARE, SPARE])
	else:
		nx["adds"] = int(nx["adds"]) + 1
		(nx["moves"] as Array).append([ADD, ADD])
	return nx


## Plays a move list from the deal. Returns {} when any move is not legal.
static func replay(number: int, moves: Array) -> Dictionary:
	var st := deal(number)
	for m in moves:
		if not (m is Array) or m.size() != 2:
			return {}
		for v in m:
			if not (v is int or v is float) or is_nan(float(v)):
				return {}
		var a := int(m[0])
		var b := int(m[1])
		if a == ADD or a == SPARE:
			st = add_rows(st)
		else:
			st = take(st, a, b)
		if st.is_empty():
			return {}
	return st


static func undo(st: Dictionary) -> Dictionary:
	var moves: Array = (st["moves"] as Array).duplicate(true)
	if moves.is_empty():
		return st
	moves.pop_back()
	return replay(int(st["number"]), moves)


static func valid(st: Variant) -> bool:
	if not (st is Dictionary):
		return false
	for k in ["number", "cells", "adds", "spare", "moves"]:
		if not st.has(k):
			return false
	for v in st["cells"]:
		if not (v is int) or v < 0 or v > 9:
			return false
	return true


# ── hints ───────────────────────────────────────────────────────────────────
static func why(x: int, y: int) -> String:
	if x == y:
		return "%d and %d are equal" % [x, y]
	return "%d + %d make 10" % [mini(x, y), maxi(x, y)]


## A legal pair to point at: the one nearest the top of the board, so the page clears from
## the top. {} when no pair exists.
static func hint(st: Dictionary) -> Dictionary:
	var pairs := legal_pairs(st["cells"])
	if pairs.is_empty():
		return {}
	var p: Array = pairs[0]
	return {"a": p[0], "b": p[1], "why": why(st["cells"][p[0]], st["cells"][p[1]])}


# ── generation ──────────────────────────────────────────────────────────────
## Greedy solver. mode "top" takes the pair nearest the top, "bottom" the one nearest the
## bottom, "random" a seeded random pair. Presses Add only when no pair exists.
## Returns {"ok": bool, "adds": int, "moves": Array}.
static func solve(cells_in: Array, max_adds: int, mode: String = "top", seed_value: int = 1) -> Dictionary:
	var cells := cells_in.duplicate()
	var adds := 0
	var moves: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var guard := 0
	while not cells.is_empty() and guard < 5000:
		guard += 1
		var pairs := legal_pairs(cells)
		if pairs.is_empty():
			if adds >= max_adds:
				return {"ok": false, "adds": adds, "moves": moves}
			for v in cells.duplicate():
				if v != 0:
					cells.append(v)
			adds += 1
			moves.append([ADD, ADD])
			continue
		var p: Array
		match mode:
			"bottom":
				p = pairs[pairs.size() - 1]
			"random":
				p = pairs[rng.randi_range(0, pairs.size() - 1)]
			_:
				p = pairs[0]
		cells[p[0]] = 0
		cells[p[1]] = 0
		cells = collapse(cells)
		moves.append(p)
	return {"ok": cells.is_empty(), "adds": adds, "moves": moves}


static func random_cells(rng: RandomNumberGenerator) -> Array:
	var cells: Array = []
	for i in START_ROWS * COLS:
		cells.append(rng.randi_range(1, 9))
	return cells


## Deterministic for a deal number: the first random board (from a seeded sequence) that has
## a few opening pairs and that the greedy "top" solver clears with WITNESS_ADDS adds or fewer.
static func deal(number: int) -> Dictionary:
	var n := clampi(number, 1, MAX_BOARD)
	if not _cache.has(n):
		_cache[n] = _generate(n)
	return fresh(n, (_cache[n] as Array).duplicate())


static func _generate(n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	var last: Array = []
	for attempt in 600:
		rng.seed = n * 7919 + attempt * 104729 + 17
		last = random_cells(rng)
		if legal_pairs(last).size() < 3:
			continue
		if solve(last, WITNESS_ADDS, "top")["ok"]:
			return last
	return last


static func attempts_needed(n: int) -> int:
	var rng := RandomNumberGenerator.new()
	for attempt in 600:
		rng.seed = n * 7919 + attempt * 104729 + 17
		var c := random_cells(rng)
		if legal_pairs(c).size() >= 3 and solve(c, WITNESS_ADDS, "top")["ok"]:
			return attempt + 1
	return 600
