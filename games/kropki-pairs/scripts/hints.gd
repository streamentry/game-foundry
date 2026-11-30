extends RefCounted
## Pure hint logic for Kropki Pairs (contract in hint_log.gd).
## Mistakes first: a number that differs from the solution. Otherwise the empty
## square with the fewest numbers still possible (row, column and dots whose
## other square is filled), then that square's answer from the solution.

const Rules = preload("res://scripts/rules.gd")
const SIZE: int = 4


## Translated player text (static code has no tr(); TranslationServer does the same lookup).
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Flat next step for the board. `solution` is Factory.reference_solution().
@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var fixed: Array = Rules.blank(level)
    for i in range(entries.size()):
        if int(fixed[i]) == 0 and int(entries[i]) != 0 and int(entries[i]) != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This number does not belong here. Select it and tap another number.")}
    var best := -1
    var best_options: Array = []
    for i in range(entries.size()):
        if int(fixed[i]) != 0 or int(entries[i]) != 0:
            continue
        var options := _options(level, entries, i)
        if best < 0 or options.size() < best_options.size():
            best = i
            best_options = options
    if best < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place.")}
    var value := int(solution[best])
    var area := [best]
    for partner in _partners(level, best):
        area.append(partner)
    return {"kind": "reveal", "cells": [best], "value": value, "area": area,
        "text": _t("%s Tap Hint again to see it.") % _reason(level, entries, best, best_options),
        "reveal_text": _t("Row %d, column %d is %d.") % [best / SIZE + 1, best % SIZE + 1, value]}


## Numbers 1-4 that the square can still take: not used in its row or column,
## and fitting every dot whose other square already has a number.
static func _options(level: Dictionary, entries: Array, index: int) -> Array:
    var out: Array = []
    for v in range(1, SIZE + 1):
        if _taken(entries, index, v).is_empty() and _dots_allow(level, entries, index, v):
            out.append(v)
    return out


## Squares in the same row or column (other than index) that already hold v.
@warning_ignore("integer_division")
static func _taken(entries: Array, index: int, v: int) -> Array:
    var row: int = index / SIZE
    var col: int = index % SIZE
    var out: Array = []
    for k in range(SIZE):
        var in_row := row * SIZE + k
        var in_col := k * SIZE + col
        if in_row != index and int(entries[in_row]) == v:
            out.append(in_row)
        if in_col != index and int(entries[in_col]) == v:
            out.append(in_col)
    return out


static func _dots_allow(level: Dictionary, entries: Array, index: int, v: int) -> bool:
    for dot in level["dots"]:
        var partner := _partner(dot, index)
        if partner < 0 or int(entries[partner]) == 0:
            continue
        if not _dot_pair_ok(str(dot[2]), v, int(entries[partner])):
            return false
    return true


static func _dot_pair_ok(kind: String, a: int, b: int) -> bool:
    if kind == "W":
        return absi(a - b) == 1
    return maxi(a, b) == 2 * mini(a, b)


## Numbers that a dot allows beside a known neighbour value.
static func _dot_allowed(kind: String, neighbour: int) -> Array:
    var out: Array = []
    for v in range(1, SIZE + 1):
        if _dot_pair_ok(kind, v, neighbour):
            out.append(v)
    return out


static func _partner(dot: Array, index: int) -> int:
    if int(dot[0]) == index:
        return int(dot[1])
    if int(dot[1]) == index:
        return int(dot[0])
    return -1


static func _partners(level: Dictionary, index: int) -> Array:
    var out: Array = []
    for dot in level["dots"]:
        var partner := _partner(dot, index)
        if partner >= 0:
            out.append(partner)
    return out


## Plain-words reason naming the row, column or dot that narrows the square.
@warning_ignore("integer_division")
static func _reason(level: Dictionary, entries: Array, index: int, options: Array) -> String:
    var row: int = index / SIZE
    var col: int = index % SIZE
    var parts: Array = []
    for dot in level["dots"]:
        var partner := _partner(dot, index)
        if partner < 0 or int(entries[partner]) == 0:
            continue
        var colour := _t("hollow") if str(dot[2]) == "W" else _t("solid")
        parts.append(_t("its %s dot with the %d allows only %s") % [
            colour, int(entries[partner]), _join(_dot_allowed(str(dot[2]), int(entries[partner])), _t("or"))])
    var row_values: Array = []
    var col_values: Array = []
    for k in range(SIZE):
        if k != col and int(entries[row * SIZE + k]) != 0:
            row_values.append(int(entries[row * SIZE + k]))
        if k != row and int(entries[k * SIZE + col]) != 0:
            col_values.append(int(entries[k * SIZE + col]))
    if not row_values.is_empty():
        parts.append(_t("row %d already has %s") % [row + 1, _join(row_values, _t("and"))])
    if not col_values.is_empty():
        parts.append(_t("column %d already has %s") % [col + 1, _join(col_values, _t("and"))])
    var where := _t("Look at row %d, column %d") % [row + 1, col + 1]
    if parts.is_empty():
        return (_t("%s: %d number can still go here.") if options.size() == 1 else _t("%s: %d numbers can still go here.")) % [where, options.size()]
    return _t("%s: %s.") % [where, _t(", and ").join(PackedStringArray(parts))]


static func _join(values: Array, word: String) -> String:
    var out := ""
    for i in range(values.size()):
        if i == 0:
            out = str(values[i])
        elif i == values.size() - 1:
            out += " %s %s" % [word, str(values[i])]
        else:
            out += ", %s" % str(values[i])
    return out
