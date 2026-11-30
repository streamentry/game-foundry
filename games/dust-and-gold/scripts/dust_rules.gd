extends RefCounted
## Dust & Gold (MM-001) pure board rules. No Node, scene, input or clock access.
## Board: {"seed", "w", "h", "cells", "turn", "peak", "sweeps", "dust_age", "lock_dust", "kinds"}
## Cell:  {"kind": int, "age": int, "dust": bool}.
##   EMPTY is an open square, VOID is a hole in an irregular garden.
##   A tile keeps its kind when it turns to dust; dust blocks the square for good.
## Every public function returns a new state; the input is never mutated.

const EMPTY: int = 0
const STONE: int = 1
const REED: int = 2
const POOL: int = 3
const VOID: int = 4
const MIN_SIDE: int = 3
const MAX_SIDE: int = 6
const MIN_DUST_AGE: int = 4
const MAX_DUST_AGE: int = 8
const DEFAULT_DUST_AGE: int = 6
const DUST_PENALTY: int = 1
const MIN_TURNS_TO_BANK: int = 2
const LOCKED_SWEEP_DIVISOR: int = 10
const MAX_AGE_STEPS: int = 12
## Failed attempts on the same garden before any hint is shown.
const HINT_AFTER_FAILURES: int = 2
const STAGE_NONE: int = -1
const STAGE_NEW: int = 0
const STAGE_AGING: int = 1
const STAGE_DUST: int = 2
## Palette name and the banked total that unlocks it, in unlock order.
const PALETTE_UNLOCKS: Array = [["Sand", 0], ["Moss", 40], ["Koi", 120], ["Moon", 260]]


static func is_whole(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT:
		return false
	var number: float = value
	return is_finite(number) and floorf(number) == number


static func is_tile_kind(kind: int) -> bool:
	return kind >= STONE and kind <= POOL


static func prime_age(state: Dictionary) -> int:
	## Tiles past this age lose half their points. Half of the dust age.
	return int(state["dust_age"]) >> 1


static func kind_allowed(state: Dictionary, kind: int) -> bool:
	for allowed in state["kinds"]:
		if int(allowed) == kind:
			return true
	return false


static func dust_count(state: Dictionary) -> int:
	var count: int = 0
	for cell in state["cells"]:
		if bool(cell["dust"]):
			count += 1
	return count


static func tile_count(state: Dictionary) -> int:
	var count: int = 0
	for cell in state["cells"]:
		if is_tile_kind(int(cell["kind"])):
			count += 1
	return count


static func open_count(state: Dictionary) -> int:
	## Open squares a tile can still be placed on.
	var count: int = 0
	for cell in state["cells"]:
		if int(cell["kind"]) == EMPTY and not bool(cell["dust"]):
			count += 1
	return count


static func is_locked(state: Dictionary) -> bool:
	return dust_count(state) >= int(state["lock_dust"])


static func tile_points(cell: Dictionary, prime: int) -> int:
	var base: int = 2
	if int(cell["kind"]) == REED:
		base = 3
	elif int(cell["kind"]) == POOL:
		base = 4
	if int(cell["age"]) > prime:
		return base >> 1
	return base


## Symmetric bonus for two living orthogonal neighbours.
static func pair_bonus(a: int, b: int) -> int:
	if a == b:
		return 1
	var low: int = mini(a, b)
	var high: int = maxi(a, b)
	if low == STONE and high == REED:
		return 2
	if low == STONE and high == POOL:
		return 1
	return 3


static func _living(cell: Dictionary) -> bool:
	return is_tile_kind(int(cell["kind"])) and not bool(cell["dust"])


static func _pair_total(cells: Array, first: int, second: int) -> int:
	var a: Dictionary = cells[first]
	var b: Dictionary = cells[second]
	if not _living(a) or not _living(b):
		return 0
	return pair_bonus(int(a["kind"]), int(b["kind"]))


## Beauty: living tile points (halved once past prime), bonuses for
## neighbouring living tiles, minus a penalty per dust square. Never negative.
static func beauty(state: Dictionary) -> int:
	var cells: Array = state["cells"]
	var width: int = int(state["w"])
	var height: int = int(state["h"])
	var prime: int = prime_age(state)
	var total: int = 0
	for index in range(cells.size()):
		var cell: Dictionary = cells[index]
		if bool(cell["dust"]):
			total -= DUST_PENALTY
		elif _living(cell):
			total += tile_points(cell, prime)
			var col: int = index % width
			var row: int = floori(float(index) / float(width))
			if col < width - 1:
				total += _pair_total(cells, index, index + 1)
			if row < height - 1:
				total += _pair_total(cells, index, index + width)
	return maxi(total, 0)


## The garden as it is laid out (shape, ageing speed, lock, tile kinds), without tiles.
static func layout_of(state: Dictionary) -> Dictionary:
	var holes: Array = []
	var cells: Array = state["cells"]
	for index in range(cells.size()):
		if int(cells[index]["kind"]) == VOID:
			holes.append(index)
	var kinds: Array = []
	for kind in state["kinds"]:
		kinds.append(int(kind))
	return {
		"w": int(state["w"]),
		"h": int(state["h"]),
		"holes": holes,
		"dust_age": int(state["dust_age"]),
		"lock_dust": int(state["lock_dust"]),
		"kinds": kinds,
	}


static func default_layout() -> Dictionary:
	return {
		"w": 6,
		"h": 6,
		"holes": [],
		"dust_age": DEFAULT_DUST_AGE,
		"lock_dust": 18,
		"kinds": [STONE, REED, POOL],
	}


static func new_board(seed_value: int) -> Dictionary:
	return board_from_layout(default_layout(), seed_value)


## A clear garden with two starter tiles, placed from the seed.
static func board_from_layout(layout: Dictionary, seed_value: int) -> Dictionary:
	var width: int = int(layout["w"])
	var height: int = int(layout["h"])
	var holes: Array = layout["holes"]
	var kinds: Array = layout["kinds"]
	var cells: Array = []
	var open: Array = []
	for index in range(width * height):
		if holes.has(index):
			cells.append({"kind": VOID, "age": 0, "dust": false})
		else:
			cells.append({"kind": EMPTY, "age": 0, "dust": false})
			open.append(index)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for _starter in range(2):
		var pick: int = rng.randi_range(0, open.size() - 1)
		var index: int = open[pick]
		open.remove_at(pick)
		var kind: int = int(kinds[rng.randi_range(0, kinds.size() - 1)])
		cells[index] = {"kind": kind, "age": 0, "dust": false}
	return {
		"seed": seed_value,
		"w": width,
		"h": height,
		"cells": cells,
		"turn": 0,
		"peak": 0,
		"sweeps": 0,
		"dust_age": int(layout["dust_age"]),
		"lock_dust": int(layout["lock_dust"]),
		"kinds": kinds.duplicate(),
	}


static func place(state: Dictionary, cell: int, kind: int) -> Dictionary:
	if not valid_board(state):
		return _refused(state, "This garden record is damaged.")
	if cell < 0 or cell >= int(state["w"]) * int(state["h"]):
		return _refused(state, "That square is not on the garden.")
	if not is_tile_kind(kind) or not kind_allowed(state, kind):
		return _refused(state, "Choose one of the tiles shown for this garden.")
	if is_locked(state):
		return _refused(state, "The garden is locked. Sweep it to begin again.")
	var target: Dictionary = state["cells"][cell]
	if int(target["kind"]) == VOID:
		return _refused(state, "That square is not on the garden.")
	if bool(target["dust"]):
		return _refused(state, "Dust blocks that square.")
	if int(target["kind"]) != EMPTY:
		return _refused(state, "That square already holds a tile.")
	var after: Dictionary = state.duplicate(true)
	after["cells"][cell] = {"kind": kind, "age": 0, "dust": false}
	return {"ok": true, "reason": "", "banked": 0, "state": _age(after, 1)}


## Explicit ageing step. Placement calls this once per turn; nothing else ages a garden.
static func age_step(state: Dictionary, turns: int) -> Dictionary:
	if not valid_board(state):
		return _refused(state, "This garden record is damaged.")
	if turns < 0 or turns > MAX_AGE_STEPS:
		return _refused(state, "Ageing steps must be between 0 and %d." % MAX_AGE_STEPS)
	return {"ok": true, "reason": "", "banked": 0, "state": _age(state.duplicate(true), turns)}


static func _age(state: Dictionary, turns: int) -> Dictionary:
	var cells: Array = state["cells"]
	var dust_age: int = int(state["dust_age"])
	for _step in range(turns):
		for index in range(cells.size()):
			var cell: Dictionary = cells[index]
			if not _living(cell):
				continue
			cell["age"] = int(cell["age"]) + 1
			if int(cell["age"]) >= dust_age:
				cell["dust"] = true
		state["turn"] = int(state["turn"]) + 1
		state["peak"] = maxi(int(state["peak"]), beauty(state))
	return state


## Value of sweeping right now. At the peak the value equals beauty; after
## decay it falls with the square of the ratio. A locked garden banks a tenth of that.
static func banked_value(state: Dictionary) -> int:
	var now: int = beauty(state)
	var peak: int = maxi(int(state["peak"]), now)
	if peak <= 0 or int(state["turn"]) < MIN_TURNS_TO_BANK:
		return 0
	var value: int = int(floor(float(now * now) / float(peak)))
	if is_locked(state):
		value = int(floor(float(value) / float(LOCKED_SWEEP_DIVISOR)))
	return value


## The sweep clears every tile and all dust. The garden keeps its shape and rules.
## Returns the banked value and a fresh start of the same garden.
static func sweep(state: Dictionary) -> Dictionary:
	if not valid_board(state):
		return _refused(state, "This garden record is damaged.")
	if tile_count(state) == 0:
		return _refused(state, "The garden is already clear.")
	var fresh: Dictionary = board_from_layout(layout_of(state), int(state["seed"]) + 1)
	fresh["sweeps"] = int(state["sweeps"]) + 1
	return {"ok": true, "reason": "", "banked": banked_value(state), "state": fresh}


static func unlocked_palettes(total_banked: int) -> Array:
	var names: Array = []
	if total_banked < 0:
		return names
	for entry in PALETTE_UNLOCKS:
		if total_banked >= int(entry[1]):
			names.append(String(entry[0]))
	return names


## Visual only: how far a square's grey-dust look should be, 0 to 1.
static func fade_target(cell: Dictionary, prime: int) -> float:
	if bool(cell["dust"]):
		return 1.0
	if is_tile_kind(int(cell["kind"])) and int(cell["age"]) > prime:
		return 0.35
	return 0.0


## Which visible ageing stage a square is in. Drives the text cue on the tile.
static func stage_of(cell: Dictionary, prime: int) -> int:
	if bool(cell["dust"]):
		return STAGE_DUST
	if not is_tile_kind(int(cell["kind"])):
		return STAGE_NONE
	if int(cell["age"]) > prime:
		return STAGE_AGING
	return STAGE_NEW


static func fade_towards(current: float, target: float, dt: float, speed: float) -> float:
	if dt <= 0.0 or speed <= 0.0:
		return current
	return lerpf(current, target, clampf(speed * dt, 0.0, 1.0))


## 0 before the hint threshold, 1 for the first (question) hint, 2 for the plainer hint.
static func hint_level(failures: int) -> int:
	if failures < HINT_AFTER_FAILURES:
		return 0
	if failures == HINT_AFTER_FAILURES:
		return 1
	return 2


static func valid_board(state: Variant) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = state
	for key in ["seed", "turn", "peak", "sweeps", "w", "h", "dust_age", "lock_dust"]:
		if not is_whole(data.get(key)):
			return false
	if int(data["turn"]) < 0 or int(data["peak"]) < 0 or int(data["sweeps"]) < 0:
		return false
	var width: int = int(data["w"])
	var height: int = int(data["h"])
	if width < MIN_SIDE or width > MAX_SIDE or height < MIN_SIDE or height > MAX_SIDE:
		return false
	var dust_age: int = int(data["dust_age"])
	if dust_age < MIN_DUST_AGE or dust_age > MAX_DUST_AGE:
		return false
	if not _valid_kinds(data.get("kinds")):
		return false
	if typeof(data.get("cells")) != TYPE_ARRAY:
		return false
	var cells: Array = data["cells"]
	if cells.size() != width * height:
		return false
	var playable: int = 0
	for cell in cells:
		if not _valid_cell(cell, dust_age, data["kinds"]):
			return false
		if int(cell["kind"]) != VOID:
			playable += 1
	var lock: int = int(data["lock_dust"])
	return lock >= 1 and lock <= playable


static func _valid_kinds(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	var kinds: Array = value
	if kinds.is_empty() or kinds.size() > 3:
		return false
	var seen: Array = []
	for kind in kinds:
		if not is_whole(kind) or not is_tile_kind(int(kind)) or seen.has(int(kind)):
			return false
		seen.append(int(kind))
	return true


static func _valid_cell(cell: Variant, dust_age: int, kinds: Array) -> bool:
	if typeof(cell) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = cell
	if not is_whole(data.get("kind")) or not is_whole(data.get("age")):
		return false
	if typeof(data.get("dust")) != TYPE_BOOL:
		return false
	var kind: int = int(data["kind"])
	var age: int = int(data["age"])
	var dust: bool = data["dust"]
	if kind < EMPTY or kind > VOID or age < 0 or age > dust_age:
		return false
	if kind == EMPTY or kind == VOID:
		return age == 0 and not dust
	var allowed: bool = false
	for entry in kinds:
		allowed = allowed or int(entry) == kind
	return allowed and dust == (age >= dust_age)


## Rebuilds a validated board with plain int and bool values (JSON gives floats).
static func canonical(state: Dictionary) -> Dictionary:
	var cells: Array = []
	for cell in state["cells"]:
		cells.append({"kind": int(cell["kind"]), "age": int(cell["age"]), "dust": bool(cell["dust"])})
	var kinds: Array = []
	for kind in state["kinds"]:
		kinds.append(int(kind))
	kinds.sort()
	return {
		"seed": int(state["seed"]),
		"w": int(state["w"]),
		"h": int(state["h"]),
		"cells": cells,
		"turn": int(state["turn"]),
		"peak": int(state["peak"]),
		"sweeps": int(state["sweeps"]),
		"dust_age": int(state["dust_age"]),
		"lock_dust": int(state["lock_dust"]),
		"kinds": kinds,
	}


static func _refused(state: Dictionary, reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "banked": 0, "state": state}
