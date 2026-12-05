extends RefCounted
## Pure rules for Right of Way. Static functions only; no Node access.
##
## A board is an Array of 16 cells in row-major order (index = row * 4 + col).
## A cell is null (empty) or {"kind": "vehicle" | "override", "tier": int, "axis": "H" | "V" | "F"}.
## Overrides always use tier 0 and axis "F". A state is a plain Dictionary of
## ints, bools, strings, arrays and nulls, so it survives JSON. apply_move() and
## preview() never change their input.

const SIZE: int = 4
const CELLS: int = 16
const TIER_MAX: int = 8
const VERSION: int = 1
const CENTRE_CELLS: Array = [5, 6, 9, 10]
const DIRECTIONS: Array = ["left", "right", "up", "down"]
const NAMES: Array = ["Scooter", "E-Bike", "Robotaxi", "Shuttle", "Delivery Van", "Tram", "Hyper-Bus", "Transit Hub"]
## Spawn roll 0..99: below 85 Scooter, below 94 E-Bike, the rest Override.
const SPAWN_SCOOTER_BELOW: int = 85
const SPAWN_EBIKE_BELOW: int = 94
const START_TILES: int = 2
const DEFAULT_SEED: int = 0x9E3779B9
const MASK32: int = 0xFFFFFFFF
const COUNTER_MAX: int = 2000000000


## Builds a new game. The seed fixes the roundabout, the starting tiles and every
## later spawn. options.starting_tiles (default 2) sets the opening tile count.
static func new_game(seed_value: int, options: Dictionary = {}) -> Dictionary:
	var start: int = seed_value & MASK32
	if start == 0:
		start = DEFAULT_SEED
	var s: Dictionary = {
		"version": VERSION, "cells": _empty_cells(), "roundabout": 0, "score": 0,
		"moves": 0, "rng": start, "over": false, "changed": false, "blocked": [],
	}
	s["roundabout"] = CENTRE_CELLS[_draw(s, CENTRE_CELLS.size())]
	for _i in clampi(int(options.get("starting_tiles", START_TILES)), 0, CELLS):
		spawn(s)
	s["over"] = not has_legal_move(s)
	return s


## Applies one swipe. Returns a new state. When the board does not change, the
## result is an identical copy with changed=false: nothing spawns and the RNG is
## untouched.
static func apply_move(state: Dictionary, dir: String) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	s["changed"] = false
	if bool(s["over"]) or not DIRECTIONS.has(dir):
		return s
	var result: Dictionary = _slide(s["cells"], int(s["roundabout"]), dir)
	if not bool(result["changed"]):
		return s
	s["cells"] = result["cells"]
	s["score"] = int(s["score"]) + int(result["score"])
	s["moves"] = int(s["moves"]) + 1
	s["changed"] = true
	s["blocked"] = result["blocked"]
	spawn(s)
	s["over"] = not has_legal_move(s)
	return s


## What a swipe would do, without spawning. Returns {cells, score, changed, blocked}.
static func preview(state: Dictionary, dir: String) -> Dictionary:
	if not DIRECTIONS.has(dir):
		return {"cells": state["cells"], "score": 0, "changed": false, "blocked": []}
	return _slide(state["cells"], int(state["roundabout"]), dir)


static func legal_moves(state: Dictionary) -> Array:
	var out: Array = []
	for d in DIRECTIONS:
		if bool(preview(state, d)["changed"]):
			out.append(d)
	return out


static func has_legal_move(state: Dictionary) -> bool:
	return not legal_moves(state).is_empty()


## Suggests one good swipe. Each changing swipe is ranked by its preview score
## (higher first), then by empty cells after the slide (more first), then by
## blocked tiles (fewer first). Ties keep DIRECTIONS order. merges is the vehicle
## count before the swipe minus the count after: a merge removes one vehicle, while
## a move or an override consumption keeps every vehicle, so only merges count.
## Returns {dir, score, merges}; dir is "" when the game is over or no swipe changes
## the board. Pure: the input state is never changed.
static func hint(state: Dictionary) -> Dictionary:
	var best: Dictionary = {"dir": "", "score": 0, "merges": 0}
	if bool(state["over"]):
		return best
	var best_key: Array = []
	for d in DIRECTIONS:
		var result: Dictionary = preview(state, d)
		if not bool(result["changed"]):
			continue
		var key: Array = [int(result["score"]), _count_empty(result["cells"]), -(result["blocked"] as Array).size()]
		if best_key.is_empty() or _ranks_above(key, best_key):
			best_key = key
			best = {
				"dir": d,
				"score": int(result["score"]),
				"merges": _count_vehicles(state["cells"]) - _count_vehicles(result["cells"]),
			}
	return best


## True when key a is strictly better than key b, compared element by element.
static func _ranks_above(a: Array, b: Array) -> bool:
	for i in range(a.size()):
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


static func _count_vehicles(cells: Array) -> int:
	var n: int = 0
	for c in cells:
		if c != null and c["kind"] == "vehicle":
			n += 1
	return n


static func _count_empty(cells: Array) -> int:
	var n: int = 0
	for c in cells:
		if c == null:
			n += 1
	return n


## Adds one random tile to a random empty cell. Draws: cell, roll, axis.
static func spawn(s: Dictionary) -> void:
	var cells: Array = s["cells"]
	var empties: Array = []
	for i in CELLS:
		if cells[i] == null:
			empties.append(i)
	if empties.is_empty():
		return
	var target: int = int(empties[_draw(s, empties.size())])
	var roll: int = _draw(s, 100)
	if roll < SPAWN_SCOOTER_BELOW:
		cells[target] = tile("vehicle", 1, _axis_roll(s))
	elif roll < SPAWN_EBIKE_BELOW:
		cells[target] = tile("vehicle", 2, _axis_roll(s))
	else:
		cells[target] = tile("override", 0, "F")


static func tile(kind: String, tier: int, axis: String) -> Dictionary:
	return {"kind": kind, "tier": tier, "axis": axis}


static func value_of(tier: int) -> int:
	return 1 << tier


static func name_of(tier: int) -> String:
	return NAMES[clampi(tier, 1, TIER_MAX) - 1]


static func axis_word(axis: String) -> String:
	match axis:
		"H":
			return "moves left-right"
		"V":
			return "moves up-down"
	return "moves any way"


## xorshift32 step. Zero is never a valid state, so it maps to the default seed.
static func next_rng(value: int) -> int:
	var x: int = value & MASK32
	if x == 0:
		x = DEFAULT_SEED
	x = (x ^ ((x << 13) & MASK32)) & MASK32
	x = x ^ (x >> 17)
	x = (x ^ ((x << 5) & MASK32)) & MASK32
	return x


## Structural check for a loaded or constructed state.
static func valid_state(s: Dictionary) -> bool:
	for key in ["version", "cells", "roundabout", "score", "moves", "rng", "over", "changed", "blocked"]:
		if not s.has(key):
			return false
	if typeof(s["version"]) != TYPE_INT or int(s["version"]) != VERSION:
		return false
	if not _valid_cells(s["cells"]) or not _valid_blocked(s["blocked"]):
		return false
	if typeof(s["roundabout"]) != TYPE_INT or not CENTRE_CELLS.has(s["roundabout"]):
		return false
	if not _is_int(s["score"], 0, COUNTER_MAX) or not _is_int(s["moves"], 0, COUNTER_MAX):
		return false
	if not _is_int(s["rng"], 1, MASK32):
		return false
	if typeof(s["over"]) != TYPE_BOOL or typeof(s["changed"]) != TYPE_BOOL:
		return false
	return bool(s["over"]) == (not has_legal_move(s))


## Test and fixture helper: a state with the given board, zero score and a fixed RNG.
static func state_from(cells: Array, roundabout: int, seed_value: int = 12345) -> Dictionary:
	var start: int = seed_value & MASK32
	if start == 0:
		start = DEFAULT_SEED
	var s: Dictionary = {
		"version": VERSION, "cells": cells.duplicate(true), "roundabout": roundabout,
		"score": 0, "moves": 0, "rng": start, "over": false, "changed": false, "blocked": [],
	}
	s["over"] = not has_legal_move(s)
	return s


## Fixture notation: "H1" vehicle axis H tier 1, "V2", "F3", "X" override, "." empty.
static func parse_board(tokens: Array) -> Array:
	var out: Array = []
	for item in tokens:
		var token: String = str(item)
		if token == ".":
			out.append(null)
		elif token == "X":
			out.append(tile("override", 0, "F"))
		else:
			out.append(tile("vehicle", int(token.substr(1)), token.substr(0, 1)))
	return out


static func to_tokens(cells: Array) -> Array:
	var out: Array = []
	for c in cells:
		if c == null:
			out.append(".")
		elif c["kind"] == "override":
			out.append("X")
		else:
			out.append("%s%d" % [str(c["axis"]), int(c["tier"])])
	return out


# ---------------------------------------------------------------- slide engine

## Pure slide of a board. Returns {cells, score, changed, blocked}.
static func _slide(cells_in: Array, roundabout: int, dir: String) -> Dictionary:
	var ctx: Dictionary = {
		"work": cells_in.duplicate(true), "merged": _flags(), "vacated": _flags(),
		"arrived": _flags(), "score": 0, "horizontal": dir == "left" or dir == "right",
	}
	for line in _lines(dir):
		for i in range(SIZE):
			_step(ctx, line, i)
	_flip_roundabout(ctx, roundabout)
	var vacated: Array = ctx["vacated"]
	var merged: Array = ctx["merged"]
	var blocked: Array = []
	for c in CELLS:
		if cells_in[c] != null and cells_in[c]["kind"] == "vehicle" and not vacated[c] and not merged[c]:
			blocked.append(c)
	return {"cells": ctx["work"], "score": int(ctx["score"]), "changed": vacated.has(true), "blocked": blocked}


## Moves the tile at line position i toward the leading edge. Line positions run
## from the leading edge (0) to the trailing edge (3), so cells in front are settled.
static func _step(ctx: Dictionary, line: Array, i: int) -> void:
	var work: Array = ctx["work"]
	var src: int = line[i]
	var mover = work[src]
	if mover == null or mover["kind"] != "vehicle" or not _moves(mover, bool(ctx["horizontal"])):
		return
	var target: int = i
	var stop: String = ""
	for k in range(i - 1, -1, -1):
		var occupant = work[line[k]]
		if occupant == null:
			target = k
			continue
		if occupant["kind"] == "override":
			target = k
			stop = "consume"
		elif occupant["tier"] == mover["tier"] and not bool(ctx["merged"][line[k]]) and int(mover["tier"]) < TIER_MAX:
			target = k
			stop = "merge"
		break
	var dest: int = line[target]
	if stop == "merge":
		_merge(ctx, src, dest, mover)
	elif dest != src:
		var moved: Dictionary = mover.duplicate(true)
		if stop == "consume":
			moved["axis"] = "F"
		work[src] = null
		work[dest] = moved
		ctx["vacated"][src] = true
		ctx["arrived"][dest] = true


## Equal tiers merge whatever their axis. The survivor keeps the blocker's axis.
static func _merge(ctx: Dictionary, src: int, dest: int, mover: Dictionary) -> void:
	var work: Array = ctx["work"]
	var blocker: Dictionary = work[dest]
	var tier: int = int(mover["tier"]) + 1
	work[dest] = tile("vehicle", tier, str(blocker["axis"]))
	work[src] = null
	ctx["merged"][dest] = true
	ctx["vacated"][src] = true
	ctx["arrived"][dest] = true
	ctx["score"] = int(ctx["score"]) + value_of(tier)


## A vehicle that ended a swipe on the roundabout (having moved there) flips H<->V.
static func _flip_roundabout(ctx: Dictionary, r: int) -> void:
	var work: Array = ctx["work"]
	var here = work[r]
	if not bool(ctx["arrived"][r]) or here == null or here["kind"] != "vehicle" or here["axis"] == "F":
		return
	var flipped: String = "V" if here["axis"] == "H" else "H"
	work[r] = tile("vehicle", int(here["tier"]), flipped)


static func _moves(t: Dictionary, horizontal: bool) -> bool:
	var axis: String = str(t["axis"])
	return axis == "F" or (horizontal and axis == "H") or (not horizontal and axis == "V")


## Four lines per direction, each ordered from leading edge to trailing edge.
static func _lines(dir: String) -> Array:
	var out: Array = []
	for k in SIZE:
		var line: Array = []
		for j in SIZE:
			match dir:
				"left":
					line.append(k * SIZE + j)
				"right":
					line.append(k * SIZE + (SIZE - 1 - j))
				"up":
					line.append(j * SIZE + k)
				_:
					line.append((SIZE - 1 - j) * SIZE + k)
		out.append(line)
	return out


static func _axis_roll(s: Dictionary) -> String:
	return "H" if _draw(s, 2) == 0 else "V"


static func _draw(s: Dictionary, n: int) -> int:
	s["rng"] = next_rng(int(s["rng"]))
	return int(s["rng"]) % n


static func _empty_cells() -> Array:
	var out: Array = []
	for _i in CELLS:
		out.append(null)
	return out


static func _flags() -> Array:
	var out: Array = []
	for _i in CELLS:
		out.append(false)
	return out


static func _is_int(value: Variant, low: int, high: int) -> bool:
	return typeof(value) == TYPE_INT and int(value) >= low and int(value) <= high


static func _valid_cells(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	var arr: Array = value
	if arr.size() != CELLS:
		return false
	for c in arr:
		if c == null:
			continue
		if typeof(c) != TYPE_DICTIONARY or not _valid_tile(c):
			return false
	return true


static func _valid_tile(t: Dictionary) -> bool:
	match t.get("kind"):
		"vehicle":
			return _is_int(t.get("tier"), 1, TIER_MAX) and ["H", "V", "F"].has(t.get("axis"))
		"override":
			return _is_int(t.get("tier"), 0, 0) and t.get("axis") == "F"
	return false


static func _valid_blocked(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	for c in value:
		if not _is_int(c, 0, CELLS - 1):
			return false
	return true
