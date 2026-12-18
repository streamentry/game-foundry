extends RefCounted
## Pure hint logic for Nonogram Canvas (contract in hint_log.gd).
## Mistakes first: a filled square that should be empty, or a cross on a filled
## square. Otherwise a line solver runs on every row and column: a square is forced
## when every arrangement of that line's clue that agrees with the marks already
## placed gives it the same value. The hint reveals one forced square in the line
## that forces the most new squares. If no line forces anything, it reveals a
## square in the row or column with the fewest open squares.

const FILLED := 1
const CROSS := 2


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = int(level["size"])
    var solved := true
    for i in range(entries.size()):
        var value := int(entries[i])
        if value != int(solution[i]):
            solved = false
        if value == 0 or value == int(solution[i]):
            continue
        if value == FILLED:
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This square should be empty. Tap it to change it."),
                "why": _t("Filling this square gives its row or column more filled squares than its clue allows.")}
        return {"kind": "mistake", "cells": [i], "area": [i],
            "text": _t("This cross sits on a filled square. Tap it to change it."),
            "why": _t("This square is part of the picture: its row and column clues need it filled.")}
    if solved:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place."),
            "why": _t("Every square is in place.")}

    var best_k := -1
    var best_count := 0
    var best_forced: Array = []
    var best_known: Array = []
    var open_k := -1
    var open_count := 1 << 30
    for k in range(2 * n):
        var line := _line(n, k)
        var known: Array = []
        var unknown := 0
        for cell in line:
            known.append(int(entries[cell]))
            if int(entries[cell]) == 0:
                unknown += 1
        var forced := _forced(_clue(level, k), known)
        var count := 0
        for j in range(n):
            if int(forced[j]) != 0 and int(known[j]) == 0:
                count += 1
        if count > best_count:
            best_count = count
            best_k = k
            best_forced = forced
            best_known = known
        if unknown > 0 and unknown < open_count:
            open_count = unknown
            open_k = k

    if best_count > 0:
        var j := _first_forced(best_forced, best_known)
        var value := int(best_forced[j])
        var cell := int(_line(n, best_k)[j])
        var same := 0
        for m in range(n):
            if int(best_forced[m]) == value and int(best_known[m]) == 0:
                same += 1
        var kind_word := _t("filled") if value == FILLED else _t("empty")
        var text: String
        if _has_marks(best_known):
            text = _t("Look at %s: its clue %s in %d squares, with your marks, fixes %d %s %s. Tap Hint again to see one.") % [
                _line_name(n, best_k), _clue_text(_clue(level, best_k)), n, same, kind_word, _plural(same)]
        else:
            text = _t("Look at %s: its clue %s in %d squares fixes %d %s %s. Tap Hint again to see one.") % [
                _line_name(n, best_k), _clue_text(_clue(level, best_k)), n, same, kind_word, _plural(same)]
        var why_template := _t("Every way to fit the clue %s into %s agrees on %d %s %s, so they are certain.")
        if _has_marks(best_known):
            why_template = _t("Every way to fit the clue %s into %s around your marks agrees on %d %s %s, so they are certain.")
        var why := why_template % [
            _clue_text(_clue(level, best_k)), _line_name(n, best_k), same, kind_word, _plural(same)]
        return _reveal(n, cell, value, _line(n, best_k), text, why)

    var line_cells := _line(n, open_k)
    var target := -1
    for c in line_cells:
        if int(entries[c]) == 0:
            target = c
            break
    var fallback := _t("Look at %s: only %d %s still open there. Tap Hint again to see one.") % [
        _line_name(n, open_k), open_count, _plural(open_count)]
    var why_open := _t("No line forces a square yet, so the hint uses %s, the line with the fewest open squares.") % _line_name(n, open_k)
    return _reveal(n, target, int(solution[target]), line_cells, fallback, why_open)


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func _reveal(n: int, cell: int, value: int, area: Array, text: String, why: String) -> Dictionary:
    return {"kind": "reveal", "cells": [cell], "value": value, "area": area, "text": text,
        "reveal_text": _reveal_text(n, cell, value), "why": why}


## One plain sentence for the help sheet's "Why?": the deduction behind a hint.
static func why(hint: Dictionary) -> String:
    return str(hint.get("why", hint.get("text", "")))


@warning_ignore("integer_division")
static func _reveal_text(n: int, cell: int, value: int) -> String:
    var place := _t("Row %d, column %d") % [cell / n + 1, cell % n + 1]
    if value == FILLED:
        return _t("%s is filled.") % place
    return _t("%s is empty, so mark it with a cross.") % place


## For one line: the value each square must take in every arrangement of `clue` that
## agrees with the marks already placed (0 when the square is not forced).
static func _forced(clue: Array, known: Array) -> Array:
    var n := known.size()
    var can_fill: Array = []
    var can_cross: Array = []
    can_fill.resize(n)
    can_cross.resize(n)
    can_fill.fill(false)
    can_cross.fill(false)
    for mask in range(1 << n):
        var pattern: Array = []
        var agrees := true
        for j in range(n):
            var value := FILLED if (mask & (1 << j)) != 0 else CROSS
            if int(known[j]) != 0 and int(known[j]) != value:
                agrees = false
                break
            pattern.append(value)
        if not agrees or _runs(pattern) != clue:
            continue
        for j in range(n):
            if int(pattern[j]) == FILLED:
                can_fill[j] = true
            else:
                can_cross[j] = true
    var out: Array = []
    for j in range(n):
        if can_fill[j] and not can_cross[j]:
            out.append(FILLED)
        elif can_cross[j] and not can_fill[j]:
            out.append(CROSS)
        else:
            out.append(0)
    return out


static func _runs(pattern: Array) -> Array:
    var groups: Array = []
    var run := 0
    for value in pattern:
        if int(value) == FILLED:
            run += 1
        elif run > 0:
            groups.append(run)
            run = 0
    if run > 0:
        groups.append(run)
    return groups


## Cell indices of line k: rows 0..n-1 first, then columns.
@warning_ignore("integer_division")
static func _line(n: int, k: int) -> Array:
    var out: Array = []
    for j in range(n):
        out.append(k * n + j if k < n else j * n + (k - n))
    return out


static func _clue(level: Dictionary, k: int) -> Array:
    var n := int(level["size"])
    return level["rows"][k] if k < n else level["cols"][k - n]


static func _line_name(n: int, k: int) -> String:
    return _t("row %d") % (k + 1) if k < n else _t("column %d") % (k - n + 1)


static func _clue_text(clue: Array) -> String:
    if clue.is_empty():
        return "0"
    var text := ""
    for value in clue:
        text += (" " if not text.is_empty() else "") + str(int(value))
    return text


static func _first_forced(forced: Array, known: Array) -> int:
    for j in range(forced.size()):
        if int(forced[j]) != 0 and int(known[j]) == 0:
            return j
    return -1


static func _has_marks(known: Array) -> bool:
    for value in known:
        if int(value) != 0:
            return true
    return false


static func _plural(count: int) -> String:
    return _t("square") if count == 1 else _t("squares")
