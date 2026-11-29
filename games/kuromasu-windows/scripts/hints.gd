extends RefCounted
## Pure hint logic for Kuromasu Windows (contract in hint_log.gd).
## Cell values: 0 open, 1 black, 2 white. Numbered squares are always white.
## Mistakes first: a mark that differs from the solution. Otherwise a clue whose
## sight line is already full (the next square must be black) or whose possible
## squares are all needed (they must be white); then a white square beside a black
## square; last, the clue with the fewest open squares in its row and column.

const Rules = preload("res://scripts/rules.gd")
const BLACK := 1
const WHITE := 2
const UP := 0
const DOWN := 1
const LEFT := 2
const RIGHT := 3
const WHERE := ["above it", "below it", "to its left", "to its right"]

## Translated player text (static code has no tr(); TranslationServer does the same lookup).
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    for i in range(entries.size()):
        if int(entries[i]) != 0 and int(entries[i]) != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This square does not belong here. Tap it to change it.")}
    var open_count := 0
    for value in entries:
        if int(value) == 0:
            open_count += 1
    if open_count == 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place.")}
    var clues: Dictionary = Rules.clue_map(level)
    for p in range(entries.size()):
        if clues.has(p):
            var found := _clue_step(level, entries, p, int(clues[p]))
            if not found.is_empty():
                return found
    var beside := _beside_black_step(level, entries)
    if not beside.is_empty():
        return beside
    return _fallback_step(level, entries, solution, clues)


## One clue, read along its four sight lines (up to a black square or the edge).
## `sure` counts white squares already in view; `reach` counts squares that could
## still be white. When `sure` equals the clue, the open square ending each run
## must be black. When `reach` equals the clue, every open square in view must be white.
static func _clue_step(level: Dictionary, entries: Array, p: int, count: int) -> Dictionary:
    var n: int = int(level["size"])
    var sure := 1
    var reach := 1
    var sight: Array = []
    var blockers: Array = []
    var open_in_sight: Array = []
    for d in range(4):
        var sure_run := true
        var q := _step(n, p, d)
        while q != -1 and int(entries[q]) != BLACK:
            sight.append(q)
            reach += 1
            if int(entries[q]) == WHITE:
                if sure_run:
                    sure += 1
            else:
                if sure_run:
                    blockers.append([q, d])
                sure_run = false
                open_in_sight.append([q, d])
            q = _step(n, q, d)
    var forced: Array = []
    if sure == count:
        for pair in blockers:
            forced.append([int(pair[0]), int(pair[1]), BLACK])
    if reach == count:
        for pair in open_in_sight:
            forced.append([int(pair[0]), int(pair[1]), WHITE])
    if forced.is_empty():
        return {}
    var target: Array = forced[0]
    var cell: int = target[0]
    var value: int = target[2]
    var where: String = _t(WHERE[int(target[1])])
    var row := _row(n, p) + 1
    var column := _column(n, p) + 1
    var text := ""
    if value == BLACK:
        text = _t("Look at the %d in row %d, column %d: it already sees %d white squares, so the next square %s is shaded. Tap Hint again to see it.") % [count, row, column, count, where]
    else:
        text = _t("Look at the %d in row %d, column %d: it can still see only %d squares, so the open square %s must stay white. Tap Hint again to see it.") % [count, row, column, count, where]
    var area: Array = [p]
    area.append_array(sight)
    return {"kind": "reveal", "cells": [cell], "value": value, "area": area,
        "text": text, "reveal_text": _reveal_text(n, cell, value)}


## Two black squares may not share an edge, so an open square beside a black one is white.
static func _beside_black_step(level: Dictionary, entries: Array) -> Dictionary:
    var n: int = int(level["size"])
    for b in range(entries.size()):
        if int(entries[b]) != BLACK:
            continue
        for d in range(4):
            var q := _step(n, b, d)
            if q != -1 and int(entries[q]) == 0:
                var text := _t("Look at the black square in row %d, column %d: the square %s must stay white, because two black squares cannot share an edge. Tap Hint again to see it.") % [_row(n, b) + 1, _column(n, b) + 1, _t(WHERE[d])]
                return {"kind": "reveal", "cells": [q], "value": WHITE, "area": [b, q],
                    "text": text, "reveal_text": _reveal_text(n, q, WHITE)}
    return {}


## No deduction above applies: point at the clue with the fewest open squares in
## its row and column and fill in one of them from the solution.
static func _fallback_step(level: Dictionary, entries: Array, solution: Array, clues: Dictionary) -> Dictionary:
    var n: int = int(level["size"])
    var best := -1
    var best_open := 1 << 30
    for p in range(entries.size()):
        if not clues.has(p):
            continue
        var open_total := _open_in_lines(n, entries, p).size()
        if open_total > 0 and open_total < best_open:
            best_open = open_total
            best = p
    if best == -1:
        for i in range(entries.size()):
            if int(entries[i]) == 0:
                return {"kind": "reveal", "cells": [i], "value": int(solution[i]), "area": [i],
                    "text": _t("Look at row %d, column %d: it is still open. Tap Hint again to see it.") % [_row(n, i) + 1, _column(n, i) + 1],
                    "reveal_text": _reveal_text(n, i, int(solution[i]))}
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place.")}
    var lines := _open_in_lines(n, entries, best)
    var cell: int = lines[0]
    var area: Array = [best]
    area.append_array(lines)
    var text := _t("Look at the %d in row %d, column %d: %d squares in its row and column are still open. Tap Hint again to see one of them.") % [int(clues[best]), _row(n, best) + 1, _column(n, best) + 1, lines.size()]
    if lines.size() == 1:
        text = _t("Look at the %d in row %d, column %d: 1 square in its row and column is still open. Tap Hint again to see it.") % [int(clues[best]), _row(n, best) + 1, _column(n, best) + 1]
    return {"kind": "reveal", "cells": [cell], "value": int(solution[cell]), "area": area,
        "text": text, "reveal_text": _reveal_text(n, cell, int(solution[cell]))}


static func _open_in_lines(n: int, entries: Array, p: int) -> Array:
    var out: Array = []
    var row := _row(n, p)
    var column := _column(n, p)
    for c in range(n):
        var i := row * n + c
        if i != p and int(entries[i]) == 0:
            out.append(i)
    for r in range(n):
        var i := r * n + column
        if i != p and int(entries[i]) == 0:
            out.append(i)
    return out


## The neighbour of `cell` in `direction`, or -1 at the edge.
static func _step(n: int, cell: int, direction: int) -> int:
    if direction == UP:
        return cell - n if cell >= n else -1
    if direction == DOWN:
        return cell + n if cell < n * (n - 1) else -1
    if direction == LEFT:
        return cell - 1 if cell % n > 0 else -1
    return cell + 1 if cell % n < n - 1 else -1


static func _reveal_text(n: int, cell: int, value: int) -> String:
    return _t("Row %d, column %d is %s.") % [_row(n, cell) + 1, _column(n, cell) + 1,
        _t("shaded") if value == BLACK else _t("white")]


@warning_ignore("integer_division")
static func _row(n: int, cell: int) -> int:
    return cell / n


static func _column(n: int, cell: int) -> int:
    return cell % n
