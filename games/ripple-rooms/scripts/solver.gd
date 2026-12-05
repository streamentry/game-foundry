extends RefCounted
## Pure Ripple Rooms solver: solution counting, first-solution search and
## human-style deduction (singles and room-only digits). No scene, no randomness.
const Rules = preload("res://scripts/rules.gd")

static func count_solutions(level: Dictionary, cap: int = 2) -> int:
    if not Rules.valid_level(level):
        return 0
    var entries: Array = Rules.blank(level)
    if Rules.conflicts(level, entries):
        return 0
    var found: Array = [0]
    _count(level, entries, found, cap)
    return int(found[0])

static func _count(level: Dictionary, entries: Array, found: Array, cap: int) -> void:
    if int(found[0]) >= cap:
        return
    var pick: Dictionary = _most_constrained(level, entries)
    var cell: int = int(pick["cell"])
    if cell == -2:
        return
    if cell == -1:
        if Rules.complete(level, entries):
            found[0] = int(found[0]) + 1
        return
    for value in pick["options"]:
        _count(level, _with_value(entries, cell, int(value)), found, cap)
        if int(found[0]) >= cap:
            return

static func first_solution(level: Dictionary) -> Array:
    if not Rules.valid_level(level):
        return []
    var entries: Array = Rules.blank(level)
    if Rules.conflicts(level, entries):
        return []
    return _first(level, entries)

static func _first(level: Dictionary, entries: Array) -> Array:
    var pick: Dictionary = _most_constrained(level, entries)
    var cell: int = int(pick["cell"])
    if cell == -2:
        return []
    if cell == -1:
        return entries if Rules.complete(level, entries) else []
    for value in pick["options"]:
        var result: Array = _first(level, _with_value(entries, cell, int(value)))
        if not result.is_empty():
            return result
    return []

static func deduce(level: Dictionary) -> Dictionary:
    var entries: Array = Rules.blank(level)
    var trace: Array = []
    if not Rules.valid_level(level) or Rules.conflicts(level, entries):
        return {"entries": entries, "trace": trace, "complete": false}
    var step: Dictionary = _next_step(level, entries)
    while not step.is_empty():
        entries = _with_value(entries, int(step["cell"]), int(step["value"]))
        trace.append(step)
        step = _next_step(level, entries)
    return {"entries": entries, "trace": trace, "complete": not _has_empty(entries)}

## Single first (lowest cell), then room-only digits (room order, then digit order).
static func _next_step(level: Dictionary, entries: Array) -> Dictionary:
    for p in range(16):
        if int(entries[p]) != 0:
            continue
        var options: Array = _candidates(level, entries, p)
        if options.size() == 1:
            return {"cell": p, "value": int(options[0]), "why": "single"}
    var map: Array = Rules.room_map(level)
    for room in range(level["rooms"].size()):
        var cells: Array = level["rooms"][room].duplicate()
        cells.sort()
        for digit in range(1, cells.size() + 1):
            if _room_has(entries, cells, digit):
                continue
            var spots: Array = []
            for cell in cells:
                if int(entries[int(cell)]) == 0 and _allowed(level, entries, map, int(cell), digit):
                    spots.append(int(cell))
            if spots.size() == 1:
                return {"cell": int(spots[0]), "value": digit, "why": "room"}
    return {}

## Empty cell with the fewest candidates (lowest index on ties).
## Returns cell -1 when the board is full, -2 when some empty cell has no candidate.
static func _most_constrained(level: Dictionary, entries: Array) -> Dictionary:
    var best: Dictionary = {"cell": -1, "options": []}
    for p in range(16):
        if int(entries[p]) != 0:
            continue
        var options: Array = _candidates(level, entries, p)
        if options.is_empty():
            return {"cell": -2, "options": []}
        if int(best["cell"]) < 0 or options.size() < best["options"].size():
            best = {"cell": p, "options": options}
    return best

static func _candidates(level: Dictionary, entries: Array, p: int) -> Array:
    var out: Array = []
    var map: Array = Rules.room_map(level)
    var room_size: int = level["rooms"][int(map[p])].size()
    for value in range(1, room_size + 1):
        if _allowed(level, entries, map, p, value):
            out.append(value)
    return out

static func _allowed(level: Dictionary, entries: Array, map: Array, p: int, value: int) -> bool:
    var region: int = int(map[p])
    var row: int = p / 4
    var col: int = p % 4
    if value < 1 or value > level["rooms"][region].size():
        return false
    for q in range(16):
        if q == p or int(entries[q]) != value:
            continue
        if int(map[q]) == region:
            return false
        if q / 4 == row and absi(q % 4 - col) <= value:
            return false
        if q % 4 == col and absi(q / 4 - row) <= value:
            return false
    return true

static func _room_has(entries: Array, cells: Array, digit: int) -> bool:
    for cell in cells:
        if int(entries[int(cell)]) == digit:
            return true
    return false

static func _has_empty(entries: Array) -> bool:
    for v in entries:
        if int(v) == 0:
            return true
    return false

static func _with_value(entries: Array, cell: int, value: int) -> Array:
    var out: Array = entries.duplicate()
    out[cell] = value
    return out
