extends RefCounted
## Dust & Gold (MM-001) pure rules. No Node, scene, input or clock access.
## Board: {"seed": int, "cells": Array, "turn": int, "peak": int, "sweeps": int}
## Cell:  {"kind": int, "age": int, "dust": bool}; kind EMPTY means an open square.
## Every public function returns a new state; the input is never mutated.

const SIZE: int = 6
const CELL_COUNT: int = SIZE * SIZE
const EMPTY: int = 0
const STONE: int = 1
const REED: int = 2
const POOL: int = 3
const PRIME_AGE: int = 3
const DUST_AGE: int = 6
const LOCK_DUST: int = 18
const DUST_PENALTY: int = 1
const MIN_TURNS_TO_BANK: int = 4
const LOCKED_SWEEP_DIVISOR: int = 10
const MAX_AGE_STEPS: int = 12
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


static func dust_count(state: Dictionary) -> int:
    var count: int = 0
    for cell in state["cells"]:
        if bool(cell["dust"]):
            count += 1
    return count


static func tile_count(state: Dictionary) -> int:
    var count: int = 0
    for cell in state["cells"]:
        if int(cell["kind"]) != EMPTY:
            count += 1
    return count


static func is_locked(state: Dictionary) -> bool:
    return dust_count(state) >= LOCK_DUST


static func tile_points(cell: Dictionary) -> int:
    var base: int = 2
    if int(cell["kind"]) == REED:
        base = 3
    elif int(cell["kind"]) == POOL:
        base = 4
    if int(cell["age"]) > PRIME_AGE:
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
    return int(cell["kind"]) != EMPTY and not bool(cell["dust"])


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
    var total: int = 0
    for index in range(CELL_COUNT):
        var cell: Dictionary = cells[index]
        if bool(cell["dust"]):
            total -= DUST_PENALTY
        elif _living(cell):
            total += tile_points(cell)
            if index % SIZE < SIZE - 1:
                total += _pair_total(cells, index, index + 1)
            if index + SIZE < CELL_COUNT:
                total += _pair_total(cells, index, index + SIZE)
    return maxi(total, 0)


static func new_board(seed_value: int) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var cells: Array = []
    for _index in range(CELL_COUNT):
        cells.append({"kind": EMPTY, "age": 0, "dust": false})
    var first: int = rng.randi_range(0, CELL_COUNT - 1)
    var second: int = (first + rng.randi_range(1, CELL_COUNT - 1)) % CELL_COUNT
    cells[first] = {"kind": rng.randi_range(STONE, POOL), "age": 0, "dust": false}
    cells[second] = {"kind": rng.randi_range(STONE, POOL), "age": 0, "dust": false}
    return {"seed": seed_value, "cells": cells, "turn": 0, "peak": 0, "sweeps": 0}


static func place(state: Dictionary, cell: int, kind: int) -> Dictionary:
    if not valid_board(state):
        return _refused(state, "This garden record is damaged.")
    if cell < 0 or cell >= CELL_COUNT:
        return _refused(state, "That square is not on the garden.")
    if not is_tile_kind(kind):
        return _refused(state, "Choose Stone, Reed or Pool first.")
    if is_locked(state):
        return _refused(state, "The garden is locked. Sweep it to begin again.")
    var target: Dictionary = state["cells"][cell]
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
    for _step in range(turns):
        for index in range(CELL_COUNT):
            var cell: Dictionary = cells[index]
            if not _living(cell):
                continue
            cell["age"] = int(cell["age"]) + 1
            if int(cell["age"]) >= DUST_AGE:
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


## The sweep clears every tile and all dust. Returns the banked value and a fresh garden.
static func sweep(state: Dictionary) -> Dictionary:
    if not valid_board(state):
        return _refused(state, "This garden record is damaged.")
    if tile_count(state) == 0:
        return _refused(state, "The garden is already clear.")
    var fresh: Dictionary = new_board(int(state["seed"]) + 1)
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
static func fade_target(cell: Dictionary) -> float:
    if bool(cell["dust"]):
        return 1.0
    if int(cell["kind"]) != EMPTY and int(cell["age"]) > PRIME_AGE:
        return 0.35
    return 0.0


static func fade_towards(current: float, target: float, dt: float, speed: float) -> float:
    if dt <= 0.0 or speed <= 0.0:
        return current
    return lerpf(current, target, clampf(speed * dt, 0.0, 1.0))


static func valid_board(state: Variant) -> bool:
    if typeof(state) != TYPE_DICTIONARY:
        return false
    var data: Dictionary = state
    for key in ["seed", "turn", "peak", "sweeps"]:
        if not is_whole(data.get(key)):
            return false
    if int(data["turn"]) < 0 or int(data["peak"]) < 0 or int(data["sweeps"]) < 0:
        return false
    if typeof(data.get("cells")) != TYPE_ARRAY:
        return false
    var cells: Array = data["cells"]
    if cells.size() != CELL_COUNT:
        return false
    for cell in cells:
        if not _valid_cell(cell):
            return false
    return true


static func _valid_cell(cell: Variant) -> bool:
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
    if kind < EMPTY or kind > POOL or age < 0 or age > DUST_AGE:
        return false
    if kind == EMPTY and (age != 0 or dust):
        return false
    return dust == (age >= DUST_AGE)


## Rebuilds a validated board with plain int and bool values (JSON gives floats).
static func canonical(state: Dictionary) -> Dictionary:
    var cells: Array = []
    for cell in state["cells"]:
        cells.append({"kind": int(cell["kind"]), "age": int(cell["age"]), "dust": bool(cell["dust"])})
    return {
        "seed": int(state["seed"]),
        "cells": cells,
        "turn": int(state["turn"]),
        "peak": int(state["peak"]),
        "sweeps": int(state["sweeps"]),
    }


static func _refused(state: Dictionary, reason: String) -> Dictionary:
    return {"ok": false, "reason": reason, "banked": 0, "state": state}
