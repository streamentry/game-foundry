extends RefCounted
## Pure rules for Monsoon Arcology (spec section 3.10). No Node access.
## Board: flat Array of 16 cells, index = row * 4 + col, row 0 is the top.
## Cell: null, or {"kind": "plant" | "water", "tier": int}.
## Every public function returns new data; inputs are never mutated.

const Climate = preload("res://scripts/climate.gd")

const VERSION: int = 1
const SIZE: int = 4
const CELLS: int = 16
const MAX_TIER: int = 11
const WIN_TIER: int = 10
const WATER_MERGE_GAIN: int = 4
const HEAT_SAFE_TIER: int = 7
const CRUSH_TIER: int = 3
const SWIPE_DIRECTIONS: Array = ["up", "down", "left", "right"]
const MAX_SCORE: int = 1000000000
const MAX_MOVES: int = 10000000
const RNG_MAX: int = 4294967295


## Starts a run. The same seed always gives the same spawns for the same moves.
static func new_game(seed_value: int, _options: Dictionary = {}) -> Dictionary:
	var grid: Array = []
	for i in range(CELLS):
		grid.append(null)
	var state: Dictionary = {
		"version": VERSION,
		"size": SIZE,
		"grid": grid,
		"rng": _seed_rng(seed_value),
		"moves": 0,
		"score": 0,
		"max_tier": 0,
		"won": false,
		"over": false,
	}
	for _i in range(2):
		var placed: Dictionary = _spawn(state["grid"], int(state["rng"]), Climate.TEMPERATE)
		state["grid"] = placed["grid"]
		state["rng"] = placed["rng"]
	state["max_tier"] = max_plant_tier(state["grid"])
	state["over"] = not has_legal_move(state)
	return state


## Applies one swipe. Returns {"state": new_state, "changed": bool, "events": dict}.
## A move whose first slide changes nothing returns an identical state with
## changed=false, spawns nothing and does not advance the season.
static func apply_move(state: Dictionary, direction: String) -> Dictionary:
	var current: Dictionary = state.duplicate(true)
	var events: Dictionary = _no_events()
	if not SWIPE_DIRECTIONS.has(direction):
		return _result(current, false, events)
	var moves_before: int = int(current["moves"])
	var season: String = Climate.season_at(moves_before)
	var grid: Array = current["grid"]
	var first: Dictionary = slide(grid, direction, season)
	if first["grid"] == grid:
		return _result(current, false, events)
	var work: Array = first["grid"]
	var gained: int = int(first["gained"])
	if season == Climate.MONSOON and direction == "down":
		var crushed: Dictionary = crush_seeds(work)
		work = crushed["grid"]
		events["crushed"] = int(crushed["count"])
		var second: Dictionary = slide(work, direction, season)
		work = second["grid"]
		gained += int(second["gained"])
	if season == Climate.HEATWAVE:
		var wilted: Dictionary = wilt_top_row(work)
		work = wilted["grid"]
		events["wilted"] = int(wilted["count"])
	var spawn_roll: Dictionary = _spawn(work, int(current["rng"]), season)
	work = spawn_roll["grid"]
	current["rng"] = spawn_roll["rng"]
	events["spawned"] = str(spawn_roll["kind"])
	events["spawn_cell"] = int(spawn_roll["cell"])
	current["grid"] = work
	current["moves"] = moves_before + 1
	current["score"] = int(current["score"]) + gained
	events["gained"] = gained
	events["season"] = Climate.season_at(int(current["moves"]))
	events["season_changed"] = events["season"] != season
	var top: int = max_plant_tier(work)
	current["max_tier"] = maxi(int(current["max_tier"]), top)
	if not bool(current["won"]) and top >= WIN_TIER:
		current["won"] = true
		events["won_now"] = true
	current["over"] = not has_legal_move(current)
	return _result(current, true, events)


## Slides and merges every line toward `direction`. Each tile merges at most
## once per move; cells nearest the leading edge are processed first.
static func slide(grid: Array, direction: String, season: String) -> Dictionary:
	var out: Array = grid.duplicate(true)
	var gained: int = 0
	for line in range(SIZE):
		var idx: Array = line_indices(direction, line)
		var placed: Array = []
		var merged_last: bool = false
		for index in idx:
			var tile: Variant = grid[index]
			if tile == null:
				continue
			if not placed.is_empty() and not merged_last:
				var merge: Dictionary = merge_pair(placed[placed.size() - 1], tile, season)
				if not merge.is_empty():
					placed[placed.size() - 1] = merge["tile"]
					gained += int(merge["gain"])
					merged_last = true
					continue
			placed.append((tile as Dictionary).duplicate())
			merged_last = false
		for i in range(SIZE):
			out[idx[i]] = placed[i] if i < placed.size() else null
	return {"grid": out, "gained": gained}


## Cell indices of one line, ordered from the leading edge to the trailing edge.
static func line_indices(direction: String, line: int) -> Array:
	var out: Array = []
	for step in range(SIZE):
		match direction:
			"left":
				out.append(line * SIZE + step)
			"right":
				out.append(line * SIZE + (SIZE - 1 - step))
			"up":
				out.append(step * SIZE + line)
			_:
				out.append((SIZE - 1 - step) * SIZE + line)
	return out


## Returns {"tile": merged_tile, "gain": score} or {} when the pair cannot merge.
static func merge_pair(a: Variant, b: Variant, season: String) -> Dictionary:
	if typeof(a) != TYPE_DICTIONARY or typeof(b) != TYPE_DICTIONARY:
		return {}
	var left: Dictionary = a
	var right: Dictionary = b
	if left["kind"] != right["kind"]:
		return {}
	if left["kind"] == "water":
		return {"tile": {"kind": "water", "tier": 1}, "gain": WATER_MERGE_GAIN}
	var tier: int = int(left["tier"])
	if tier != int(right["tier"]) or tier >= MAX_TIER:
		return {}
	var next_tier: int = tier + 1
	if season == Climate.SOLAR:
		next_tier = mini(tier + 2, MAX_TIER)
	return {"tile": plant(next_tier), "gain": 1 << next_tier}


## Heatwave: plants in row 0 below tier 7 lose one tier unless orthogonally
## touching Water. Tier 1 plants die.
static func wilt_top_row(grid: Array) -> Dictionary:
	var out: Array = grid.duplicate(true)
	var count: int = 0
	for col in range(SIZE):
		if not is_plant(grid[col]):
			continue
		var tier: int = int((grid[col] as Dictionary)["tier"])
		if tier >= HEAT_SAFE_TIER or touches_water(grid, col):
			continue
		count += 1
		out[col] = null if tier <= 1 else plant(tier - 1)
	return {"grid": out, "count": count}


## Monsoon mudslide: every Seed directly below a plant of tier >= 3 is crushed.
## Decisions are made on the input grid, then applied together.
static func crush_seeds(grid: Array) -> Dictionary:
	var out: Array = grid.duplicate(true)
	var count: int = 0
	for index in range(CELLS):
		if index < SIZE or not is_plant(grid[index]):
			continue
		if int((grid[index] as Dictionary)["tier"]) != 1:
			continue
		var above: Variant = grid[index - SIZE]
		if is_plant(above) and int((above as Dictionary)["tier"]) >= CRUSH_TIER:
			out[index] = null
			count += 1
	return {"grid": out, "count": count}


## Cells that the next move in `season` would change, sorted ascending. Heatwave:
## the top-row plants wilt_top_row would affect. Monsoon: the Seeds crush_seeds
## would crush. Every other season has no at-risk cells. Never mutates `grid`.
static func at_risk_cells(grid: Array, season: String) -> Array:
	var out: Array = []
	if season == Climate.HEATWAVE:
		for col in range(SIZE):
			if not is_plant(grid[col]):
				continue
			var tier: int = int((grid[col] as Dictionary)["tier"])
			if tier >= HEAT_SAFE_TIER or touches_water(grid, col):
				continue
			out.append(col)
	elif season == Climate.MONSOON:
		for index in range(SIZE, CELLS):
			if not is_plant(grid[index]) or int((grid[index] as Dictionary)["tier"]) != 1:
				continue
			var above: Variant = grid[index - SIZE]
			if is_plant(above) and int((above as Dictionary)["tier"]) >= CRUSH_TIER:
				out.append(index)
	return out


## True when at least one swipe would change the board.
static func has_legal_move(state: Dictionary) -> bool:
	var grid: Array = state["grid"]
	var season: String = Climate.season_at(int(state["moves"]))
	for direction in SWIPE_DIRECTIONS:
		if slide(grid, direction, season)["grid"] != grid:
			return true
	return false


static func max_plant_tier(grid: Array) -> int:
	var top: int = 0
	for cell in grid:
		if is_plant(cell):
			top = maxi(top, int((cell as Dictionary)["tier"]))
	return top


static func plant(tier: int) -> Dictionary:
	return {"kind": "plant", "tier": tier}


static func is_plant(cell: Variant) -> bool:
	return typeof(cell) == TYPE_DICTIONARY and (cell as Dictionary).get("kind") == "plant"


static func touches_water(grid: Array, index: int) -> bool:
	var row: int = index / SIZE
	var col: int = index % SIZE
	var around: Array = []
	if row > 0:
		around.append(index - SIZE)
	if row < SIZE - 1:
		around.append(index + SIZE)
	if col > 0:
		around.append(index - 1)
	if col < SIZE - 1:
		around.append(index + 1)
	for n in around:
		var cell: Variant = grid[n]
		if typeof(cell) == TYPE_DICTIONARY and (cell as Dictionary).get("kind") == "water":
			return true
	return false


## Xorshift32. Input and output are unsigned 32-bit values stored as ints.
static func xorshift(value: int) -> int:
	var x: int = value & 0xFFFFFFFF
	x = x ^ ((x << 13) & 0xFFFFFFFF)
	x = x ^ (x >> 17)
	x = x ^ ((x << 5) & 0xFFFFFFFF)
	return x


## Validates untrusted data (for example JSON). Returns a clean state or {}.
static func canonical(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	if not _whole(d.get("version"), VERSION, VERSION) or not _whole(d.get("size"), SIZE, SIZE):
		return {}
	if not _whole(d.get("rng"), 1, RNG_MAX) or not _whole(d.get("moves"), 0, MAX_MOVES):
		return {}
	if not _whole(d.get("score"), 0, MAX_SCORE) or not _whole(d.get("max_tier"), 0, MAX_TIER):
		return {}
	if typeof(d.get("won")) != TYPE_BOOL or typeof(d.get("grid")) != TYPE_ARRAY:
		return {}
	var cells: Array = d["grid"]
	if cells.size() != CELLS:
		return {}
	var grid: Array = []
	for cell in cells:
		if not _valid_cell(cell):
			return {}
		grid.append(_clean_cell(cell))
	var top: int = max_plant_tier(grid)
	if int(d["max_tier"]) < top or (top >= WIN_TIER and not bool(d["won"])):
		return {}
	var clean: Dictionary = {
		"version": VERSION,
		"size": SIZE,
		"grid": grid,
		"rng": int(d["rng"]),
		"moves": int(d["moves"]),
		"score": int(d["score"]),
		"max_tier": int(d["max_tier"]),
		"won": bool(d["won"]),
		"over": false,
	}
	clean["over"] = not has_legal_move(clean)
	return clean


static func _result(state: Dictionary, changed: bool, events: Dictionary) -> Dictionary:
	return {"state": state, "changed": changed, "events": events}


static func _no_events() -> Dictionary:
	return {
		"gained": 0,
		"wilted": 0,
		"crushed": 0,
		"spawned": "",
		"spawn_cell": -1,
		"season": Climate.TEMPERATE,
		"season_changed": false,
		"won_now": false,
	}


static func _tile_for_kind(kind: String) -> Dictionary:
	if kind == "water":
		return {"kind": "water", "tier": 1}
	return plant(2 if kind == "sprout" else 1)


## Places one tile in a random empty cell. Two RNG steps: kind roll, then cell.
static func _spawn(grid: Array, rng: int, season: String) -> Dictionary:
	var out: Dictionary = {"grid": grid.duplicate(true), "rng": rng, "cell": -1, "kind": ""}
	var empties: Array = []
	for i in range(CELLS):
		if grid[i] == null:
			empties.append(i)
	if empties.is_empty():
		return out
	var next_rng: int = xorshift(rng)
	var roll: int = next_rng % 100
	next_rng = xorshift(next_rng)
	var cell: int = int(empties[next_rng % empties.size()])
	var kind: String = Climate.spawn_kind(season, roll)
	out["grid"][cell] = _tile_for_kind(kind)
	out["rng"] = next_rng
	out["cell"] = cell
	out["kind"] = kind
	return out


static func _seed_rng(seed_value: int) -> int:
	var x: int = (seed_value ^ 0x9E3779B9) & 0xFFFFFFFF
	if x == 0:
		x = 1
	for _i in range(3):
		x = xorshift(x)
	return x


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)


static func _valid_cell(cell: Variant) -> bool:
	if cell == null:
		return true
	if typeof(cell) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = cell
	if d.get("kind") == "water":
		return _whole(d.get("tier"), 1, 1)
	if d.get("kind") == "plant":
		return _whole(d.get("tier"), 1, MAX_TIER)
	return false


static func _clean_cell(cell: Variant) -> Variant:
	if cell == null:
		return null
	var d: Dictionary = cell
	return {"kind": str(d["kind"]), "tier": int(d["tier"])}
