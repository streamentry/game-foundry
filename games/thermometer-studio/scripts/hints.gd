extends RefCounted
## Pure hint logic for Thermometer Studio (contract in hint_log.gd).
## Order: a thermometer holding more liquid than its answer (mistake); then the
## row or column whose open squares must all fill, or must all stay empty (fewest
## open squares first); then a thermometer whose row and column totals leave only
## one fill level; else the thermometer with the fewest fill levels left.
## Reveals set one thermometer to its answer level. Lines are 0-3 rows, 4-7 columns.

const Rules = preload("res://scripts/rules.gd")


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    for t in range(entries.size()):
        var have: int = int(entries[t])
        if have > int(solution[t]):
            return {"kind": "mistake", "cells": [int(level["tubes"][t][have - 1])],
                "area": _tube_cells(level, t), "tube": t,
                "text": _tr("This thermometer holds more liquid than its answer. Tap its bulb to lower it.")}
    if _solved(entries, solution):
        return {"kind": "none", "cells": [], "area": [],
            "text": _tr("Every thermometer is filled to its answer.")}
    var line_step: Dictionary = _line_step(level, entries, solution)
    if not line_step.is_empty():
        return _line_hint(level, solution, line_step)
    for t in range(entries.size()):
        var forced: Dictionary = _forced_hint(level, entries, solution, t)
        if not forced.is_empty():
            return forced
    return _fallback_hint(level, entries, solution)


static func _solved(entries: Array, solution: Array) -> bool:
    for t in range(entries.size()):
        if int(entries[t]) != int(solution[t]):
            return false
    return true


## Cells of a line: 0-3 are rows, 4-7 are columns.
static func _line_cells(line: int) -> Array:
    var out: Array = []
    for k in range(4):
        out.append(line * 4 + k if line < 4 else k * 4 + (line - 4))
    return out


static func _tr(text: String) -> String:
    return str(TranslationServer.translate(text))


static func _line_name(line: int) -> String:
    return _tr("row %d") % (line + 1) if line < 4 else _tr("column %d") % (line - 3)


static func _target(level: Dictionary, line: int) -> int:
    return int(level["rows"][line]) if line < 4 else int(level["cols"][line - 4])


static func _tube_cells(level: Dictionary, t: int) -> Array:
    return [int(level["tubes"][t][0]), int(level["tubes"][t][1])]


## Lines a thermometer touches, bulb first.
static func _tube_lines(level: Dictionary, t: int) -> Array:
    var lines: Array = []
    for cell in _tube_cells(level, t):
        for line in [int(cell / 4), 4 + cell % 4]:
            if not lines.has(line):
                lines.append(line)
    return lines


## The line with the fewest open squares whose total forces them all to fill
## (open == need) or all to stay empty (need == 0), and that has a thermometer
## which the reveal can change. Empty dictionary when no line applies.
static func _line_step(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var lookup: Dictionary = Rules.cell_map(level)
    var best: Dictionary = {}
    for line in range(8):
        var filled := 0
        var open: Array = []
        for cell in _line_cells(line):
            var info: Array = lookup[cell]
            if int(info[1]) < int(entries[int(info[0])]):
                filled += 1
            else:
                open.append(cell)
        if open.is_empty():
            continue
        var need: int = _target(level, line) - filled
        var fill: bool = need == open.size()
        if not fill and need != 0:
            continue
        if not best.is_empty() and open.size() >= int(best["open"]):
            continue
        var tube := -1
        for cell in open:
            var owner: int = int(lookup[cell][0])
            if fill or int(solution[owner]) != int(entries[owner]):
                tube = owner
                break
        if tube < 0:
            continue
        best = {"line": line, "open": open.size(), "fill": fill, "tube": tube}
    return best


static func _line_hint(level: Dictionary, solution: Array, step: Dictionary) -> Dictionary:
    var line: int = int(step["line"])
    var open: int = int(step["open"])
    var name := _line_name(line)
    var total: int = _target(level, line)
    var text := ""
    if bool(step["fill"]):
        if open == 1:
            text = _tr("Look at %s: its total of %d needs its only open square. Tap Hint again to see it.") % [name, total]
        else:
            text = _tr("Look at %s: its total of %d needs all %d of its open squares. Tap Hint again to see it.") % [name, total, open]
    else:
        text = _tr("Look at %s: its total of %d is already met, so its open squares stay empty. Tap Hint again to see it.") % [name, total]
    var t: int = int(step["tube"])
    return _reveal(level, solution, t, text, _line_cells(line))


## A thermometer whose fill level is forced by its own row and column totals.
static func _forced_hint(level: Dictionary, entries: Array, solution: Array, t: int) -> Dictionary:
    var have: int = int(entries[t])
    var feasible: Array = []
    for v in range(have, 3):
        if _check(level, entries, t, v) < 0:
            feasible.append(v)
    if feasible.size() != 1 or int(feasible[0]) <= have:
        return {}
    var v: int = int(feasible[0])
    var blocker := -1
    for w in range(have, 3):
        if w != v and blocker < 0:
            blocker = _check(level, entries, t, w)
    if blocker < 0:
        return {}
    var text := _tr("Look at %s: together with thermometer %d it leaves only one fill level. Tap Hint again to see it.") % [_line_name(blocker), t + 1]
    return _reveal(level, solution, t, text, _line_cells(blocker))


## Nothing deducible above: point at the thermometer with the fewest fill levels left.
static func _fallback_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var pick := -1
    var pick_count := 1 << 30
    for t in range(entries.size()):
        if int(entries[t]) == int(solution[t]):
            continue
        var count := 0
        for v in range(int(entries[t]), 3):
            if _check(level, entries, t, v) < 0:
                count += 1
        if count < pick_count:
            pick_count = count
            pick = t
    var line: int = int(_tube_lines(level, pick)[0])
    var text := _tr("Look at %s: thermometer %d can still be filled more than one way. Tap Hint again to see it.") % [_line_name(line), pick + 1]
    return _reveal(level, solution, pick, text, _line_cells(line))


static func _reveal(level: Dictionary, solution: Array, t: int, text: String, area: Array) -> Dictionary:
    var value: int = int(solution[t])
    var bulb: int = int(level["tubes"][t][0])
    var reveal_text := ""
    if value == 1:
        reveal_text = _tr("Thermometer %d fills its bulb square, at row %d, column %d.") % [t + 1, bulb / 4 + 1, bulb % 4 + 1]
    else:
        reveal_text = _tr("Thermometer %d fills both squares, starting from the bulb at row %d, column %d.") % [t + 1, bulb / 4 + 1, bulb % 4 + 1]
    return {"kind": "reveal", "cells": [int(level["tubes"][t][value - 1])], "tube": t,
        "value": value, "area": area, "text": text, "reveal_text": reveal_text}


## Checks whether thermometer t at level v keeps the row and column totals it
## touches reachable. Returns -1 when feasible, else the failing line index.
static func _check(level: Dictionary, entries: Array, t: int, v: int) -> int:
    var lookup: Dictionary = Rules.cell_map(level)
    for line in _tube_lines(level, t):
        var base := 0
        var own := 0
        var open_other := 0
        for cell in _line_cells(line):
            var info: Array = lookup[cell]
            var owner: int = int(info[0])
            var pos: int = int(info[1])
            if owner == t:
                if pos < v:
                    own += 1
            elif pos < int(entries[owner]):
                base += 1
            else:
                open_other += 1
        var target: int = _target(level, line)
        if base + own > target or base + own + open_other < target:
            return line
    return -1
