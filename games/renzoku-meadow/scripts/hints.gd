extends RefCounted
## Pure hint logic for Renzoku Meadow (contract in hint_log.gd).
## A wrong digit first (one that differs from the solution). Otherwise the empty
## square with the fewest digits that still fit: no repeat in its row or column,
## and the dot / no-dot rule holds against the neighbours already filled.
## The reveal is that square's solution digit.

const Rules = preload("res://scripts/rules.gd")


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    for i in range(entries.size()):
        var value := int(entries[i])
        if value != 0 and value != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This number does not fit the solution here. Tap it to change it.")}
    var best := -1
    var best_fits: Array = []
    for i in range(entries.size()):
        if int(entries[i]) != 0:
            continue
        var fits := _fits(level, entries, i)
        if best < 0 or fits.size() < best_fits.size():
            best = i
            best_fits = fits
    if best < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every number is in place.")}
    var row := _row(best) + 1
    var column := _column(best) + 1
    var area := _row_and_column(best)
    var count := _t("only one digit") if best_fits.size() == 1 else _t("%d digits") % best_fits.size()
    return {"kind": "reveal", "cells": [best], "value": int(solution[best]), "area": area,
        "text": _t("Look at row %d, column %d: %s can still go here. Tap Hint again to see it.") % [row, column, count],
        "reveal_text": _t("Row %d, column %d is %d.") % [row, column, int(solution[best])]}


## Digits 1-4 that could still go in square i without breaking a rule.
static func _fits(level: Dictionary, entries: Array, i: int) -> Array:
    var out: Array = []
    for value in range(1, 5):
        if _repeats(entries, i, value) or _breaks_edge(level, entries, i, value):
            continue
        out.append(value)
    return out


static func _repeats(entries: Array, i: int, value: int) -> bool:
    for j in range(entries.size()):
        if j != i and int(entries[j]) == value and (_row(j) == _row(i) or _column(j) == _column(i)):
            return true
    return false


static func _breaks_edge(level: Dictionary, entries: Array, i: int, value: int) -> bool:
    for j in _neighbours(i):
        var other := int(entries[j])
        if other == 0:
            continue
        var consecutive := absi(value - other) == 1
        var marked := Rules.marked(level, mini(i, j), maxi(i, j))
        if consecutive != marked:
            return true
    return false


static func _neighbours(i: int) -> Array:
    var out: Array = []
    if _column(i) > 0:
        out.append(i - 1)
    if _column(i) < 3:
        out.append(i + 1)
    if _row(i) > 0:
        out.append(i - 4)
    if _row(i) < 3:
        out.append(i + 4)
    return out


## Every square in the same row or column as i (i included), in board order.
static func _row_and_column(i: int) -> Array:
    var out: Array = []
    for j in range(16):
        if _row(j) == _row(i) or _column(j) == _column(i):
            out.append(j)
    return out


## Zero-based row and column of square i (board index = row * 4 + column).
@warning_ignore("integer_division")
static func _row(i: int) -> int:
    return i / 4


static func _column(i: int) -> int:
    return i % 4


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
