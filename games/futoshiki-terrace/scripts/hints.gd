extends RefCounted
## Pure hint logic for Futoshiki Terrace (contract in hint_log.gd).
## Mistakes first: a number that differs from the solution. Otherwise the next
## human deduction from deduce.gd (only digit, only place in a row or column, or a
## trial that rules out a digit), explained in plain words. A reveal fills that one
## square with its solution digit. If no deduction applies, the empty square with the
## fewest digits that still fit is explained instead.

const Deduce = preload("res://scripts/deduce.gd")
const WORDS: Array[String] = ["no", "one", "two", "three", "four"]


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = int(level["size"])
    for i in range(entries.size()):
        var value: int = int(entries[i])
        if value != 0 and value != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This number does not match the solution. Tap it and choose another.")}
    var step: Dictionary = Deduce.next_step(level, entries)
    if not step.is_empty():
        return _deduction_hint(level, entries, step)
    var best: int = -1
    var best_options: Array = []
    for i in range(entries.size()):
        if int(entries[i]) != 0:
            continue
        var options: Array = _options(level, entries, i)
        if best < 0 or options.size() < best_options.size():
            best = i
            best_options = options
    if best < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every number is in place.")}
    var row: int = best / n + 1
    var column: int = best % n + 1
    var body: String = _t("only %s can go here") % _digit_list(best_options, _t("or"))
    var reasons: Array[String] = _reasons(level, entries, best)
    if not reasons.is_empty():
        body = _t("%s, so %s") % [_join_clauses(reasons), body]
    var text: String = _t("Look at row %d, column %d: %s. Tap Hint again to see it.") % [row, column, body]
    var value: int = int(solution[best])
    return {"kind": "reveal", "cells": [best], "value": value, "area": [best],
        "text": text, "reveal_text": _t("Row %d, column %d is %d.") % [row, column, value]}


## A reveal for one deduction from deduce.gd, worded as the reasoning a player can follow.
@warning_ignore("integer_division")
static func _deduction_hint(level: Dictionary, entries: Array, step: Dictionary) -> Dictionary:
    var n: int = int(level["size"])
    var cell: int = int(step["cell"])
    var digit: int = int(step["value"])
    var row: int = cell / n + 1
    var column: int = cell % n + 1
    var technique: String = str(step["technique"])
    var text: String = ""
    var area: Array = [cell]
    if technique == "only_digit":
        var reasons: Array[String] = _reasons(level, entries, cell)
        if reasons.is_empty():
            text = _t("Look at row %d, column %d: only %d fits here. Tap Hint again to see it.") % [row, column, digit]
        else:
            var body: String = _t("only %d fits here") % digit
            text = _t("Look at row %d, column %d: %s, so %s. Tap Hint again to see it.") % [row, column, _join_clauses(reasons), body]
    elif technique == "only_place_row":
        var line: int = int(step["line"]) + 1
        text = _t("Row %d still needs a %d, and row %d, column %d is the only square in that row where it fits. Tap Hint again to see it.") % [line, digit, row, column]
        area = _line_cells(n, cell, true)
    elif technique == "only_place_column":
        var line_column: int = int(step["line"]) + 1
        text = _t("Column %d still needs a %d, and row %d, column %d is the only square in that column where it fits. Tap Hint again to see it.") % [line_column, digit, row, column]
        area = _line_cells(n, cell, false)
    else:
        text = _t("Look at row %d, column %d. Picture a number here or in a nearby square and follow what it forces: every choice but one leaves a square with no number. Tap Hint again to see it.") % [row, column]
    return {"kind": "reveal", "cells": [cell], "value": digit, "area": area,
        "text": text, "reveal_text": _t("Row %d, column %d is %d.") % [row, column, digit]}


## The cells of the row (or column) that holds `cell`.
@warning_ignore("integer_division")
static func _line_cells(n: int, cell: int, by_row: bool) -> Array:
    var out: Array = []
    for k in range(n):
        out.append(cell / n * n + k if by_row else k * n + cell % n)
    return out


## Plain-language facts about one square that narrow its digits.
@warning_ignore("integer_division")
static func _reasons(level: Dictionary, entries: Array, index: int) -> Array[String]:
    var out: Array[String] = []
    var used: Array = _line_values(entries, index, int(level["size"]))
    if not used.is_empty():
        out.append(_t("its row and column already use %s") % _digit_list(used, _t("and")))
    var smaller: int = 0
    var larger: int = 0
    for relation in level["inequalities"]:
        if int(relation[0]) != index and int(relation[1]) != index:
            continue
        if _is_smaller(relation, index):
            smaller += 1
        else:
            larger += 1
    if smaller > 0:
        var smaller_text: String = _t("it is smaller than %s neighbour") if smaller == 1 else _t("it is smaller than %s neighbours")
        out.append(smaller_text % _t(WORDS[smaller]))
    if larger > 0:
        var larger_text: String = _t("it is larger than %s neighbour") if larger == 1 else _t("it is larger than %s neighbours")
        out.append(larger_text % _t(WORDS[larger]))
    return out


## Digits that can still stand in an empty square: not used in its row or column,
## and consistent with each inequality (filled neighbours exactly, empty ones by bound).
static func _options(level: Dictionary, entries: Array, index: int) -> Array:
    var n: int = int(level["size"])
    var out: Array = []
    for digit in range(1, n + 1):
        if _line_has(entries, index, n, digit) or _breaks_relation(level, entries, index, digit):
            continue
        out.append(digit)
    return out


static func _breaks_relation(level: Dictionary, entries: Array, index: int, digit: int) -> bool:
    var n: int = int(level["size"])
    for relation in level["inequalities"]:
        var a: int = int(relation[0])
        var b: int = int(relation[1])
        if a != index and b != index:
            continue
        var other: int = b if a == index else a
        var smaller: bool = _is_smaller(relation, index)
        var value: int = int(entries[other])
        if value == 0:
            # The neighbour must still fit above or below this digit.
            if smaller and digit >= n:
                return true
            if not smaller and digit <= 1:
                return true
        elif smaller and digit >= value:
            return true
        elif not smaller and digit <= value:
            return true
    return false


## True when `index` must be the smaller number of this inequality.
static func _is_smaller(relation: Array, index: int) -> bool:
    return (int(relation[0]) == index) == (str(relation[2]) == "<")


@warning_ignore("integer_division")
static func _line_has(entries: Array, index: int, n: int, digit: int) -> bool:
    var row: int = index / n
    var column: int = index % n
    for k in range(n):
        if row * n + k != index and int(entries[row * n + k]) == digit:
            return true
        if k * n + column != index and int(entries[k * n + column]) == digit:
            return true
    return false


## Distinct numbers already placed in the square's row and column, ascending.
@warning_ignore("integer_division")
static func _line_values(entries: Array, index: int, n: int) -> Array:
    var row: int = index / n
    var column: int = index % n
    var seen: Dictionary = {}
    for k in range(n):
        var in_row: int = int(entries[row * n + k])
        var in_column: int = int(entries[k * n + column])
        if row * n + k != index and in_row != 0:
            seen[in_row] = true
        if k * n + column != index and in_column != 0:
            seen[in_column] = true
    var out: Array = seen.keys()
    out.sort()
    return out


static func _digit_list(values: Array, joiner: String) -> String:
    var text: String = ""
    for k in range(values.size()):
        if k == 0:
            text = str(values[k])
        elif k == values.size() - 1:
            text = _t("%s %s %s") % [text, joiner, str(values[k])]
        else:
            text = _t("%s, %s") % [text, str(values[k])]
    return text


static func _join_clauses(clauses: Array[String]) -> String:
    var text: String = ""
    for k in range(clauses.size()):
        if k == 0:
            text = clauses[k]
        else:
            text = _t("%s, and %s") % [text, clauses[k]]
    return text


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
