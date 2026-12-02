extends RefCounted
## Fill 1 to size×size exactly once, successive numbers adjacent orthogonally or
## diagonally. Givens are immovable. Boards are 4×4 to 6×6 square. Count
## uniqueness by Hamiltonian DFS with reachability pruning.

const MIN_SIZE: int = 4
const MAX_SIZE: int = 6

static func side(level: Dictionary) -> int:
    return int(level.get("size", 4))

static func cell_count(level: Dictionary) -> int:
    var size: int = side(level)
    return size * size

static func givens(level: Dictionary) -> Dictionary:
    var known: Dictionary = {}
    for clue in level["givens"]:
        known[int(clue[1])] = int(clue[0])
    return known

static func _number_positions(level: Dictionary) -> Dictionary:
    var out: Dictionary = {}
    for clue in level["givens"]:
        out[int(clue[0])] = int(clue[1])
    return out

static func blank(level: Dictionary) -> Array:
    var entries: Array = []
    entries.resize(cell_count(level))
    entries.fill(0)
    for clue in level["givens"]:
        entries[int(clue[1])] = int(clue[0])
    return entries

static func valid_level(level: Dictionary) -> bool:
    var size: int = side(level)
    if size < MIN_SIZE or size > MAX_SIZE or typeof(level.get("givens", null)) != TYPE_ARRAY:
        return false
    var total: int = size * size
    var numbers: Dictionary = {}
    var positions: Dictionary = {}
    for clue in level["givens"]:
        if clue.size() != 2:
            return false
        var number: int = int(clue[0])
        var id: int = int(clue[1])
        if number < 1 or number > total or id < 0 or id >= total or numbers.has(number) or positions.has(id):
            return false
        numbers[number] = true
        positions[id] = true
    return numbers.has(1) and numbers.has(total)

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var total: int = cell_count(level)
    if typeof(raw) != TYPE_ARRAY or raw.size() != total:
        return false
    for value in raw:
        if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
            return false
        var v: float = float(value)
        if not is_finite(v) or floorf(v) != v or v < 0.0 or v > float(total):
            return false
    for id in givens(level):
        if int(raw[id]) != int(givens(level)[id]):
            return false
    return true

static func adjacent(a: int, b: int, size: int = 4) -> bool:
    var total: int = size * size
    return a >= 0 and b >= 0 and a < total and b < total and \
        a != b and absi(int(a / size) - int(b / size)) <= 1 and absi(a % size - b % size) <= 1

static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries):
        return false
    var size: int = side(level)
    var total: int = size * size
    var positions: Array = []
    positions.resize(total + 1)
    positions.fill(-1)
    for i in range(total):
        var n: int = int(entries[i])
        if n < 1 or n > total or positions[n] >= 0:
            return false
        positions[n] = i
    for n in range(1, total):
        if not adjacent(int(positions[n]), int(positions[n + 1]), size):
            return false
    return true

static func status(level: Dictionary, entries: Array) -> String:
    var size: int = side(level)
    var total: int = size * size
    if complete(level, entries):
        return str(TranslationServer.translate("One continuous path from 1 to %d. Complete!")) % total
    var positions: Dictionary = {}
    for i in range(total):
        var n: int = int(entries[i])
        if n <= 0:
            continue
        if positions.has(n):
            return str(TranslationServer.translate("A number is repeated. Use each number once."))
        positions[n] = i
    for n in range(1, total):
        if positions.has(n) and positions.has(n + 1) and not adjacent(positions[n], positions[n + 1], size):
            return str(TranslationServer.translate("%d and %d must touch, including diagonally.")) % [n, n + 1]
    return str(TranslationServer.translate("Connect every number to the next, even around diagonal corners."))

## True when two equal numbers are placed, or two neighbouring numbers do not touch.
static func conflicting(level: Dictionary, entries: Array) -> bool:
    if complete(level, entries):
        return false
    var size: int = side(level)
    var total: int = size * size
    var positions: Dictionary = {}
    for i in range(total):
        var n: int = int(entries[i])
        if n <= 0:
            continue
        if positions.has(n):
            return true
        positions[n] = i
    for n in range(1, total):
        if positions.has(n) and positions.has(n + 1) and not adjacent(positions[n], positions[n + 1], size):
            return true
    return false

## Cell pairs [a, b] for each number n from 1 to N-1 whose number n and n+1 each appear
## exactly once in entries and touch. Ordered by n. A number placed twice links to nothing.
## Pure and deterministic: used for the trail stones drawn between touching numbers.
static func links(level: Dictionary, entries: Array) -> Array:
    var size: int = side(level)
    var total: int = size * size
    var position_of: Array = []
    position_of.resize(total + 2)
    position_of.fill(-1)
    var repeated: Array = []
    repeated.resize(total + 2)
    repeated.fill(false)
    for i in range(mini(entries.size(), total)):
        var n: int = int(entries[i])
        if n < 1 or n > total:
            continue
        if position_of[n] >= 0:
            repeated[n] = true
        else:
            position_of[n] = i
    var out: Array = []
    for n in range(1, total):
        if repeated[n] or repeated[n + 1] or position_of[n] < 0 or position_of[n + 1] < 0:
            continue
        if adjacent(int(position_of[n]), int(position_of[n + 1]), size):
            out.append([int(position_of[n]), int(position_of[n + 1])])
    return out

## Numbers already on the board: {number: true} for every entry above zero, so the
## keypad can show which numbers still need a cell. Pure; ignores the board layout.
static func placed_numbers(entries: Array) -> Dictionary:
    var out: Dictionary = {}
    for value in entries:
        var n: int = int(value)
        if n > 0:
            out[n] = true
    return out

static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var pinned: Dictionary = _number_positions(level)
    var pinned_cells: int = 0
    for number in pinned:
        pinned_cells |= 1 << int(pinned[number])
    var state: Dictionary = {"count": 0}
    _count(side(level), pinned, pinned_cells, 1, -1, 0, state, limit)
    return int(state["count"])

## True when every unused cell can still be reached from the head through unused cells.
static func _can_finish(size: int, head: int, mask: int) -> bool:
    var total: int = size * size
    var free: int = ((1 << total) - 1) & ~mask
    if free == 0:
        return true
    var reached: int = 0
    var frontier: Array = [head]
    while not frontier.is_empty():
        var current: int = int(frontier.pop_back())
        for cell in range(total):
            var bit: int = 1 << cell
            if (free & bit) != 0 and (reached & bit) == 0 and adjacent(current, cell, size):
                reached |= bit
                frontier.append(cell)
    return reached == free

static func _count(size: int, pinned: Dictionary, pinned_cells: int, n: int, last: int,
        mask: int, state: Dictionary, limit: int) -> void:
    var total: int = size * size
    if int(state["count"]) >= limit:
        return
    if n > total:
        state["count"] = int(state["count"]) + 1
        return
    var choices: Array = []
    if pinned.has(n):
        choices = [int(pinned[n])]
    else:
        for cell in range(total):
            if (pinned_cells & (1 << cell)) == 0 and (n == 1 or adjacent(last, cell, size)):
                choices.append(cell)
    var upcoming: int = total + 1
    for fixed in pinned:
        if int(fixed) > n and int(fixed) < upcoming:
            upcoming = int(fixed)
    for cell in choices:
        var p: int = int(cell)
        if (mask & (1 << p)) != 0 or (n > 1 and not adjacent(last, p, size)):
            continue
        if upcoming <= total:
            var goal: int = int(pinned[upcoming])
            var distance: int = maxi(absi(int(p / size) - int(goal / size)),
                absi(p % size - goal % size))
            if distance > upcoming - n:
                continue
        var next_mask: int = mask | (1 << p)
        if not _can_finish(size, p, next_mask):
            continue
        _count(size, pinned, pinned_cells, n + 1, p, next_mask, state, limit)
        if int(state["count"]) >= limit:
            return
