extends RefCounted
## Pure forced-deduction tracer for Kuromasu Windows. Starting from the blank
## board it applies only local rules that hold in every legal completion of the
## current entries, so any square it decides is the one the unique solution
## requires. It never guesses and never reads a stored solution.
## Cell values: 0 unknown, 1 black, 2 white. Numbered squares start white.

const Rules = preload("res://scripts/rules.gd")
const UNKNOWN := 0
const BLACK := 1
const WHITE := 2
const UP := 0
const DOWN := 1
const LEFT := 2
const RIGHT := 3


## Repeats one full pass of the forced rules until a pass decides nothing.
## Returns {"entries": Array, "steps": int, "solved": bool}.
static func trace(level: Dictionary) -> Dictionary:
    var n: int = int(level["size"])
    var clues: Dictionary = Rules.clue_map(level)
    var entries: Array = Rules.blank(level)
    var steps: int = 0
    var progressed: bool = true
    while progressed:
        progressed = false
        for move in _forced_moves(n, entries, clues):
            if _decide(entries, int(move[0]), int(move[1])):
                steps += 1
                progressed = true
    return {"entries": entries, "steps": steps, "solved": Rules.complete(level, entries)}


## Share of the editable squares (blank cells that start unknown) that are decided.
static func decided_fraction(level: Dictionary, entries: Array) -> float:
    var blank: Array = Rules.blank(level)
    var editable: int = 0
    var decided: int = 0
    for i in range(blank.size()):
        if int(blank[i]) != UNKNOWN:
            continue
        editable += 1
        if int(entries[i]) != UNKNOWN:
            decided += 1
    if editable == 0:
        return 1.0
    return float(decided) / float(editable)


## Every move the four rules force on the current state. Each move is valid for
## any solution that agrees with the current entries, so duplicates are harmless.
static func _forced_moves(n: int, entries: Array, clues: Dictionary) -> Array:
    var moves: Array = []
    # Rule 1: an unknown square edge-adjacent to a black square must be white.
    for b in range(entries.size()):
        if int(entries[b]) != BLACK:
            continue
        for d in range(4):
            var q: int = _step(n, b, d)
            if q != -1 and int(entries[q]) == UNKNOWN:
                moves.append([q, WHITE])
    for p in clues:
        moves.append_array(_clue_moves(n, entries, int(p), int(clues[p])))
    return moves


## Rules 2, 3 and 4 for one clue, read along its four sight lines.
## `sure` counts white squares already certainly visible (the clue included).
## `reach` counts squares still possibly visible (walking through white and unknown).
static func _clue_moves(n: int, entries: Array, p: int, count: int) -> Array:
    var moves: Array = []
    var sure: int = 1
    var reach: int = 1
    var sight_open: Array = []
    var first_open: Array = []
    for d in range(4):
        var white_run: bool = true
        var found: int = -1
        var q: int = _step(n, p, d)
        while q != -1 and int(entries[q]) != BLACK:
            reach += 1
            if int(entries[q]) == WHITE:
                if white_run:
                    sure += 1
            else:
                sight_open.append(q)
                if white_run:
                    found = q
                white_run = false
            q = _step(n, q, d)
        first_open.append(found)
    # Rule 2: sight line already full, so the square ending each white run is black.
    if sure == count:
        for u in first_open:
            if int(u) != -1:
                moves.append([int(u), BLACK])
    # Rule 3: every square that could still be seen is needed, so all are white.
    if reach == count:
        for c in sight_open:
            moves.append([int(c), WHITE])
    # Rule 4: whitening the first open square would push the sure count past the clue.
    for d in range(4):
        var u: int = int(first_open[d])
        if u == -1:
            continue
        var extra: int = 0
        var q: int = _step(n, u, d)
        while q != -1 and int(entries[q]) == WHITE:
            extra += 1
            q = _step(n, q, d)
        if sure + 1 + extra > count:
            moves.append([u, BLACK])
    return moves


static func _decide(entries: Array, cell: int, value: int) -> bool:
    if int(entries[cell]) != UNKNOWN:
        return false
    entries[cell] = value
    return true


## The neighbour of `cell` in `direction`, or -1 at the edge.
static func _step(n: int, cell: int, direction: int) -> int:
    if direction == UP:
        return cell - n if cell >= n else -1
    if direction == DOWN:
        return cell + n if cell < n * (n - 1) else -1
    if direction == LEFT:
        return cell - 1 if cell % n > 0 else -1
    return cell + 1 if cell % n < n - 1 else -1
