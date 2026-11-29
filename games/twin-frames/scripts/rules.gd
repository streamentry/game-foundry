extends RefCounted
## Pure rules for Twin Frames. Static functions only; no Node access.
## Every function returns NEW dictionaries and never mutates its input.
##
## State keys:
##   a, b        16 tiers each (row-major, 0 = empty, 1..8 = tier)
##   rng         xorshift32 state, an int in 1..0xFFFFFFFF
##   score       int, grows only by exposes (value of the new tile)
##   moves       int, counts changing swipes (exposes cost no move)
##   next_frame  0 = A, 1 = B; which frame receives the next spawn
##   changed     true if the last action changed the board
##   over        true when no swipe changes a frame and no pair matches
##   history     Array of earlier core snapshots (oldest first) for undo

const SIZE: int = 4
const CELLS: int = 16
const MAX_TIER: int = 8
const START_SPAWNS: int = 4
const RNG_MASK: int = 0xFFFFFFFF
const DEFAULT_RNG: int = 0x6D2B79F5
const DIRECTIONS: Array = ["left", "right", "up", "down"]
const CORE_KEYS: Array = ["a", "b", "rng", "score", "moves", "next_frame", "changed"]


## Starts a game. `options` is reserved for later variants and is ignored.
static func new_game(seed_value: int, _options: Dictionary = {}) -> Dictionary:
    var rng: int = seed_value & RNG_MASK
    if rng == 0:
        rng = DEFAULT_RNG
    var state: Dictionary = {
        "a": _zeros(), "b": _zeros(), "rng": rng, "score": 0, "moves": 0,
        "next_frame": 0, "changed": false, "over": false, "history": [],
    }
    for _i in range(START_SPAWNS):
        state = _spawn(state)
    state["over"] = is_game_over(state)
    return state


## Slides both frames the same way. Returns a new state; no change returns
## an identical state with changed=false and nothing spawns.
static func apply_move(state: Dictionary, direction: String) -> Dictionary:
    if bool(state["over"]) or not DIRECTIONS.has(direction):
        return _unchanged(state)
    var next_a: Array = slide_frame(state["a"], direction)
    var next_b: Array = slide_frame(state["b"], direction)
    if next_a == state["a"] and next_b == state["b"]:
        return _unchanged(state)
    var out: Dictionary = _advance(state)
    out["a"] = next_a
    out["b"] = next_b
    out["moves"] = int(state["moves"]) + 1
    out["changed"] = true
    out = _spawn(out)
    out["over"] = is_game_over(out)
    return out


## Tap on a cell where A and B hold the same tier. Costs no move, spawns nothing.
static func expose(state: Dictionary, cell: int) -> Dictionary:
    if not can_expose(state, cell):
        return _unchanged(state)
    var tier: int = int(state["a"][cell])
    var a_wins: bool = sum_tiers(state["a"]) >= sum_tiers(state["b"])
    var out: Dictionary = _advance(state)
    var strong: Array = out["a"] if a_wins else out["b"]
    var weak: Array = out["b"] if a_wins else out["a"]
    strong[cell] = tier + 1
    weak[cell] = 0
    var neighbour: int = weak_neighbour(weak, cell)
    if neighbour >= 0:
        weak[neighbour] = 0
    out["score"] = int(state["score"]) + value_of(tier + 1)
    out["changed"] = true
    out["over"] = is_game_over(out)
    return out


## Restores the whole previous state, including the RNG. Empty history: no-op.
static func undo(state: Dictionary) -> Dictionary:
    var history: Array = state["history"]
    if history.is_empty():
        return _unchanged(state)
    var previous: Dictionary = history[history.size() - 1]
    var out: Dictionary = _core(previous)
    out["over"] = bool(previous["over"])
    out["history"] = history.slice(0, history.size() - 1)
    return out


static func can_expose(state: Dictionary, cell: int) -> bool:
    if cell < 0 or cell >= CELLS:
        return false
    var tier: int = int(state["a"][cell])
    return tier > 0 and tier < MAX_TIER and tier == int(state["b"][cell])


## Cell indices where an expose is available (same tier, same coordinate).
static func matches(state: Dictionary) -> Array:
    var found: Array = []
    for cell in range(CELLS):
        if can_expose(state, cell):
            found.append(cell)
    return found


static func is_game_over(state: Dictionary) -> bool:
    if not matches(state).is_empty():
        return false
    for direction in DIRECTIONS:
        if slide_frame(state["a"], direction) != state["a"]:
            return false
        if slide_frame(state["b"], direction) != state["b"]:
            return false
    return true


## Pure compaction toward the leading edge. Equal neighbours never merge.
static func slide_frame(cells: Array, direction: String) -> Array:
    var out: Array = _zeros()
    for line in range(SIZE):
        var lane: Array = _lane(line, direction)
        var k: int = 0
        for idx in lane:
            var tier: int = int(cells[idx])
            if tier > 0:
                out[lane[k]] = tier
                k += 1
    return out


## Lowest-tier non-empty orthogonal neighbour; ties resolved N, E, S, W.
## Returns -1 when no neighbour holds a tile.
static func weak_neighbour(cells: Array, cell: int) -> int:
    var row: int = _row(cell)
    var col: int = cell % SIZE
    var candidates: Array = []
    if row > 0:
        candidates.append(cell - SIZE)
    if col < SIZE - 1:
        candidates.append(cell + 1)
    if row < SIZE - 1:
        candidates.append(cell + SIZE)
    if col > 0:
        candidates.append(cell - 1)
    var best: int = -1
    var best_tier: int = MAX_TIER + 1
    for idx in candidates:
        var tier: int = int(cells[idx])
        if tier > 0 and tier < best_tier:
            best = idx
            best_tier = tier
    return best


static func sum_tiers(cells: Array) -> int:
    var total: int = 0
    for tier in cells:
        total += int(tier)
    return total


static func value_of(tier: int) -> int:
    return 1 << tier


## True when the state has the right shape and value ranges. Does not check
## `over`; callers recompute it with is_game_over().
static func valid_state(state: Variant) -> bool:
    if typeof(state) != TYPE_DICTIONARY:
        return false
    var s: Dictionary = state
    for key in ["a", "b"]:
        if not s.has(key) or typeof(s[key]) != TYPE_ARRAY or (s[key] as Array).size() != CELLS:
            return false
        for v in s[key]:
            if typeof(v) != TYPE_INT or int(v) < 0 or int(v) > MAX_TIER:
                return false
    if not _is_int_in(s.get("rng"), 1, RNG_MASK):
        return false
    if not _is_int_in(s.get("score"), 0, 2147483647):
        return false
    if not _is_int_in(s.get("moves"), 0, 2147483647):
        return false
    if not _is_int_in(s.get("next_frame"), 0, 1):
        return false
    return typeof(s.get("changed")) == TYPE_BOOL


## Core fields that are saved to disk (no history, no derived `over`).
static func persistable(state: Dictionary) -> Dictionary:
    return {
        "a": (state["a"] as Array).duplicate(), "b": (state["b"] as Array).duplicate(),
        "rng": int(state["rng"]), "score": int(state["score"]),
        "moves": int(state["moves"]), "next_frame": int(state["next_frame"]),
    }


## Rebuilds a playable state from validated core fields. History starts empty.
static func restore(core: Dictionary) -> Dictionary:
    var state: Dictionary = {
        "a": (core["a"] as Array).duplicate(), "b": (core["b"] as Array).duplicate(),
        "rng": int(core["rng"]), "score": int(core["score"]), "moves": int(core["moves"]),
        "next_frame": int(core["next_frame"]), "changed": false, "over": false, "history": [],
    }
    state["over"] = is_game_over(state)
    return state


# ---- internals -------------------------------------------------------------

static func _spawn(state: Dictionary) -> Dictionary:
    var out: Dictionary = _clone(state)
    var first: int = int(state["next_frame"])
    out["next_frame"] = 1 - first
    var frame: int = first
    var empties: Array = _empty_cells(out, frame)
    if empties.is_empty():
        frame = 1 - first
        empties = _empty_cells(out, frame)
    if empties.is_empty():
        return out
    var pick: Array = _draw(int(out["rng"]), empties.size())
    var cell: int = int(empties[pick[0]])
    var roll: Array = _draw(int(pick[1]), 100)
    out["rng"] = int(roll[1])
    var tier: int = 1 if int(roll[0]) < 90 else 2
    var target: Array = out["a"] if frame == 0 else out["b"]
    target[cell] = tier
    return out


static func _empty_cells(state: Dictionary, frame: int) -> Array:
    var values: Array = state["a"] if frame == 0 else state["b"]
    var found: Array = []
    for cell in range(CELLS):
        if int(values[cell]) == 0:
            found.append(cell)
    return found


static func _draw(rng: int, n: int) -> Array:
    var nxt: int = _xorshift(rng)
    return [nxt % n, nxt]


static func _xorshift(x: int) -> int:
    x = x ^ ((x << 13) & RNG_MASK)
    x = x ^ (x >> 17)
    x = x ^ ((x << 5) & RNG_MASK)
    return x & RNG_MASK


static func _lane(line: int, direction: String) -> Array:
    var lane: Array = []
    for step in range(SIZE):
        match direction:
            "left":
                lane.append(line * SIZE + step)
            "right":
                lane.append(line * SIZE + (SIZE - 1 - step))
            "up":
                lane.append(step * SIZE + line)
            _:
                lane.append((SIZE - 1 - step) * SIZE + line)
    return lane


static func _row(cell: int) -> int:
    return floori(float(cell) / float(SIZE))


static func _zeros() -> Array:
    var out: Array = []
    for _i in range(CELLS):
        out.append(0)
    return out


static func _is_int_in(value: Variant, low: int, high: int) -> bool:
    if typeof(value) != TYPE_INT:
        return false
    return int(value) >= low and int(value) <= high


static func _core(state: Dictionary) -> Dictionary:
    return {
        "a": (state["a"] as Array).duplicate(), "b": (state["b"] as Array).duplicate(),
        "rng": int(state["rng"]), "score": int(state["score"]), "moves": int(state["moves"]),
        "next_frame": int(state["next_frame"]), "changed": bool(state["changed"]),
        "over": bool(state["over"]),
    }


## Copies the core fields and shares the (never mutated) history snapshots.
static func _clone(state: Dictionary) -> Dictionary:
    var out: Dictionary = _core(state)
    out["history"] = (state["history"] as Array).duplicate(false)
    return out


## Clone whose history ends with a snapshot of `state`, ready for a change.
static func _advance(state: Dictionary) -> Dictionary:
    var out: Dictionary = _clone(state)
    (out["history"] as Array).append(_core(state))
    return out


static func _unchanged(state: Dictionary) -> Dictionary:
    var out: Dictionary = _clone(state)
    out["changed"] = false
    return out
