extends RefCounted
## Pure Stomplands rules. The board is a plain JSON-safe Dictionary. Every public
## move returns a NEW dictionary and never changes its input.
##
## A changing move runs in this order:
##   1. buildings and Rubble slide, Giants are walls (a Skyscraper pair may hatch);
##   2. the player Giant, if it existed before the move, steps one cell;
##   3. each Wild Giant steps toward the highest building (row axis first).
## Then a Wild Giant may arrive, one building spawns, and game over is checked.

const Codes = preload("res://scripts/codes.gd")
const Prng = preload("res://scripts/prng.gd")
const Giants = preload("res://scripts/giants.gd")

const START_BUILDINGS: int = 2


static func new_game(seed_value: int, options: Dictionary = {}) -> Dictionary:
	var st: Dictionary = _empty(seed_value)
	for i in range(int(options.get("buildings", START_BUILDINGS))):
		spawn_building(st)
	return st


## Fixture helper for tests and tools: a board from a cell array and optional giants.
static func custom(cells: Array, giants: Array = [], opts: Dictionary = {}) -> Dictionary:
	var st: Dictionary = _empty(1)
	st["rng"] = int(opts.get("rng", 1))
	st["cells"] = cells.duplicate()
	st["giants"] = giants.duplicate(true)
	st["score"] = int(opts.get("score", 0))
	st["moves"] = int(opts.get("moves", 0))
	st["hatch_move"] = int(opts.get("hatch_move", -1))
	st["wild_defeated"] = int(opts.get("wild_defeated", 0))
	st["wild_due"] = bool(opts.get("wild_due", false))
	st["over"] = is_over(st)
	return st


static func apply_move(state: Dictionary, dir: String) -> Dictionary:
	var st: Dictionary = state.duplicate(true)
	st["changed"] = false
	if bool(st["over"]) or not Codes.DIRS.has(dir):
		return st
	if not _turn(st, dir):
		return st
	st["moves"] = int(st["moves"]) + 1
	st["changed"] = true
	Giants.maybe_spawn_wild(st)
	spawn_building(st)
	st["over"] = is_over(st)
	return st


## Resolves the slide, giant and Wild Giant steps only: no spawns, no move count.
## Exposed for tests that check a single rule in isolation.
static func turn_only(state: Dictionary, dir: String) -> Dictionary:
	var st: Dictionary = state.duplicate(true)
	st["changed"] = false
	if Codes.DIRS.has(dir) and _turn(st, dir):
		st["changed"] = true
	return st


## True when no direction would change the board.
static func is_over(st: Dictionary) -> bool:
	for dir: String in Codes.DIRS:
		if _turn(st.duplicate(true), dir):
			return false
	return true


## Turns left until the next Wild Giant: -1 before the first hatch, 0 when one is waiting.
static func wild_countdown(st: Dictionary) -> int:
	var hatch: int = int(st["hatch_move"])
	if hatch < 0:
		return -1
	if bool(st["wild_due"]):
		return 0
	return Codes.WILD_EVERY - (int(st["moves"]) - hatch) % Codes.WILD_EVERY


## Places one building (Hut 90%, Suburb 10%) on a random empty cell.
static func spawn_building(st: Dictionary) -> bool:
	var cells: Array = st["cells"]
	var owners: Dictionary = Giants.occupancy(st["giants"])
	var free: Array = []
	for i in range(cells.size()):
		if int(cells[i]) == Codes.EMPTY and not owners.has(i):
			free.append(i)
	if free.is_empty():
		return false
	var pick: int = int(free[Prng.below(st, free.size())])
	var roll: int = Prng.below(st, 100)
	cells[pick] = Codes.HUT if roll < Codes.HUT_SPAWN_PERCENT else Codes.SUBURB
	return true


static func _empty(seed_value: int) -> Dictionary:
	var cells: Array = []
	cells.resize(Codes.CELLS)
	cells.fill(Codes.EMPTY)
	return {
		"version": Codes.VERSION,
		"cells": cells,
		"giants": [],
		"score": 0,
		"moves": 0,
		"hatch_move": -1,
		"wild_defeated": 0,
		"wild_due": false,
		"rng": Prng.seed_value(seed_value),
		"over": false,
		"changed": false,
	}


## Mutates the working copy st. Returns true when the board or a giant changed.
static func _turn(st: Dictionary, dir: String) -> bool:
	var before_cells: Array = (st["cells"] as Array).duplicate()
	var before_giants: Array = (st["giants"] as Array).duplicate(true)
	var stepping: bool = Giants.player_index(st) >= 0
	_slide(st, dir)
	if stepping:
		Giants.step_player(st, dir)
	Giants.step_wilds(st)
	return st["cells"] != before_cells or st["giants"] != before_giants


static func _slide(st: Dictionary, dir: String) -> void:
	var ctx: Dictionary = {"walls": Giants.occupancy(st["giants"]), "hatch": -1}
	for line: Array in _lines(dir):
		_slide_line(st, line, ctx)
	if int(ctx["hatch"]) >= 0:
		_hatch(st, int(ctx["hatch"]))


## Cell indices for every row or column, ordered from the leading edge.
static func _lines(dir: String) -> Array:
	var n: int = Codes.SIZE
	var horizontal: bool = dir == "left" or dir == "right"
	var forward: bool = dir == "left" or dir == "up"
	var out: Array = []
	for a in range(n):
		var line: Array = []
		for b in range(n):
			line.append(a * n + b if horizontal else b * n + a)
		if not forward:
			line.reverse()
		out.append(line)
	return out


## Giants split a line into independent segments.
static func _slide_line(st: Dictionary, line: Array, ctx: Dictionary) -> void:
	var seg: Array = []
	var walls: Dictionary = ctx["walls"]
	for pos in line:
		if walls.has(pos):
			_slide_segment(st, seg, ctx)
			seg = []
		else:
			seg.append(pos)
	_slide_segment(st, seg, ctx)


static func _slide_segment(st: Dictionary, seg: Array, ctx: Dictionary) -> void:
	if seg.is_empty():
		return
	var cells: Array = st["cells"]
	var stack: Array = []
	for pos in seg:
		var code: int = int(cells[pos])
		if code != Codes.EMPTY:
			_place(st, seg, stack, code, ctx)
	for i in range(seg.size()):
		cells[seg[i]] = int(stack[i][0]) if i < stack.size() else Codes.EMPTY


## Stack entries are [code, merged]. Each tile merges at most once per move.
static func _place(st: Dictionary, seg: Array, stack: Array, code: int, ctx: Dictionary) -> void:
	if not stack.is_empty() and not bool(stack.back()[1]):
		var top: Array = stack.back()
		var t: int = int(top[0])
		var dest: int = seg[stack.size() - 1]
		if t == code and t >= Codes.HUT and t < Codes.MAX_TIER:
			top[0] = t + 1
			top[1] = true
			st["score"] = int(st["score"]) + Codes.tile_value(t + 1)
			return
		if t == code and t == Codes.MAX_TIER and _hatch_allowed(st, ctx, dest):
			top[0] = Codes.HATCH
			top[1] = true
			ctx["hatch"] = dest
			return
		if t == Codes.RUBBLE and code == Codes.RUBBLE:
			stack.pop_back()
			st["score"] = int(st["score"]) + Codes.RUBBLE_VANISH_SCORE
			return
	stack.append([code, false])


## One player Giant at a time, and the 2x2 must not overlap a Wild Giant.
static func _hatch_allowed(st: Dictionary, ctx: Dictionary, dest: int) -> bool:
	if int(ctx["hatch"]) >= 0 or Giants.player_index(st) >= 0:
		return false
	var anchor: Vector2i = Giants.anchor_for(dest)
	var walls: Dictionary = ctx["walls"]
	for f in Giants.footprint(anchor.x, anchor.y):
		if walls.has(f):
			return false
	return true


## Creates the player Giant at the merge cell's anchor, absorbing its footprint.
## The new Giant stands still for the rest of this move.
static func _hatch(st: Dictionary, dest: int) -> void:
	var cells: Array = st["cells"]
	var anchor: Vector2i = Giants.anchor_for(dest)
	cells[dest] = Codes.EMPTY
	for f in Giants.footprint(anchor.x, anchor.y):
		var code: int = int(cells[f])
		if Codes.is_building(code):
			st["score"] = int(st["score"]) + Codes.tile_value(code)
		cells[f] = Codes.EMPTY
	(st["giants"] as Array).append({
		"r": anchor.x,
		"c": anchor.y,
		"power": Codes.START_POWER,
		"wild": false,
	})
	st["score"] = int(st["score"]) + Codes.HATCH_SCORE
	if int(st["hatch_move"]) < 0:
		st["hatch_move"] = int(st["moves"]) + 1
