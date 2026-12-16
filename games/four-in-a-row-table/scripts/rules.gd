extends RefCounted
## Pure Four in a Row rules: a 7 x 6 grid, gravity drops, four in a row in any
## direction wins, a full grid with no four is a draw. No UI, no randomness: a game
## number decides who opens, so a number always gives the same game.
##
## State: {number, first, grid (42 ints, row 0 on top, 0 empty / 1 / 2), moves (the
## columns played, 0..6), turn (1 or 2), over, winner (0 none), line (the winning run
## as [row, col] pairs), draw}. Every function returns a new state; none mutates.

const COLS := 7
const ROWS := 6
const CELLS := 42
const DIRS := [[0, 1], [1, 0], [1, 1], [1, -1]]
const I18n = preload("res://scripts/i18n.gd")


static func new_game(number: int) -> Dictionary:
	var first := 1 if number % 2 == 1 else 2
	var grid: Array = []
	grid.resize(CELLS)
	grid.fill(0)
	return {"number": number, "first": first, "grid": grid, "moves": [], "turn": first,
		"over": false, "winner": 0, "line": [], "draw": false}


static func copy(st: Dictionary) -> Dictionary:
	return {"number": st["number"], "first": st["first"], "grid": (st["grid"] as Array).duplicate(),
		"moves": (st["moves"] as Array).duplicate(), "turn": st["turn"], "over": st["over"],
		"winner": st["winner"], "line": (st["line"] as Array).duplicate(true), "draw": st["draw"]}


static func other(p: int) -> int:
	return 3 - p


## Row (0 = top) where a disc dropped in `col` comes to rest, or -1 if the column is full.
static func landing_row(grid: Array, col: int) -> int:
	if col < 0 or col >= COLS:
		return -1
	for r in range(ROWS - 1, -1, -1):
		if grid[r * COLS + col] == 0:
			return r
	return -1


static func can_drop(st: Dictionary, col: int) -> bool:
	return not st["over"] and landing_row(st["grid"], col) >= 0


static func legal_cols(st: Dictionary) -> Array:
	var out: Array = []
	if st["over"]:
		return out
	for c in COLS:
		if landing_row(st["grid"], c) >= 0:
			out.append(c)
	return out


## The run of four or more discs of `p` through (r, c), as [row, col] pairs in order,
## or an empty array when there is none.
static func find_line(grid: Array, r: int, c: int, p: int) -> Array:
	for d in DIRS:
		var run: Array = [[r, c]]
		for s in [1, -1]:
			var rr: int = r + d[0] * s
			var cc: int = c + d[1] * s
			while rr >= 0 and rr < ROWS and cc >= 0 and cc < COLS and grid[rr * COLS + cc] == p:
				if s == 1:
					run.append([rr, cc])
				else:
					run.push_front([rr, cc])
				rr += d[0] * s
				cc += d[1] * s
		if run.size() >= 4:
			return run
	return []


## The state after the player to move drops a disc in `col`. An illegal drop returns
## an unchanged copy.
static func drop(st: Dictionary, col: int) -> Dictionary:
	var n := copy(st)
	if not can_drop(st, col):
		return n
	var r := landing_row(n["grid"], col)
	var p: int = n["turn"]
	n["grid"][r * COLS + col] = p
	n["moves"].append(col)
	var line := find_line(n["grid"], r, col, p)
	if not line.is_empty():
		n["over"] = true
		n["winner"] = p
		n["line"] = line
	elif n["moves"].size() >= CELLS:
		n["over"] = true
		n["draw"] = true
	else:
		n["turn"] = other(p)
	return n


## Columns where `p` would win at once by dropping a disc there.
static func winning_cols(st: Dictionary, p: int) -> Array:
	var out: Array = []
	if st["over"]:
		return out
	var grid: Array = (st["grid"] as Array).duplicate()
	for c in COLS:
		var r := landing_row(grid, c)
		if r < 0:
			continue
		grid[r * COLS + c] = p
		if not find_line(grid, r, c, p).is_empty():
			out.append(c)
		grid[r * COLS + c] = 0
	return out


## Replays saved data into a state. Returns {} when anything is not a legal game.
static func restore(data: Variant) -> Dictionary:
	if not (data is Dictionary):
		return {}
	var num: Variant = data.get("number")
	var mv: Variant = data.get("moves")
	if not ((num is int or num is float) and mv is Array):
		return {}
	if is_nan(float(num)) or float(num) < 1.0 or float(num) > 999999.0 or (mv as Array).size() > CELLS:
		return {}
	var st := new_game(int(num))
	for m in mv:
		if not (m is int or m is float) or is_nan(float(m)) or float(m) < 0.0 or float(m) >= float(COLS):
			return {}
		if not can_drop(st, int(m)):
			return {}
		st = drop(st, int(m))
	return st


static func valid(data: Variant) -> bool:
	return not restore(data).is_empty()


## The first `n` moves of a state, replayed (undo).
static func rewind(st: Dictionary, n: int) -> Dictionary:
	var out := new_game(st["number"])
	var mv: Array = st["moves"]
	for i in mini(n, mv.size()):
		out = drop(out, mv[i])
	return out


static func key(st: Dictionary) -> String:
	return "%d:%s" % [st["number"], ",".join((st["moves"] as Array).map(func(m: int) -> String: return str(m)))]


## "the middle column" / "the third column from the left". Each of the seven is one whole
## translated key, so no sentence is built from translated fragments.
static func phrase(col: int) -> String:
	match clampi(col, 0, COLS - 1):
		0:
			return I18n.t("the first column from the left")
		1:
			return I18n.t("the second column from the left")
		2:
			return I18n.t("the third column from the left")
		3:
			return I18n.t("the middle column")
		4:
			return I18n.t("the fifth column from the left")
		5:
			return I18n.t("the sixth column from the left")
		_:
			return I18n.t("the seventh column from the left")
