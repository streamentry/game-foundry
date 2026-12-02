extends RefCounted
## Heat Run rules as pure functions over plain Dictionaries and Arrays.
## No Node access, no clock, no files. Public functions never change their
## inputs: they return new states. Randomness is a xorshift32 stored in state.
const Catalog = preload("res://scripts/catalog.gd")

const VERSION: int = 1
const SIZE: int = 4
const CELL_COUNT: int = 16
const MAX_TIER: int = 8
const HEAT_LIMIT: int = 5
const QUIET_LIMIT: int = 8
const MAX_NOTE: int = 200
const MAX_HISTORY: int = 20000
const MAX_COUNT: int = 1000000000
const SEED_MASK: int = 0xFFFFFFFF
const DIRS: Array = ["up", "down", "left", "right"]


## Starts a run. options: start_tiles (1..16, default 2).
static func new_game(seed_value: int, options: Dictionary = {}) -> Dictionary:
	var state: Dictionary = {
		"version": VERSION,
		"seed": seed_value & SEED_MASK,
		"rng": _seed_rng(seed_value),
		"cells": _zeros(),
		"score": 0,
		"moves": 0,
		"heat": 0,
		"quiet": 0,
		"over": false,
		"note": "New run. Swipe or use the arrows.",
		"history": [],
	}
	var tiles: int = clampi(int(options.get("start_tiles", 2)), 1, CELL_COUNT)
	for i in range(tiles):
		_spawn_crime(state)
	state["over"] = not has_legal_move(state["cells"])
	return state


## Applies one turn. move = {"dir": "up" | "down" | "left" | "right"}.
## A move that changes nothing returns an identical copy and spawns nothing.
static func apply_move(state: Dictionary, move: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	var dir: String = str(move.get("dir", ""))
	if bool(next.get("over", true)) or not DIRS.has(dir):
		return next
	var slid: Dictionary = slide_board(next["cells"], dir)
	if not bool(slid["changed"]):
		return next
	var snapshot: Dictionary = state.duplicate(true)
	snapshot.erase("history")
	(next["history"] as Array).append(snapshot)
	next["moves"] = int(next["moves"]) + 1
	next["score"] = int(next["score"]) + int(slid["score"])
	var patrol: Dictionary = patrol_step(slid["cells"], dir)
	next["cells"] = patrol["cells"]
	next["heat"] = int(next["heat"]) + int(slid["heat"])
	var placed: int = _patrols_from_heat(next)
	var cooled: bool = _cool(next, bool(slid["tier4"]))
	_spawn_crime(next)
	next["over"] = not has_legal_move(next["cells"])
	next["note"] = _note(slid, patrol, placed, cooled)
	return next


## Returns the state before the last changing move, rng included.
static func undo(state: Dictionary) -> Dictionary:
	var copy: Dictionary = state.duplicate(true)
	var history: Array = copy["history"]
	if history.is_empty():
		return copy
	var restored: Dictionary = (history.pop_back() as Dictionary).duplicate(true)
	restored["history"] = history
	return restored


## True when a move advanced the turn counter, i.e. the board really changed.
static func changed(before: Dictionary, after: Dictionary) -> bool:
	return int(before["moves"]) != int(after["moves"])


## Highest crime tier (1..MAX_TIER) on the board, or 0 when none is on it.
## Pure: the input array is never changed.
static func max_tier(cells: Array) -> int:
	var top: int = 0
	for v in cells:
		if Catalog.is_tier(int(v)):
			top = maxi(top, int(v))
	return top


static func has_legal_move(cells: Array) -> bool:
	for dir in DIRS:
		if bool(slide_board(cells, str(dir))["changed"]):
			return true
	return false


## The slide that busts the fewest jobs to a Patrol. Ties go to the higher
## slide score, then to more empty cells; DIRS order breaks what is left.
## Returns {"dir", "reason"}, or empty strings when no slide changes the board.
## Pure and deterministic: no rng, no spawn, and the input is never changed.
static func suggest_move(state: Dictionary) -> Dictionary:
	var none: Dictionary = {"dir": "", "reason": ""}
	if bool(state.get("over", true)):
		return none
	var best: Dictionary = {}
	for dir in DIRS:
		var slid: Dictionary = slide_board(state["cells"], str(dir))
		if not bool(slid["changed"]):
			continue
		var patrol: Dictionary = patrol_step(slid["cells"], str(dir))
		var candidate: Dictionary = {
			"dir": str(dir),
			"slid": slid,
			"busts": int(patrol["busts"]),
			"score": int(slid["score"]),
			"empty": _empty_indices(patrol["cells"]).size(),
			"patrols": (state["cells"] as Array).has(Catalog.PATROL),
		}
		if best.is_empty() or _suggests_before(candidate, best):
			best = candidate
	if best.is_empty():
		return none
	return {"dir": str(best["dir"]), "reason": _suggest_reason(best)}


static func _suggests_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["busts"]) != int(b["busts"]):
		return int(a["busts"]) < int(b["busts"])
	if int(a["score"]) != int(b["score"]):
		return int(a["score"]) > int(b["score"])
	return int(a["empty"]) > int(b["empty"])


static func _suggest_reason(c: Dictionary) -> String:
	var slid: Dictionary = c["slid"]
	var dir: String = str(c["dir"])
	var merges: int = int(slid["merges"])
	var busts: int = int(c["busts"])
	if int(slid["patrol_clears"]) > 0 or int(slid["getaways"]) > 0:
		return "Slide %s: it takes a Patrol off the board." % dir
	if merges > 0 and busts == 0:
		return "Slide %s: merges %d job(s) and no job is busted." % [dir, merges]
	if merges > 0:
		return "Slide %s: merges %d job(s)." % [dir, merges]
	if busts == 0 and not (c["patrols"] as bool):
		return "Slide %s: it leaves the most room." % dir
	if busts == 0:
		return "Slide %s: no Patrol reaches a job." % dir
	return "Slide %s: it loses the fewest jobs." % dir


## Slide phase only: compaction, merges, Getaway Car and Crew resolution.
## Returns {cells, changed, score, heat, merges, tier4, crews, getaways, patrol_clears}.
static func slide_board(cells: Array, dir: String) -> Dictionary:
	var board: Array = cells.duplicate()
	var result: Dictionary = {"cells": board, "changed": false, "score": 0, "heat": 0,
		"merges": 0, "tier4": false, "crews": 0, "getaways": 0, "patrol_clears": 0}
	if not DIRS.has(dir):
		return result
	var crew_rows: Array = []
	for line in _lines(dir):
		_slide_line(board, line, result, crew_rows)
	for row in crew_rows:
		_clear_patrols_in_row(board, int(row), result)
	result["changed"] = not _same_array(cells, board)
	return result


## Patrol phase: each Patrol, in reading order, steps opposite to the swipe.
## Returns {cells, moved, busts, removed}.
static func patrol_step(cells: Array, dir: String) -> Dictionary:
	var board: Array = cells.duplicate()
	var out: Dictionary = {"cells": board, "moved": 0, "busts": 0, "removed": 0}
	if not DIRS.has(dir):
		return out
	var positions: Array = []
	for p in range(CELL_COUNT):
		if int(board[p]) == Catalog.PATROL:
			positions.append(p)
	var step: Vector2i = -_delta(dir)
	for p in positions:
		var tr: int = _row_of(int(p)) + step.x
		var tc: int = int(p) % SIZE + step.y
		if tr < 0 or tr >= SIZE or tc < 0 or tc >= SIZE:
			continue
		var target: int = tr * SIZE + tc
		var v: int = int(board[target])
		if v == Catalog.EMPTY:
			board[p] = Catalog.EMPTY
			board[target] = Catalog.PATROL
			out["moved"] = int(out["moved"]) + 1
		elif Catalog.is_tier(v):
			if v <= 2:
				board[target] = Catalog.EMPTY
				out["removed"] = int(out["removed"]) + 1
			else:
				board[target] = v - 2
			out["busts"] = int(out["busts"]) + 1
	return out


## Adds one spawn (crime tile or special) to a copy of the state.
static func spawn_one(state: Dictionary) -> Dictionary:
	var next: Dictionary = state.duplicate(true)
	_spawn_crime(next)
	return next


## Validates a saved or parsed state. Returns a normalized copy, or {} if invalid.
static func normalize(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = raw
	if typeof(data.get("history", null)) != TYPE_ARRAY:
		return {}
	var raw_history: Array = data["history"]
	if raw_history.size() > MAX_HISTORY:
		return {}
	var core: Dictionary = _normalize_core(data)
	if core.is_empty():
		return {}
	var history: Array = []
	for j in range(raw_history.size()):
		var item: Variant = raw_history[j]
		if typeof(item) != TYPE_DICTIONARY or (item as Dictionary).has("history"):
			return {}
		var snap: Dictionary = _normalize_core(item)
		if snap.is_empty() or int(snap["moves"]) != j:
			return {}
		history.append(snap)
	if int(core["moves"]) != history.size():
		return {}
	core["history"] = history
	return core


static func is_valid(state: Dictionary) -> bool:
	return not _normalize_core(state).is_empty() and typeof(state.get("history", null)) == TYPE_ARRAY


static func whole_in(value: Variant, low: int, high: int) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)


static func same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


# ---------------------------------------------------------------- slide

static func _slide_line(board: Array, line: Array, result: Dictionary, crew_rows: Array) -> void:
	var k: int = 0
	while k < SIZE:
		if int(board[line[k]]) == Catalog.PATROL:
			k += 1
			continue
		var wall: int = -1
		if k > 0 and int(board[line[k - 1]]) == Catalog.PATROL:
			wall = int(line[k - 1])
		var seg: Array = []
		while k < SIZE and int(board[line[k]]) != Catalog.PATROL:
			seg.append(int(line[k]))
			k += 1
		_slide_segment(board, seg, wall, result, crew_rows)


static func _slide_segment(board: Array, seg: Array, wall: int, result: Dictionary, crew_rows: Array) -> void:
	var tokens: Array = []
	for idx in seg:
		var v: int = int(board[idx])
		if v != Catalog.EMPTY:
			tokens.append(v)
	var out: Array = []
	var i: int = 0
	while i < tokens.size():
		var merged: int = -1
		if i + 1 < tokens.size():
			merged = _merge_result(int(tokens[i]), int(tokens[i + 1]))
		if merged < 0:
			out.append(tokens[i])
			i += 1
			continue
		i += 2
		if merged == Catalog.CREW:
			out.append(Catalog.CREW)
			result["crews"] = int(result["crews"]) + 1
			continue
		out.append(merged)
		result["merges"] = int(result["merges"]) + 1
		result["score"] = int(result["score"]) + (1 << merged)
		if merged >= 4:
			result["heat"] = int(result["heat"]) + merged - 3
			result["tier4"] = true
	for j in range(seg.size()):
		board[seg[j]] = out[j] if j < out.size() else Catalog.EMPTY
	for j in range(out.size()):
		if int(out[j]) == Catalog.CREW:
			board[seg[j]] = Catalog.EMPTY
			crew_rows.append(_row_of(int(seg[j])))
	if wall >= 0 and not out.is_empty() and int(out[0]) == Catalog.GETAWAY:
		board[seg[0]] = Catalog.EMPTY
		board[wall] = Catalog.EMPTY
		result["score"] = int(result["score"]) + 50
		result["getaways"] = int(result["getaways"]) + 1


static func _merge_result(a: int, b: int) -> int:
	if a == b and a >= 1 and a < MAX_TIER:
		return a + 1
	if (a == Catalog.DRIVER and b == Catalog.PLANNER) or (a == Catalog.PLANNER and b == Catalog.DRIVER):
		return Catalog.CREW
	return -1


static func _clear_patrols_in_row(board: Array, row: int, result: Dictionary) -> void:
	for c in range(SIZE):
		var idx: int = row * SIZE + c
		if int(board[idx]) == Catalog.PATROL:
			board[idx] = Catalog.EMPTY
			result["score"] = int(result["score"]) + 100
			result["patrol_clears"] = int(result["patrol_clears"]) + 1


## Lines of cell indices ordered from the leading edge to the trailing edge.
static func _lines(dir: String) -> Array:
	var out: Array = []
	for k in range(SIZE):
		var line: Array = []
		for j in range(SIZE):
			var r: int = k
			var c: int = j
			if dir == "right":
				c = SIZE - 1 - j
			elif dir == "up":
				r = j
				c = k
			elif dir == "down":
				r = SIZE - 1 - j
				c = k
			line.append(r * SIZE + c)
		out.append(line)
	return out


static func _delta(dir: String) -> Vector2i:
	match dir:
		"up":
			return Vector2i(-1, 0)
		"down":
			return Vector2i(1, 0)
		"left":
			return Vector2i(0, -1)
		"right":
			return Vector2i(0, 1)
	return Vector2i.ZERO


@warning_ignore("integer_division")
static func _row_of(index: int) -> int:
	return index / SIZE


static func _same_array(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if int(a[i]) != int(b[i]):
			return false
	return true


# ---------------------------------------------------------------- heat, spawns

static func _patrols_from_heat(state: Dictionary) -> int:
	var placed: int = 0
	while int(state["heat"]) >= HEAT_LIMIT:
		state["heat"] = int(state["heat"]) - HEAT_LIMIT
		if _place(state, Catalog.PATROL):
			placed += 1
	return placed


## Returns true when heat dropped by one this move.
static func _cool(state: Dictionary, tier4: bool) -> bool:
	if tier4:
		state["quiet"] = 0
	else:
		state["quiet"] = int(state["quiet"]) + 1
	if int(state["quiet"]) < QUIET_LIMIT:
		return false
	state["quiet"] = 0
	if int(state["heat"]) > 0:
		state["heat"] = int(state["heat"]) - 1
		return true
	return false


static func _spawn_crime(state: Dictionary) -> void:
	var empties: Array = _empty_indices(state["cells"])
	if empties.is_empty():
		return
	var pick: int = int(empties[_below(state, empties.size())])
	state["cells"][pick] = _roll_crime(state)


static func _roll_crime(state: Dictionary) -> int:
	var bands: Array = []
	if (state["cells"] as Array).has(Catalog.PATROL):
		bands.append([Catalog.GETAWAY, 8])
	if int(state["heat"]) >= 3:
		bands.append([Catalog.DRIVER, 4])
		bands.append([Catalog.PLANNER, 4])
	var roll: int = _below(state, 100)
	var low: int = 0
	for band in bands:
		var width: int = int(band[1])
		if roll >= low and roll < low + width:
			return int(band[0])
		low += width
	return Catalog.SMASH if _below(state, 10) == 0 else Catalog.PICKPOCKET


static func _place(state: Dictionary, code: int) -> bool:
	var empties: Array = _empty_indices(state["cells"])
	if empties.is_empty():
		return false
	var pick: int = int(empties[_below(state, empties.size())])
	state["cells"][pick] = code
	return true


static func _empty_indices(cells: Array) -> Array:
	var out: Array = []
	for i in range(cells.size()):
		if int(cells[i]) == Catalog.EMPTY:
			out.append(i)
	return out


static func _note(slid: Dictionary, patrol: Dictionary, placed: int, cooled: bool) -> String:
	var parts: Array = []
	if int(slid["merges"]) > 0:
		parts.append("Merged %d job(s)." % int(slid["merges"]))
	if int(slid["crews"]) > 0:
		parts.append("Crew cleared %d Patrol(s)." % int(slid["patrol_clears"]))
	if int(slid["getaways"]) > 0:
		parts.append("Getaway Car took out a Patrol.")
	if int(patrol["busts"]) > 0:
		parts.append("Patrol busted %d job(s)." % int(patrol["busts"]))
	if int(slid["heat"]) > 0:
		parts.append("Heat +%d." % int(slid["heat"]))
	if placed > 0:
		parts.append("Heat peaked: a Patrol rolled in.")
	if cooled:
		parts.append("Heat cooled by 1.")
	if parts.is_empty():
		parts.append("Slid.")
	return " ".join(PackedStringArray(parts)).left(MAX_NOTE)


# ---------------------------------------------------------------- rng

static func _seed_rng(seed_value: int) -> int:
	var s: int = seed_value & SEED_MASK
	if s == 0:
		s = 0x2545F491
	return s


static func _next(state: Dictionary) -> int:
	var x: int = int(state["rng"])
	x = (x ^ ((x << 13) & SEED_MASK)) & SEED_MASK
	x = x ^ (x >> 17)
	x = (x ^ ((x << 5) & SEED_MASK)) & SEED_MASK
	state["rng"] = x
	return x


static func _below(state: Dictionary, n: int) -> int:
	return _next(state) % n


static func _zeros() -> Array:
	var out: Array = []
	for i in range(CELL_COUNT):
		out.append(Catalog.EMPTY)
	return out


# ---------------------------------------------------------------- validation

static func _valid_code(n: int) -> bool:
	return n == Catalog.EMPTY or Catalog.is_tier(n) or n == Catalog.PATROL or n == Catalog.GETAWAY \
		or n == Catalog.DRIVER or n == Catalog.PLANNER


static func _normalize_core(d: Dictionary) -> Dictionary:
	if not whole_in(d.get("version", null), VERSION, VERSION):
		return {}
	if not whole_in(d.get("seed", null), 0, SEED_MASK) or not whole_in(d.get("rng", null), 1, SEED_MASK):
		return {}
	if not whole_in(d.get("score", null), 0, MAX_COUNT) or not whole_in(d.get("moves", null), 0, MAX_COUNT):
		return {}
	if not whole_in(d.get("heat", null), 0, HEAT_LIMIT - 1) or not whole_in(d.get("quiet", null), 0, QUIET_LIMIT - 1):
		return {}
	if typeof(d.get("over", null)) != TYPE_BOOL:
		return {}
	if typeof(d.get("note", null)) != TYPE_STRING or str(d["note"]).length() > MAX_NOTE:
		return {}
	var raw_cells: Variant = d.get("cells", null)
	if typeof(raw_cells) != TYPE_ARRAY or (raw_cells as Array).size() != CELL_COUNT:
		return {}
	var cells: Array = []
	for v in raw_cells:
		if not whole_in(v, 0, Catalog.PLANNER) or not _valid_code(int(v)):
			return {}
		cells.append(int(v))
	var out: Dictionary = {
		"version": VERSION,
		"seed": int(d["seed"]),
		"rng": int(d["rng"]),
		"cells": cells,
		"score": int(d["score"]),
		"moves": int(d["moves"]),
		"heat": int(d["heat"]),
		"quiet": int(d["quiet"]),
		"over": bool(d["over"]),
		"note": str(d["note"]),
	}
	if bool(out["over"]) == has_legal_move(cells):
		return {}
	return out
