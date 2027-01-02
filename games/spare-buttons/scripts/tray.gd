extends RefCounted
## The tray: rules only, no screen. A tray is a plain Dictionary so that it can be saved as it is.
## Squares are numbered row by row from the top left. The buttons to come are decided before the
## move and shown, and every draw comes from a number kept in the tray, so a move taken back and
## made again gives the same buttons.

const EMPTY := -1
const START := 5
const COMING := 3
const LINE := 5
const CARD := 20
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]
const TRAYS := {7: 5, 8: 6, 9: 7}  # squares a side: kinds of button
const MAX_NUMBER := 1 << 40


static func fresh(size: int, kinds: int, seed_number: int) -> Dictionary:
	var board: Array = []
	board.resize(size * size)
	board.fill(EMPTY)
	# Two numbers to draw from: one for squares, one for kinds. The kinds then come in the same
	# order whatever the player does, so today's tray deals everyone the same buttons.
	var s := {"size": size, "kinds": kinds, "board": board, "next": [], "rng": _start(seed_number),
		"mix": _start(seed_number * 31 + 7), "score": 0, "sewn": 0, "lines": 0, "moves": 0, "undone": 0,
		"over": false, "daily": ""}
	# Five to start, dealt again in the rare case that they are five of a kind in a row.
	while true:
		board.fill(EMPTY)
		for i in START:
			board[_free_square(s, [])] = _draw_kind(s)
		if find_lines(board, size).is_empty():
			break
	_announce(s)
	return s


static func daily_seed(date: String) -> int:
	var h := 2166136261
	for i in date.length():
		h = ((h ^ date.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


static func fresh_daily(date: String) -> Dictionary:
	var s := fresh(8, TRAYS[8], daily_seed(date))
	s["daily"] = date
	return s


## Every square the button on `from` can slide to: free squares joined edge to edge.
static func reachable(s: Dictionary, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if from < 0 or from >= s["board"].size() or int(s["board"][from]) == EMPTY:
		return out
	var came := _flood(s, from)
	for cell in came:
		if cell != from:
			out.append(cell)
	out.sort()
	return out


## The squares passed through, both ends included; empty when there is no way.
static func path(s: Dictionary, from: int, to: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n: int = s["board"].size()
	if from < 0 or from >= n or to < 0 or to >= n or from == to:
		return out
	if int(s["board"][from]) == EMPTY or int(s["board"][to]) != EMPTY:
		return out
	var came := _flood(s, from)
	if not came.has(to):
		return out
	var cell := to
	while cell != from:
		out.append(cell)
		cell = came[cell]
	out.append(from)
	out.reverse()
	return out


## {cell: the cell it was reached from}, breadth first, so paths are shortest.
static func _flood(s: Dictionary, from: int) -> Dictionary:
	var size := int(s["size"])
	var board: Array = s["board"]
	var came := {from: from}
	var queue: Array[int] = [from]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var col := cell % size
		var row := cell / size
		for step in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var c: int = col + step.x
			var r: int = row + step.y
			if c < 0 or c >= size or r < 0 or r >= size:
				continue
			var nxt := r * size + c
			if came.has(nxt) or int(board[nxt]) != EMPTY:
				continue
			came[nxt] = cell
			queue.append(nxt)
	return came


## Every run of five or more of one kind, as lists of squares.
static func runs(board: Array, size: int) -> Array:
	var out: Array = []
	for row in size:
		for col in size:
			var kind := int(board[row * size + col])
			if kind == EMPTY:
				continue
			for d in DIRECTIONS:
				var pc := col - d.x
				var pr := row - d.y
				if pc >= 0 and pc < size and pr >= 0 and pr < size and int(board[pr * size + pc]) == kind:
					continue  # not the start of this run
				var cells: Array[int] = []
				var c := col
				var r := row
				while c >= 0 and c < size and r >= 0 and r < size and int(board[r * size + c]) == kind:
					cells.append(r * size + c)
					c += d.x
					r += d.y
				if cells.size() >= LINE:
					out.append(cells)
	return out


## The squares that belong to any line, each once.
static func find_lines(board: Array, size: int) -> PackedInt32Array:
	var seen := {}
	for run in runs(board, size):
		for cell in run:
			seen[cell] = true
	var out := PackedInt32Array(seen.keys())
	out.sort()
	return out


static func points_for(count: int) -> int:
	if count < LINE:
		return 0
	return [10, 12, 18, 28, 42][mini(count - LINE, 4)]


static func points_of(board: Array, size: int) -> int:
	var total := 0
	for run in runs(board, size):
		total += points_for(run.size())
	return total


static func cards(sewn: int) -> int:
	return sewn / CARD


## One turn. Returns {ok, path, sewn: squares sewn, runs, arrived: [[kind, cell]], points}.
static func move(s: Dictionary, from: int, to: int) -> Dictionary:
	var result := {"ok": false, "path": PackedInt32Array(), "sewn": PackedInt32Array(), "runs": [], "arrived": [], "points": 0}
	if s["over"]:
		return result
	var way := path(s, from, to)
	if way.is_empty():
		return result
	result["ok"] = true
	result["path"] = way
	var board: Array = s["board"]
	board[to] = board[from]
	board[from] = EMPTY
	s["moves"] = int(s["moves"]) + 1
	if not _sew(s, result):
		_arrive(s, result)
		_sew(s, result)
		_announce(s)
	# A tray swept clean would leave nothing to move: the coming buttons drop in at once.
	if board.count(EMPTY) == board.size():
		if s["next"].is_empty():
			_announce(s)
		_arrive(s, result)
		_announce(s)
	_settle(s)
	return result


## Takes every line off the tray and counts it. True when there was one.
static func _sew(s: Dictionary, result: Dictionary) -> bool:
	var size := int(s["size"])
	var found := runs(s["board"], size)
	if found.is_empty():
		return false
	var cells := find_lines(s["board"], size)
	var points := 0
	for run in found:
		points += points_for(run.size())
	for cell in cells:
		s["board"][cell] = EMPTY
	s["score"] = int(s["score"]) + points
	s["sewn"] = int(s["sewn"]) + cells.size()
	s["lines"] = int(s["lines"]) + found.size()
	result["sewn"] = cells
	result["runs"] = found
	result["points"] = points
	return true


static func _arrive(s: Dictionary, result: Dictionary) -> void:
	var board: Array = s["board"]
	# Marks still free take their buttons first, so a displaced one cannot steal a mark.
	var waiting: Array = []
	for entry in s["next"]:
		var cell := int(entry[1])
		if int(board[cell]) == EMPTY:
			board[cell] = int(entry[0])
			result["arrived"].append([int(entry[0]), cell])
		else:
			waiting.append(entry)
	for entry in waiting:
		var cell := _free_square(s, [])
		if cell < 0:
			break
		board[cell] = int(entry[0])
		result["arrived"].append([int(entry[0]), cell])
	s["next"] = []


## Announces the next buttons, as many as there is room for.
static func _announce(s: Dictionary) -> void:
	var taken: Array = []
	var next: Array = []
	for i in COMING:
		var cell := _free_square(s, taken)
		if cell < 0:
			break
		taken.append(cell)
		next.append([_draw_kind(s), cell])
	s["next"] = next


static func _settle(s: Dictionary) -> void:
	var free := 0
	for v in s["board"]:
		if int(v) == EMPTY:
			free += 1
	s["over"] = free == 0
	# A line can clear a tray whose announcements were cut short for lack of room.
	if not s["over"] and s["next"].size() < mini(COMING, free):
		var taken: Array = s["next"].map(func(e: Array) -> int: return int(e[1]))
		while s["next"].size() < mini(COMING, free):
			var cell := _free_square(s, taken)
			if cell < 0:
				break
			taken.append(cell)
			s["next"].append([_draw_kind(s), cell])


static func _free_square(s: Dictionary, taken: Array) -> int:
	var free: Array[int] = []
	var board: Array = s["board"]
	for i in board.size():
		if int(board[i]) == EMPTY and not taken.has(i):
			free.append(i)
	return -1 if free.is_empty() else free[_draw(s, free.size())]


# A small generator of our own (Lehmer), so a tray deals the same on every device and version.
static func _start(seed_number: int) -> int:
	return (absi(seed_number) % 2147483646) + 1


static func _draw(s: Dictionary, below: int, from: String = "rng") -> int:
	s[from] = (int(s[from]) * 48271) % 2147483647
	return (int(s[from]) >> 7) % below


static func _draw_kind(s: Dictionary) -> int:
	return _draw(s, int(s["kinds"]), "mix")


## A tray read back from a file, checked field by field; {} when anything is wrong.
static func restore(data: Variant) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = data
	for key in ["size", "kinds", "board", "next", "rng", "mix", "score", "sewn", "lines", "moves", "undone", "over", "daily"]:
		if not d.has(key):
			return {}
	var size := _whole(d["size"])
	if not TRAYS.has(size) or _whole(d["kinds"]) != TRAYS[size]:
		return {}
	var kinds: int = TRAYS[size]
	if typeof(d["board"]) != TYPE_ARRAY or d["board"].size() != size * size:
		return {}
	var board: Array = []
	for v in d["board"]:
		var k := _whole(v)
		if k < EMPTY or k >= kinds or k == -2:
			return {}
		board.append(k)
	if typeof(d["next"]) != TYPE_ARRAY or d["next"].size() > COMING:
		return {}
	var next: Array = []
	for entry in d["next"]:
		if typeof(entry) != TYPE_ARRAY or entry.size() != 2:
			return {}
		var k := _whole(entry[0])
		var cell := _whole(entry[1])
		if k < 0 or k >= kinds or cell < 0 or cell >= size * size:
			return {}
		next.append([k, cell])
	var out := {"size": size, "kinds": kinds, "board": board, "next": next}
	for key in ["rng", "mix", "score", "sewn", "lines", "moves", "undone"]:
		var n := _whole(d[key])
		if n < 0:
			return {}
		out[key] = n
	if out["rng"] < 1 or out["mix"] < 1 or typeof(d["over"]) != TYPE_BOOL or typeof(d["daily"]) != TYPE_STRING:
		return {}
	# A tray is over exactly when no square is free.
	if d["over"] != (not board.has(EMPTY)):
		return {}
	out["over"] = d["over"]
	out["daily"] = d["daily"]
	# The same key order as fresh(), so that a saved and a live tray compare equal.
	return {"size": out["size"], "kinds": out["kinds"], "board": out["board"], "next": out["next"], "rng": out["rng"],
		"mix": out["mix"], "score": out["score"], "sewn": out["sewn"], "lines": out["lines"], "moves": out["moves"],
		"undone": out["undone"], "over": out["over"], "daily": out["daily"]}


## The value as a whole number, or -2 when it is not one.
static func _whole(v: Variant) -> int:
	if typeof(v) == TYPE_INT:
		return v if absi(v) < MAX_NUMBER else -2
	if typeof(v) == TYPE_FLOAT and is_finite(v) and v == floor(v) and absf(v) < float(MAX_NUMBER):
		return int(v)
	return -2
