extends RefCounted
## Deduction-only trace for Cage Hearth boards. Candidate sets are narrowed by
## row/column elimination and cage feasibility, then one digit is placed per
## step by a naked single or a hidden single. No guessing, no backtracking.
## Pure logic: no scene access, fully deterministic.

const Rules = preload("res://scripts/rules.gd")


static func trace(level: Dictionary) -> Dictionary:
    var grid: Array = _zeros()
    var cands: Array = []
    for _i in range(16):
        cands.append([1, 2, 3, 4])
    var steps: Array = []
    while true:
        while _eliminate_once(level, grid, cands):
            pass
        if _contradiction(grid, cands):
            break
        var step: Dictionary = _next_placement(grid, cands)
        if step.is_empty():
            break
        var cell: int = int(step["cell"])
        var value: int = int(step["value"])
        grid[cell] = value
        cands[cell] = [value]
        steps.append(step)
    return {"solved": not grid.has(0), "steps": steps, "grid": grid}


static func _zeros() -> Array:
    var a: Array = []
    a.resize(16)
    a.fill(0)
    return a


static func _same_line(a: int, b: int) -> bool:
    return a != b and (int(a / 4) == int(b / 4) or a % 4 == b % 4)


static func _line_cells(index: int, is_column: bool) -> Array:
    var line: Array = []
    for k in range(4):
        line.append(k + index * 4 if not is_column else index + k * 4)
    return line


## Removes row/column placed digits and cage-infeasible digits.
## Returns true when any candidate was removed.
static func _eliminate_once(level: Dictionary, grid: Array, cands: Array) -> bool:
    var changed: bool = false
    for cell in range(16):
        if grid[cell] != 0:
            continue
        var kept: Array = []
        for d in cands[cell]:
            if not _seen_in_line(grid, cell, int(d)):
                kept.append(d)
        if kept.size() != cands[cell].size():
            cands[cell] = kept
            changed = true
    for cage in level["cages"]:
        for c in cage["cells"]:
            var cell: int = int(c)
            if grid[cell] != 0:
                continue
            var kept_cage: Array = []
            for d in cands[cell]:
                if _cage_supports(cage, cands, cell, int(d)):
                    kept_cage.append(d)
            if kept_cage.size() != cands[cell].size():
                cands[cell] = kept_cage
                changed = true
    return changed


static func _seen_in_line(grid: Array, cell: int, digit: int) -> bool:
    for other in range(16):
        if grid[other] == digit and _same_line(other, cell):
            return true
    return false


## True when some assignment of the other cage squares, from their current
## candidates and with the square fixed to digit, has no row/column clash and
## satisfies the cage.
static func _cage_supports(cage: Dictionary, cands: Array, square: int, digit: int) -> bool:
    var cells: Array = []
    for c in cage["cells"]:
        cells.append(int(c))
    var trial: Array = _zeros()
    trial[square] = digit
    var others: Array = []
    for id in cells:
        if id != square:
            others.append(id)
    return _fill_cage(cage, cands, cells, others, 0, trial)


static func _fill_cage(cage: Dictionary, cands: Array, cells: Array, others: Array, k: int, trial: Array) -> bool:
    if k == others.size():
        return Rules.cage_done(cage, trial)
    var id: int = int(others[k])
    for d in cands[id]:
        var value: int = int(d)
        if _clashes(cells, trial, id, value):
            continue
        trial[id] = value
        if _fill_cage(cage, cands, cells, others, k + 1, trial):
            return true
    trial[id] = 0
    return false


static func _clashes(cells: Array, trial: Array, id: int, value: int) -> bool:
    for other in cells:
        var o: int = int(other)
        if o != id and trial[o] == value and _same_line(o, id):
            return true
    return false


## Detects an empty candidate set, or a digit missing from a line with no
## possible square left. Neither happens for a valid board.
static func _contradiction(grid: Array, cands: Array) -> bool:
    for cell in range(16):
        if grid[cell] == 0 and cands[cell].is_empty():
            return true
    for is_column in [false, true]:
        for index in range(4):
            var line: Array = _line_cells(index, is_column)
            for d in range(1, 5):
                if _line_has_digit(grid, line, d):
                    continue
                var spots: int = 0
                for cell in line:
                    if grid[cell] == 0 and cands[cell].has(d):
                        spots += 1
                if spots == 0:
                    return true
    return false


static func _line_has_digit(grid: Array, line: Array, digit: int) -> bool:
    for cell in line:
        if grid[cell] == digit:
            return true
    return false


static func _next_placement(grid: Array, cands: Array) -> Dictionary:
    for cell in range(16):
        if grid[cell] == 0 and cands[cell].size() == 1:
            return {"cell": cell, "value": int(cands[cell][0]), "rule": "single"}
    for is_column in [false, true]:
        for index in range(4):
            var line: Array = _line_cells(index, is_column)
            for d in range(1, 5):
                if _line_has_digit(grid, line, d):
                    continue
                var spots: Array = []
                for cell in line:
                    if grid[cell] == 0 and cands[cell].has(d):
                        spots.append(cell)
                if spots.size() == 1:
                    var rule: String = "hidden column" if is_column else "hidden row"  # z4: not ui (internal rule id)
                    return {"cell": int(spots[0]), "value": d, "rule": rule}
    return {}
