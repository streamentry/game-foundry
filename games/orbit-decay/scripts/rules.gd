extends RefCounted
## Orbit Decay rules. Pure and deterministic: no Node access, no globals.
## Board: 3 rings (0 = low, 2 = high) x 8 sectors. Cell index = ring * 8 + sector.
## Cell codes: 0 empty, 1..8 tile tier, -1 debris, -2 laser broom.
## Fuel: a rotation on a full board costs 1 fuel; a move with a merge gives 1 back (up to FUEL_MAX).
## Public API never mutates its inputs; every state is a plain JSON-safe Dictionary.

const VERSION: int = 1
const RINGS: int = 3
const SECTORS: int = 8
const CELLS: int = 24
const EMPTY: int = 0
const DEBRIS: int = -1
const BROOM: int = -2
const MAX_TIER: int = 8
const SPEEDS: Array = [2, 1, 0]
const DIRS: Array = ["left", "right", "up", "down"]
const BROOM_PERCENT: int = 8
const FUEL_MAX: int = 2
const EXTRA_DEBRIS: int = 2
const SEED_MASK: int = 0x7FFFFFFF
const RNG_START: int = 0x2545F491
const MAX_COUNT: int = 10000000
const TIER_NAMES: Array = ["CubeSat", "MicroSat", "Relay", "Telescope", "Station", "Depot", "Lunar Gate", "Deep Gate"]


static func tier_name(code: int) -> String:
	if code >= 1 and code <= MAX_TIER:
		return TIER_NAMES[code - 1]
	if code == DEBRIS:
		return "Debris"
	if code == BROOM:
		return "Laser Broom"
	return "Empty"


static func tile_value(code: int) -> int:
	return 1 << code if code >= 1 and code <= MAX_TIER else 0


static func debris_count(state: Dictionary) -> int:
	var n: int = 0
	for v in state["cells"]:
		if int(v) == DEBRIS:
			n += 1
	return n


static func is_full(cells: Array) -> bool:
	return not cells.has(EMPTY)


## A rotation is refused: the board is full and no fuel is left.
static func rotation_blocked(state: Dictionary) -> bool:
	return is_full(state["cells"]) and int(state["fuel"]) <= 0


## A fresh game with `launches` starting pieces (default 2). Option: "launches".
static func new_game(seed_value: int, options: Dictionary = {}) -> Dictionary:
	var cells: Array = []
	for i in CELLS:
		cells.append(EMPTY)
	var state: Dictionary = _blank_state(cells, seed_value & SEED_MASK, FUEL_MAX)
	for i in int(options.get("launches", 2)):
		state = spawn_piece(state)
	state["over"] = is_over(state["cells"], int(state["fuel"]))
	return state


## Builds a state from an explicit cell list (used by tests and the simulator).
static func state_from_cells(cells: Array, rng_value: int, fuel: int = FUEL_MAX) -> Dictionary:
	var copy: Array = cells.duplicate()
	var state: Dictionary = _blank_state(copy, rng_value, clampi(fuel, 0, FUEL_MAX))
	state["over"] = is_over(copy, int(state["fuel"]))
	return state


static func _blank_state(cells: Array, rng_value: int, fuel: int) -> Dictionary:
	var rng: int = rng_value & 0xFFFFFFFF
	if rng == 0:
		rng = RNG_START
	return {
		"version": VERSION, "seed": rng_value & SEED_MASK, "rng": rng, "cells": cells,
		"score": 0, "moves": 0, "kessler": 0, "over": false, "fuel": fuel,
		"last_changed": false, "last_kessler": 0, "last_broom": 0, "last_gain": 0,
	}


## Applies one move and returns a NEW state. A move that changes nothing returns
## an identical copy with last_changed = false and spawns nothing.
## A rotation on a full board is refused at 0 fuel and otherwise costs 1 fuel.
static func apply_move(state: Dictionary, dir: String) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	s["last_changed"] = false
	s["last_kessler"] = 0
	s["last_broom"] = 0
	s["last_gain"] = 0
	if bool(s["over"]) or not DIRS.has(dir):
		return s
	var rotating: bool = dir == "left" or dir == "right"
	var full: bool = is_full(s["cells"])
	if rotating and full and int(s["fuel"]) <= 0:
		return s
	var before: Array = s["cells"].duplicate()
	var result: Dictionary = preview(before, dir)
	if not bool(result["changed"]):
		return s
	s["cells"] = result["cells"]
	s["score"] = int(s["score"]) + int(result["gain"])
	s["kessler"] = int(s["kessler"]) + int(result["kessler"])
	s["moves"] = int(s["moves"]) + 1
	s["last_changed"] = true
	s["last_kessler"] = int(result["kessler"])
	s["last_broom"] = int(result["broom"])
	s["last_gain"] = int(result["gain"])
	if rotating and full:
		s["fuel"] = int(s["fuel"]) - 1
	if int(result["gain"]) > 0:
		s["fuel"] = mini(FUEL_MAX, int(s["fuel"]) + 1)
	_add_debris(s, int(result["kessler"]))
	s["cells"] = drift_debris(s["cells"])
	s = spawn_piece(s)
	s["over"] = is_over(s["cells"], int(s["fuel"]))
	return s


## Resolves a move on a cell list without spawning or drifting debris.
## Returns {cells, changed, gain, kessler, broom}.
static func preview(cells: Array, dir: String) -> Dictionary:
	var res: Dictionary
	match dir:
		"left":
			res = _orbit(cells, -1)
		"right":
			res = _orbit(cells, 1)
		"up":
			res = _radial(cells, true)
		"down":
			res = _radial(cells, false)
		_:
			res = {"cells": cells.duplicate(), "gain": 0, "kessler": 0, "broom": 0}
	res["changed"] = res["cells"] != cells
	return res


## Legal directions. On a full board with no fuel, Left and Right are excluded.
static func legal_moves(cells: Array, fuel: int = FUEL_MAX) -> Array:
	var out: Array = []
	for d in DIRS:
		if is_full(cells) and fuel <= 0 and (d == "left" or d == "right"):
			continue
		if bool(preview(cells, String(d))["changed"]):
			out.append(d)
	return out


## One-ply hint: the allowed direction with the highest gain from preview(). Pure: it never
## mutates state and never touches the RNG. Ties keep the earlier DIRS order. Returns {} when the
## game is over or no allowed direction changes the board; otherwise {"dir": String, "gain": int}.
static func suggest(state: Dictionary) -> Dictionary:
	if bool(state["over"]):
		return {}
	var cells: Array = state["cells"]
	var blocked: bool = rotation_blocked(state)
	var best: Dictionary = {}
	for dir in DIRS:
		if blocked and (dir == "left" or dir == "right"):
			continue
		var result: Dictionary = preview(cells, String(dir))
		if not bool(result["changed"]):
			continue
		if best.is_empty() or int(result["gain"]) > int(best["gain"]):
			best = {"dir": String(dir), "gain": int(result["gain"])}
	return best


## Game over: the board is full, no thrust changes it at the current alignment, and no
## alignment reachable with the remaining fuel (1..fuel turns in either direction, each turn
## applying the ring speeds cumulatively) lets a thrust change it. A non-full board is never game over.
static func is_over(cells: Array, fuel: int = FUEL_MAX) -> bool:
	if not is_full(cells) or _thrust_changes(cells):
		return false
	for dir in ["left", "right"]:
		var board: Array = cells
		for k in range(1, fuel + 1):
			# Each turn is a real move: debris drifts afterwards and can free a cell.
			board = drift_debris(preview(board, dir)["cells"])
			if not is_full(board) or _thrust_changes(board):
				return false
	return true


static func _thrust_changes(cells: Array) -> bool:
	return bool(preview(cells, "up")["changed"]) or bool(preview(cells, "down")["changed"])


## Places one launch: random empty ring-0 cell, else ring 1, else ring 2.
## A Laser Broom is possible only while debris exists (8%). Otherwise CubeSat 90 / MicroSat 10.
static func spawn_piece(state: Dictionary) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	var cells: Array = s["cells"]
	var code: int = 1
	var broom: bool = cells.has(DEBRIS) and _roll(s, 100) < BROOM_PERCENT
	if broom:
		code = BROOM
	elif _roll(s, 100) >= 90:
		code = 2
	for ring in RINGS:
		var empties: Array = []
		for sector in SECTORS:
			var at: int = ring * SECTORS + sector
			if int(cells[at]) == EMPTY:
				empties.append(at)
		if not empties.is_empty():
			cells[int(empties[_roll(s, empties.size())])] = code
			break
	return s


## Debris drifts one sector clockwise (sector index + 1). It destroys a tier 1-2 tile,
## and is blocked by anything else, judged on the cells before any drift this step.
static func drift_debris(cells: Array) -> Array:
	var out: Array = cells.duplicate()
	for i in CELLS:
		if int(cells[i]) != DEBRIS:
			continue
		var ring: int = i / SECTORS
		var sector: int = i % SECTORS
		var target: int = ring * SECTORS + posmod(sector + 1, SECTORS)
		var t: int = int(cells[target])
		if t == EMPTY or (t >= 1 and t <= 2):
			out[i] = EMPTY
			out[target] = DEBRIS
	return out


## First-of-tier moment: the highest tier rose in this move to a new tier >= 3. Compares the board
## before the move with the board after it (no run history). Pure: never mutates its inputs.
## Returns {"tier": int, "index": int} with the lowest index holding the new peak, else {}.
static func new_peak(before_cells: Array, after_cells: Array) -> Dictionary:
	var pb: int = _peak_tier(before_cells)
	var pa: int = _peak_tier(after_cells)
	if pa <= pb or pa < 3:
		return {}
	return {"tier": pa, "index": after_cells.find(pa)}


## Highest tile tier on a cell list. Debris, brooms and empty cells are ignored.
static func _peak_tier(cells: Array) -> int:
	var best: int = 0
	for v in cells:
		var code: int = int(v)
		if code >= 1 and code <= MAX_TIER and code > best:
			best = code
	return best


## Validates and normalises a saved or parsed state. Returns {} when anything is wrong.
## Fuel is optional (a save without it gets FUEL_MAX); unknown fields from older builds are ignored.
static func from_json(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	if not (_whole(d.get("version"), VERSION, VERSION)
			and _whole(d.get("seed"), 0, SEED_MASK)
			and _whole(d.get("rng"), 1, 0xFFFFFFFF)
			and _whole(d.get("score"), 0, 1000000000)
			and _whole(d.get("moves"), 0, MAX_COUNT)
			and _whole(d.get("kessler"), 0, MAX_COUNT)
			and (not d.has("fuel") or _whole(d["fuel"], 0, FUEL_MAX))):
		return {}
	if typeof(d.get("cells")) != TYPE_ARRAY or d["cells"].size() != CELLS:
		return {}
	var cells: Array = []
	for v in d["cells"]:
		if not _whole(v, BROOM, MAX_TIER):
			return {}
		cells.append(int(v))
	var state: Dictionary = _blank_state(cells, int(d["seed"]), int(d.get("fuel", FUEL_MAX)))
	state["rng"] = int(d["rng"])
	state["score"] = int(d["score"])
	state["moves"] = int(d["moves"])
	state["kessler"] = int(d["kessler"])
	state["over"] = is_over(cells, int(state["fuel"]))
	return state


static func is_valid(state: Variant) -> bool:
	return not from_json(state).is_empty()


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)


static func _next(s: Dictionary) -> int:
	var x: int = int(s["rng"])
	x = (x ^ (x << 13)) & 0xFFFFFFFF
	x = x ^ (x >> 17)
	x = (x ^ (x << 5)) & 0xFFFFFFFF
	s["rng"] = x
	return x


static func _roll(s: Dictionary, n: int) -> int:
	return _next(s) % n


static func _add_debris(s: Dictionary, events: int) -> void:
	var cells: Array = s["cells"]
	for e in events:
		for k in EXTRA_DEBRIS:
			var empties: Array = _empties(cells)
			if empties.is_empty():
				return
			cells[int(empties[_roll(s, empties.size())])] = DEBRIS


static func _empties(cells: Array) -> Array:
	var out: Array = []
	for i in CELLS:
		if int(cells[i]) == EMPTY:
			out.append(i)
	return out


static func _orbit(cells: Array, sign_dir: int) -> Dictionary:
	var out: Array = []
	for i in CELLS:
		out.append(EMPTY)
	for ring in RINGS:
		var shift: int = posmod(sign_dir * int(SPEEDS[ring]), SECTORS)
		for sector in SECTORS:
			out[ring * SECTORS + posmod(sector + shift, SECTORS)] = cells[ring * SECTORS + sector]
	return {"cells": out, "gain": 0, "kessler": 0, "broom": 0}


static func _radial(cells: Array, outward: bool) -> Dictionary:
	var order: Array = [2, 1, 0] if outward else [0, 1, 2]
	var out: Array = cells.duplicate()
	var gain: int = 0
	var kessler: int = 0
	var broom: int = 0
	var cleared_rings: Array = []
	for sector in SECTORS:
		var index: Array = []
		var vals: Array = []
		for ring in order:
			var at: int = int(ring) * SECTORS + sector
			index.append(at)
			vals.append(int(cells[at]))
		var line: Dictionary = _slide_line(vals, order)
		for k in 3:
			out[index[k]] = line["vals"][k]
		gain += int(line["gain"])
		kessler += int(line["kessler"])
		for ring in line["broom_rings"]:
			broom += 1
			if not cleared_rings.has(ring):
				cleared_rings.append(ring)
	if not cleared_rings.is_empty():
		for i in CELLS:
			if int(out[i]) == DEBRIS and cleared_rings.has(i / SECTORS):
				out[i] = EMPTY
	return {"cells": out, "gain": gain, "kessler": kessler, "broom": broom}


## One radial line, index 0 = leading edge. Standard slide with merge-once.
## Debris is a fixed barrier. A broom that slides into debris is consumed and its ring's debris cleared.
## A tier >= 4 tile that moved, then meets a different tier >= 4 tile, shatters both (Kessler).
static func _slide_line(vals: Array, rings: Array) -> Dictionary:
	var out: Array = [EMPTY, EMPTY, EMPTY]
	var dest: int = 0
	var merged: int = -1
	var gain: int = 0
	var kessler: int = 0
	var broom_rings: Array = []
	for i in 3:
		var c: int = int(vals[i])
		if c == EMPTY:
			continue
		if c == DEBRIS:
			out[i] = DEBRIS
			dest = i + 1
		elif c == BROOM:
			if dest > 0 and int(out[dest - 1]) == DEBRIS:
				broom_rings.append(int(rings[dest - 1]))
			else:
				out[dest] = BROOM
				dest += 1
		elif dest > 0 and int(out[dest - 1]) == c and c < MAX_TIER and merged != dest - 1:
			out[dest - 1] = c + 1
			merged = dest - 1
			gain += 1 << (c + 1)
		elif dest > 0 and int(out[dest - 1]) >= 4 and c >= 4 and int(out[dest - 1]) != c and dest < i:
			out[dest - 1] = DEBRIS
			out[dest] = DEBRIS
			dest += 1
			kessler += 1
		else:
			out[dest] = c
			dest += 1
	return {"vals": out, "gain": gain, "kessler": kessler, "broom_rings": broom_rings}
