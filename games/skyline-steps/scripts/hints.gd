extends RefCounted
## Pure hint logic for Skyline Steps (contract in hint_log.gd).
## Mistakes first: a height that differs from the solution. Otherwise the empty
## square with the fewest heights still possible (row and column exclusion, plus
## what each edge clue allows there). Its height is then taken from the solution.

const Rules = preload("res://scripts/rules.gd")
const SIZE: int = 4


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Flat next step for the board. `solution` is Factory.reference_solution().
@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var fixed: Array = Rules.blank(level)
    for i in range(entries.size()):
        if int(fixed[i]) == 0 and int(entries[i]) != 0 and int(entries[i]) != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This height does not belong here. Select it and tap another height.")}
    var best := -1
    var best_options: Array = []
    for i in range(entries.size()):
        if int(fixed[i]) != 0 or int(entries[i]) != 0:
            continue
        var options := candidates(level, entries, i)
        if best < 0 or options.size() < best_options.size():
            best = i
            best_options = options
    if best < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every height is in place.")}
    var explained := _explain(level, entries, best, best_options)
    var value := int(solution[best])
    return {"kind": "reveal", "cells": [best], "value": value, "area": explained["area"],
        "text": "%s %s" % [explained["reason"], _t("Tap Hint again to see it.")],
        "reveal_text": _t("Row %d, column %d is %d.") % [best / SIZE + 1, best % SIZE + 1, value]}


## Heights 1-4 that the square can still take.
static func candidates(level: Dictionary, entries: Array, index: int) -> Array:
    var out: Array = []
    for v in range(1, SIZE + 1):
        if _line_has(entries, index, v) or not _edges_allow(level, index, v):
            continue
        out.append(v)
    return out


## True when another square in the same row or column already holds v.
@warning_ignore("integer_division")
static func _line_has(entries: Array, index: int, v: int) -> bool:
    var row: int = index / SIZE
    var col: int = index % SIZE
    for k in range(SIZE):
        var in_row := row * SIZE + k
        var in_col := k * SIZE + col
        if in_row != index and int(entries[in_row]) == v:
            return true
        if in_col != index and int(entries[in_col]) == v:
            return true
    return false


static func _edges_allow(level: Dictionary, index: int, v: int) -> bool:
    for edge in _edges(level, index):
        if not _clue_allows(int(edge["clue"]), int(edge["distance"]), v):
            return false
    return true


## A clue of 4 means the line rises 1, 2, 3, 4. A clue of 1 means the tallest
## building is first. A clue of c caps the square next to it at 4 - c + 1.
static func _clue_allows(clue: int, distance: int, v: int) -> bool:
    if clue == 0:
        return true
    if clue == SIZE:
        return v == distance + 1
    if clue == 1:
        return v == SIZE if distance == 0 else v < SIZE
    if distance == 0:
        return v <= SIZE + 1 - clue
    return true


## The four edges that see this square: its clue, how many squares lie between
## it and that edge, the line it sits in and that line's cells.
@warning_ignore("integer_division")
static func _edges(level: Dictionary, index: int) -> Array:
    var row: int = index / SIZE
    var col: int = index % SIZE
    var sides: Array = level["side"]
    var column_cells: Array = []
    var row_cells: Array = []
    for k in range(SIZE):
        column_cells.append(k * SIZE + col)
        row_cells.append(row * SIZE + k)
    return [
        {"name": "top", "clue": int(sides[0][col]), "distance": row,
            "line": _t("column %d") % (col + 1), "axis": _t("column"), "cells": column_cells},
        {"name": "bottom", "clue": int(sides[1][col]), "distance": SIZE - 1 - row,
            "line": _t("column %d") % (col + 1), "axis": _t("column"), "cells": column_cells},
        {"name": "left", "clue": int(sides[2][row]), "distance": col,
            "line": _t("row %d") % (row + 1), "axis": _t("row"), "cells": row_cells},
        {"name": "right", "clue": int(sides[3][row]), "distance": SIZE - 1 - col,
            "line": _t("row %d") % (row + 1), "axis": _t("row"), "cells": row_cells},
    ]


## Plain-words reason for the chosen square, plus the cells to highlight.
## An edge clue that narrows the square is named first; otherwise the row and
## column values that rule heights out.
@warning_ignore("integer_division")
static func _explain(level: Dictionary, entries: Array, index: int, options: Array) -> Dictionary:
    var row: int = index / SIZE
    var col: int = index % SIZE
    var where := _t("row %d, column %d") % [row + 1, col + 1]
    for edge in _edges(level, index):
        var sentence := _clue_sentence(edge)
        if not sentence.is_empty():
            return {"reason": sentence, "area": edge["cells"]}
    var parts: Array = []
    var area: Array = [index]
    var row_values: Array = []
    var col_values: Array = []
    for k in range(SIZE):
        if k != col and int(entries[row * SIZE + k]) != 0:
            row_values.append(int(entries[row * SIZE + k]))
        if k != row and int(entries[k * SIZE + col]) != 0:
            col_values.append(int(entries[k * SIZE + col]))
    if not row_values.is_empty():
        parts.append(_t("row %d already has %s") % [row + 1, _join(row_values, _t("and"))])
        _add_all(area, _edges(level, index)[2]["cells"])
    if not col_values.is_empty():
        parts.append(_t("column %d already has %s") % [col + 1, _join(col_values, _t("and"))])
        _add_all(area, _edges(level, index)[0]["cells"])
    if parts.is_empty():
        return {"reason": _t("Look at %s: all %d heights still fit, so start here.") % [where, SIZE],
            "area": [index]}
    var joined: String = str(parts[0])
    if parts.size() == 2:
        joined = _t("%s, and %s") % [parts[0], parts[1]]
    return {"reason": _t("Look at %s: %s, so only %s can go here.") % [
            where, joined, _join(options, _t("or"))],
        "area": area}


## One sentence about an edge clue that narrows the square, or "" if none does.
static func _clue_sentence(edge: Dictionary) -> String:
    var clue := int(edge["clue"])
    var distance := int(edge["distance"])
    var word := str(edge["axis"])
    var clue_at := _t("the %d on the %s of %s") % [clue, _t(str(edge["name"])), edge["line"]]
    if clue == SIZE:
        return _t("Look at %s: the %s must rise 1, 2, 3, 4.") % [clue_at, word]
    if clue == 1:
        if distance == 0:
            return _t("Look at %s: the tallest building must stand first, so this one is %d.") % [clue_at, SIZE]
        return _t("Look at %s: the tallest building must stand first, so %d cannot go here.") % [clue_at, SIZE]
    if clue > 1 and distance == 0:
        return _t("Look at %s: the first square can hold at most %d.") % [clue_at, SIZE + 1 - clue]
    return ""


## Appends the ids in `ids` to `target` without repeats.
static func _add_all(target: Array, ids: Array) -> void:
    for id in ids:
        if not target.has(id):
            target.append(id)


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
