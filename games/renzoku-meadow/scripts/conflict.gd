extends RefCounted
## Names the first rule conflict among the filled cells, so the status line can say exactly
## what is wrong. Zeros are empty and never conflict. Check order: rows, columns, then edges
## in Rules.edges() order. A repeated value is the lowest value that appears twice in the group.

const Rules = preload("res://scripts/rules.gd")


## {} when no filled cells conflict; otherwise {"kind", "cells", "text"}.
static func first(level: Dictionary, entries: Array) -> Dictionary:
    for row in range(4):
        var group: Array = [row * 4, row * 4 + 1, row * 4 + 2, row * 4 + 3]
        var repeat: Dictionary = _first_repeat(group, entries)
        if not repeat.is_empty():
            return {
                "kind": "row_repeat",
                "cells": repeat["cells"],
                "text": _t("Row %d has two %ds.") % [row + 1, int(repeat["value"])],
            }
    for col in range(4):
        var group: Array = [col, col + 4, col + 8, col + 12]
        var repeat: Dictionary = _first_repeat(group, entries)
        if not repeat.is_empty():
            return {
                "kind": "column_repeat",
                "cells": repeat["cells"],
                "text": _t("Column %d has two %ds.") % [col + 1, int(repeat["value"])],
            }
    for pair in Rules.edges():
        var a: int = int(pair[0])
        var b: int = int(pair[1])
        var va: int = int(entries[a])
        var vb: int = int(entries[b])
        if va == 0 or vb == 0:
            continue
        var consecutive: bool = absi(va - vb) == 1
        var marked: bool = Rules.marked(level, a, b)
        if marked == consecutive:
            continue
        var cells: Array[int] = [a, b]
        var horizontal: bool = b == a + 1
        var text: String = _edge_text(horizontal, a, b, va, vb, marked)
        var kind: String = "needs_one" if marked else "no_bar"
        return {"kind": kind, "cells": cells, "text": text}
    return {}


## The lowest value held by two or more cells of the group, with the first two such cells in index order.
static func _first_repeat(group: Array, entries: Array) -> Dictionary:
    for value in range(1, 5):
        var holders: Array[int] = []
        for index in group:
            if int(entries[index]) == value:
                holders.append(int(index))
        if holders.size() >= 2:
            return {"value": value, "cells": [holders[0], holders[1]]}
    return {}


static func _edge_text(horizontal: bool, a: int, b: int, va: int, vb: int, marked: bool) -> String:
    if horizontal:
        var row: int = a / 4 + 1
        var c1: int = a % 4 + 1
        var c2: int = b % 4 + 1
        if marked:
            return _t("Row %d, columns %d and %d have a bar, so they must differ by one. %d and %d do not.") % [row, c1, c2, va, vb]
        return _t("Row %d, columns %d and %d have no bar, so they must not differ by one. %d and %d do.") % [row, c1, c2, va, vb]
    var col: int = a % 4 + 1
    var r1: int = a / 4 + 1
    var r2: int = b / 4 + 1
    if marked:
        return _t("Column %d, rows %d and %d have a bar, so they must differ by one. %d and %d do not.") % [col, r1, r2, va, vb]
    return _t("Column %d, rows %d and %d have no bar, so they must not differ by one. %d and %d do.") % [col, r1, r2, va, vb]


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
