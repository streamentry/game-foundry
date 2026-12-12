extends RefCounted
## Names the first broken rule on a Takuzu Lab board and the squares that break it.
## Pure: no UI nodes. find() returns {} exactly when binary_rules.gd says the board is valid.


## First conflict, checked in this order: triples (rows, then columns), balance (rows, then
## columns), identical complete rows, then identical complete columns.
static func find(board: Array) -> Dictionary:
    var n: int = board.size()
    if n < 2 or n % 2 != 0 or not _well_formed(board, n):
        return {}
    var rows: Array = _lines_of(board, n, true)
    var columns: Array = _lines_of(board, n, false)
    for group in [rows, columns]:
        var triple: Dictionary = _triple_in(group, n)
        if not triple.is_empty():
            return triple
    for group in [rows, columns]:
        var balance: Dictionary = _balance_in(group, n)
        if not balance.is_empty():
            return balance
    for group in [rows, columns]:
        var twin: Dictionary = _twin_in(group)
        if not twin.is_empty():
            return twin
    return {}


static func _well_formed(board: Array, n: int) -> bool:
    for row in board:
        if not (row is Array) or (row as Array).size() != n:
            return false
        for value in row:
            if value != -1 and value != 0 and value != 1:
                return false
    return true


## Each line carries its label, its values and the board index of every square it holds.
static func _lines_of(board: Array, n: int, by_row: bool) -> Array:
    var lines: Array = []
    for i in range(n):
        var cells: Array = []
        var values: Array = []
        for j in range(n):
            var r: int = i if by_row else j
            var c: int = j if by_row else i
            cells.append(r * n + c)
            values.append(board[r][c])
        var label: String = (_t("Row %d") % (i + 1)) if by_row else (_t("Column %d") % (i + 1))
        lines.append({"label": label, "values": values, "cells": cells})
    return lines


static func _triple_in(lines: Array, n: int) -> Dictionary:
    for line in lines:
        var values: Array = line["values"]
        var cells: Array = line["cells"]
        for k in range(n - 2):
            var digit: int = values[k]
            if digit != -1 and digit == values[k + 1] and digit == values[k + 2]:
                var text: String = _t("Contradiction: %s has three %s in a row. Undo or change a square.") % [line["label"], _shape_plural(digit)]
                return _result("triple", [cells[k], cells[k + 1], cells[k + 2]], text)
    return {}


@warning_ignore("integer_division")
static func _balance_in(lines: Array, n: int) -> Dictionary:
    var half: int = n / 2
    for line in lines:
        var values: Array = line["values"]
        var cells: Array = line["cells"]
        for digit in [0, 1]:
            if values.count(digit) <= half:
                continue
            var held: Array = []
            for k in range(n):
                if values[k] == digit:
                    held.append(cells[k])
            var text: String = _t("Contradiction: %s has more than %s %s. Undo or change a square.") % [line["label"], _half_word(half), _shape_plural(digit)]
            return _result("balance", held, text)
    return {}


## Two complete lines of the same group that hold identical values.
static func _twin_in(lines: Array) -> Dictionary:
    for a in range(lines.size()):
        var first: Dictionary = lines[a]
        var values_a: Array = first["values"]
        if values_a.has(-1):
            continue
        for b in range(a + 1, lines.size()):
            var second: Dictionary = lines[b]
            var values_b: Array = second["values"]
            if values_b.has(-1) or values_a != values_b:
                continue
            var cells: Array = []
            cells.append_array(first["cells"])
            cells.append_array(second["cells"])
            var text: String = _t("Contradiction: %s and %s are the same. Undo or change a square.") % [first["label"], second["label"]]
            return _result("twin", cells, text)
    return {}


## Tokens are named by shape, as on the board: 0 is a ring, 1 is a disc.
static func _shape_plural(value: int) -> String:
    return _t("rings") if value == 0 else _t("discs")


static func _half_word(half: int) -> String:
    if half == 2:
        return _t("two")
    if half == 3:
        return _t("three")
    return str(half)


static func _result(kind: String, cells: Array, text: String) -> Dictionary:
    var sorted_cells: Array[int] = []
    for cell in cells:
        sorted_cells.append(int(cell))
    sorted_cells.sort()
    return {"kind": kind, "cells": sorted_cells, "text": text}


## Translated through the game's string table; the format string is translated before it is filled.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
