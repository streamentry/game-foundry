extends RefCounted
## Ideas a board uses, computed from its size and clues (DESIGN.md § Level plan).
## A size tag is the board's side. A clue tag is a feature of its numbers. A rule tag
## (no_touch, connected) is set when the solver with that rule switched off finds more
## than one answer, so the board needs the rule to be unique. The solver here is the same
## search as tools/levelgen/kuromasu-windows.py count_solutions(), so the generator and the
## game agree. Pure: no UI, no randomness.

const IDEA_NAMES := {
    "size5": "the 5 by 5 board",  # z4: not ui
    "size6": "the 6 by 6 board",  # z4: not ui
    "size7": "the 7 by 7 board",  # z4: not ui
    "clue2": "a clue of 2 (both neighbours of its cell are forced)",  # z4: not ui
    "big_clue": "a clue of n + 2 or more (a long sight line)",  # z4: not ui
    "corner": "a clue in a corner square",  # z4: not ui
    "full_cross": "a clue that sees its whole row and column (no black needed)",  # z4: not ui
    "no_touch": "black squares may not touch (the solution needs this rule)",  # z4: not ui
    "connected": "white squares must form one region (the solution needs this rule)",  # z4: not ui
    "sparse": "few starting clues (30% or fewer of the cells)",  # z4: not ui
    "dense": "many starting clues (half or more of the cells)",  # z4: not ui
}

## The order the ideas are listed in. Keys are the same as IDEA_NAMES.
const IDEA_ORDER := [
    "size5", "size6", "size7", "clue2", "big_clue", "corner", "full_cross",  # z4: not ui
    "no_touch", "connected", "sparse", "dense",  # z4: not ui
]

const SPARSE_MAX := 0.30
const DENSE_MIN := 0.50
const DIRS := [[1, 0], [-1, 0], [0, 1], [0, -1]]


## Idea tags a level uses, in IDEA_ORDER. level needs "size" and "clues" ([cell, number] pairs).
static func ideas_in(level: Dictionary) -> Array:
    var n: int = int(level.get("size", 4))
    var clue_map: Dictionary = {}
    for entry in level["clues"]:
        clue_map[int(entry[0])] = int(entry[1])
    var tags: Dictionary = {}
    if n == 5:
        tags["size5"] = true
    elif n == 6:
        tags["size6"] = true
    elif n == 7:
        tags["size7"] = true
    var last: int = n - 1
    for p in clue_map:
        var value: int = int(clue_map[p])
        var r: int = p / n
        var c: int = p % n
        if value == 2:
            tags["clue2"] = true
        if value >= n + 2:
            tags["big_clue"] = true
        if (r == 0 or r == last) and (c == 0 or c == last):
            tags["corner"] = true
        if value == 2 * n - 1:
            tags["full_cross"] = true
    if solve(n, clue_map, false, true, 2) != 1:
        tags["no_touch"] = true
    if solve(n, clue_map, true, false, 2) != 1:
        tags["connected"] = true
    var fraction: float = float(clue_map.size()) / float(n * n)
    if fraction <= SPARSE_MAX:
        tags["sparse"] = true
    if fraction >= DENSE_MIN:
        tags["dense"] = true
    var out: Array = []
    for tag in IDEA_ORDER:
        if tags.has(tag):
            out.append(tag)
    return out


## Number of solutions found, stopping at limit. touch=false drops the no-black-neighbour
## rule and connect=false drops the white-connectivity rule (used to tag ideas only).
static func solve(n: int, clue_map: Dictionary, touch: bool, connect: bool, limit: int) -> int:
    var state: Array = []
    for i in range(n * n):
        state.append(0)
    for p in clue_map:
        state[int(p)] = 2
    var found: Array = [0]
    if _all_clues_possible(n, state, clue_map, clue_map.keys()):
        _search(0, n, state, clue_map, touch, connect, limit, found)
    return int(found[0])


## Legal partial placements of a full row-major search (no early stop, no connectivity
## check), the same count as difficulty() in tools/levelgen/kuromasu-windows.py.
static func effort(level: Dictionary) -> int:
    var n: int = int(level.get("size", 4))
    var clue_map: Dictionary = {}
    for entry in level["clues"]:
        clue_map[int(entry[0])] = int(entry[1])
    var state: Array = []
    for i in range(n * n):
        state.append(0)
    for p in clue_map:
        state[int(p)] = 2
    var nodes: Array = [0]
    if _all_clues_possible(n, state, clue_map, clue_map.keys()):
        _count(0, n, state, clue_map, nodes)
    return int(nodes[0])


static func _search(i: int, n: int, state: Array, clue_map: Dictionary, touch: bool,
        connect: bool, limit: int, found: Array) -> void:
    if int(found[0]) >= limit:
        return
    var j: int = i
    while j < n * n and int(state[j]) != 0:
        j += 1
    if j == n * n:
        if not connect or _connected(n, state):
            found[0] = int(found[0]) + 1
        return
    for value in [2, 1]:
        if value == 1 and touch and _has_black_neighbour(n, state, j):
            continue
        state[j] = value
        if _lines_ok(n, state, clue_map, j):
            _search(j + 1, n, state, clue_map, touch, connect, limit, found)
        state[j] = 0
        if int(found[0]) >= limit:
            return


static func _count(i: int, n: int, state: Array, clue_map: Dictionary, nodes: Array) -> void:
    var j: int = i
    while j < n * n and int(state[j]) != 0:
        j += 1
    if j == n * n:
        return
    for value in [2, 1]:
        if value == 1 and _has_black_neighbour(n, state, j):
            continue
        state[j] = value
        if _lines_ok(n, state, clue_map, j):
            nodes[0] = int(nodes[0]) + 1
            _count(j + 1, n, state, clue_map, nodes)
        state[j] = 0


static func _all_clues_possible(n: int, state: Array, clue_map: Dictionary, cells: Array) -> bool:
    for q in cells:
        if not _clue_possible(n, state, clue_map, int(q)):
            return false
    return true


## Every clue sharing cell j's row or column can still reach its count.
static func _lines_ok(n: int, state: Array, clue_map: Dictionary, j: int) -> bool:
    for q in clue_map:
        var cell: int = int(q)
        if cell / n == j / n or cell % n == j % n:
            if not _clue_possible(n, state, clue_map, cell):
                return false
    return true


static func _clue_possible(n: int, state: Array, clue_map: Dictionary, p: int) -> bool:
    var low: int = 1
    var high: int = 1
    for d in DIRS:
        var bounds: Vector2i = _line_bounds(n, state, p, int(d[0]), int(d[1]))
        low += bounds.x
        high += bounds.y
    var target: int = int(clue_map[p])
    return low <= target and target <= high


## Lowest and highest white count a sight line from p can still reach (1 is black,
## 2 is white, 0 is open).
static func _line_bounds(n: int, state: Array, p: int, dr: int, dc: int) -> Vector2i:
    var r: int = p / n + dr
    var c: int = p % n + dc
    var low: int = 0
    var high: int = 0
    var open_low: bool = true
    while r >= 0 and r < n and c >= 0 and c < n:
        var s: int = int(state[r * n + c])
        if s == 1:
            break
        high += 1
        if s == 2:
            if open_low:
                low += 1
        else:
            open_low = false
        r += dr
        c += dc
    return Vector2i(low, high)


static func _has_black_neighbour(n: int, state: Array, i: int) -> bool:
    var r: int = i / n
    var c: int = i % n
    for d in DIRS:
        var rr: int = r + int(d[0])
        var cc: int = c + int(d[1])
        if rr >= 0 and rr < n and cc >= 0 and cc < n and int(state[rr * n + cc]) == 1:
            return true
    return false


## True when the black squares (state 1) leave one connected region of white squares.
static func _connected(n: int, state: Array) -> bool:
    var total: int = n * n
    var whites: int = 0
    var start: int = -1
    for i in range(total):
        if int(state[i]) != 1:
            whites += 1
            if start == -1:
                start = i
    if start == -1:
        return false
    var seen: Dictionary = {start: true}
    var stack: Array = [start]
    while not stack.is_empty():
        var p: int = stack.pop_back()
        var r: int = p / n
        var c: int = p % n
        for d in DIRS:
            var rr: int = r + int(d[0])
            var cc: int = c + int(d[1])
            if rr < 0 or rr >= n or cc < 0 or cc >= n:
                continue
            var q: int = rr * n + cc
            if int(state[q]) != 1 and not seen.has(q):
                seen[q] = true
                stack.append(q)
    return seen.size() == whites
