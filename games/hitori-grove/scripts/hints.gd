extends RefCounted
## Pure hint logic for Hitori Grove (contract in hint_log.gd).
## Mistakes first: a shaded square the solution keeps white, or a keep note on a
## square the solution shades. Otherwise the next shade to place: a repeated number
## whose other copies are already white (kept, or touching a shade), since two
## white copies in one row or column are not allowed; else the row or column with
## the most repeats still undecided.

const SHADE: int = 1
const KEEP: int = 2


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = int(level["size"])
    var answer := {}
    for index in solution:
        answer[int(index)] = true
    for i in range(entries.size()):
        var value := int(entries[i])
        if value == SHADE and not answer.has(i):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": str(TranslationServer.translate("This square should stay white. Tap it to change it."))}
        if value == KEEP and answer.has(i):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": str(TranslationServer.translate("This square should be shaded. Tap it to change it."))}
    var missing: Array = []
    for index in solution:
        if int(entries[int(index)]) != SHADE:
            missing.append(int(index))
    if missing.is_empty():
        return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every shaded square is in place."))}
    for i in missing:
        var twins: Array = _twins(level, n, int(i))
        var forced := not twins.is_empty()
        for j in twins:
            if not _forced_white(entries, n, int(j)):
                forced = false
                break
        if forced:
            var line := _twin_line(n, int(i), twins)
            return _reveal(n, int(i), line, str(TranslationServer.translate("Look at %s: a repeated %d here must be shaded, because its other copies are already white. Tap Hint again to see the square.")) % [_line_name(line, n), int(level["numbers"][int(i)])])
    var best_line := -1
    var best_repeats := -1
    for line in range(2 * n):
        var cells := _line_cells(line, n)
        var has_missing := false
        var repeats := 0
        for k in cells:
            if missing.has(k):
                has_missing = true
            if int(entries[k]) != SHADE and not _forced_white(entries, n, k) and _has_twin_in(level, cells, k):
                repeats += 1
        if has_missing and repeats > best_repeats:
            best_repeats = repeats
            best_line = line
    var target := -1
    var count := 0
    for k in _line_cells(best_line, n):
        if missing.has(k):
            count += 1
            if target < 0:
                target = k
    var text := ""
    if count == 1:
        text = str(TranslationServer.translate("Look at %s: one square still to shade. Tap Hint again to see one.")) % _line_name(best_line, n)
    else:
        text = str(TranslationServer.translate("Look at %s: %d squares still to shade. Tap Hint again to see one.")) % [_line_name(best_line, n), count]
    return _reveal(n, target, best_line, text)


@warning_ignore("integer_division")
static func _reveal(n: int, cell: int, line: int, text: String) -> Dictionary:
    return {"kind": "reveal", "cells": [cell], "value": SHADE, "area": _line_cells(line, n),
        "text": text,
        "reveal_text": str(TranslationServer.translate("Row %d, column %d is shaded.")) % [cell / n + 1, cell % n + 1]}


## A white square stays white: it is kept, or it touches a shaded square.
static func _forced_white(entries: Array, n: int, i: int) -> bool:
    if int(entries[i]) == KEEP:
        return true
    for neighbor in _neighbors(i, n):
        if int(entries[neighbor]) == SHADE:
            return true
    return false


## Squares sharing a row or column with the same number as square i.
@warning_ignore("integer_division")
static func _twins(level: Dictionary, n: int, i: int) -> Array:
    var out: Array = []
    var value := int(level["numbers"][i])
    for j in range(n * n):
        if j != i and int(level["numbers"][j]) == value and (j / n == i / n or j % n == i % n):
            out.append(j)
    return out


static func _has_twin_in(level: Dictionary, cells: Array, k: int) -> bool:
    var value := int(level["numbers"][k])
    for j in cells:
        if int(j) != k and int(level["numbers"][int(j)]) == value:
            return true
    return false


## Line id: 0..n-1 are rows, n..2n-1 are columns. Prefers the row when a twin shares it.
@warning_ignore("integer_division")
static func _twin_line(n: int, i: int, twins: Array) -> int:
    for j in twins:
        if int(j) / n == i / n:
            return i / n
    return n + i % n


static func _line_cells(line: int, n: int) -> Array:
    var out: Array = []
    for k in range(n):
        out.append((line * n + k) if line < n else (k * n + (line - n)))
    return out


static func _line_name(line: int, n: int) -> String:
    return str(TranslationServer.translate("row %d")) % (line + 1) if line < n else str(TranslationServer.translate("column %d")) % (line - n + 1)


@warning_ignore("integer_division")
static func _neighbors(index: int, n: int) -> Array:
    var row: int = index / n
    var col: int = index % n
    var out: Array = []
    for vector in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
        var rr: int = row + int(vector[0])
        var cc: int = col + int(vector[1])
        if rr >= 0 and rr < n and cc >= 0 and cc < n:
            out.append(rr * n + cc)
    return out
