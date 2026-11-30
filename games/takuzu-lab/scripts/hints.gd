extends RefCounted
## Pure hint logic for Takuzu Lab (contract in hint_log.gd).
## Mistakes first: a token that differs from the solution. Otherwise the step a person
## can deduce next: a square forced by "no three in a row" (between or beside two equal
## digits), then a square whose row or column already has its half of 0s or 1s, else the
## first empty square of the line with the fewest empty squares.

const EMPTY := -1
const WORDS: Array = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight"]


static func next_hint(board: Array, solution: Array) -> Dictionary:
    var n: int = board.size()
    for cell in range(n * n):
        var value: int = _at(board, cell)
        if value != EMPTY and value != _at(solution, cell):
            return {"kind": "mistake", "cells": [cell], "area": [cell],
                "text": _t("This token does not match the solution. Tap it to change it.")}
    var empty_total := 0
    for cell in range(n * n):
        if _at(board, cell) == EMPTY:
            empty_total += 1
    if empty_total == 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place.")}
    var step := _pattern_step(board)
    if step.is_empty():
        step = _half_step(board)
    if step.is_empty():
        step = _fewest_step(board, solution)
    return step


static func _pattern_step(board: Array) -> Dictionary:
    var n: int = board.size()
    for line in _lines(n):
        var cells: Array = line["cells"]
        var values: Array = []
        for cell in cells:
            values.append(_at(board, cell))
        for k in range(n):
            if values[k] != EMPTY:
                continue
            var found := _pattern_at(values, k)
            if found.is_empty():
                continue
            var target: int = cells[k]
            var digit: int = int(found["digit"])
            var forced: int = 1 - digit
            var area: Array = []
            for pos in found["positions"]:
                area.append(cells[pos])
            var text := ""
            if found["kind"] == "between":
                text = _t("%s has a %s on each side of this square, so it must be %s.") % [line["label"], _bare(digit), _article(forced)]
            else:
                text = _t("%s has two %s in a row next to this square, so it must be %s.") % [line["label"], _plural(digit), _article(forced)]
            return {"kind": "reveal", "cells": [target], "value": forced, "area": area,
                "text": text, "reveal_text": _t("%s is %s.") % [_where(n, target), _article(forced)]}
    return {}


## Returns the repeated digit and the positions of the three squares, or {} if the
## square at k is not forced by the no-three rule.
static func _pattern_at(values: Array, k: int) -> Dictionary:
    var n: int = values.size()
    if k >= 1 and k + 1 < n and values[k - 1] != EMPTY and values[k - 1] == values[k + 1]:
        return {"digit": int(values[k - 1]), "kind": "between", "positions": [k - 1, k, k + 1]}
    if k >= 2 and values[k - 1] != EMPTY and values[k - 1] == values[k - 2]:
        return {"digit": int(values[k - 1]), "kind": "beside", "positions": [k - 2, k - 1, k]}
    if k + 2 < n and values[k + 1] != EMPTY and values[k + 1] == values[k + 2]:
        return {"digit": int(values[k + 1]), "kind": "beside", "positions": [k, k + 1, k + 2]}
    return {}


@warning_ignore("integer_division")
static func _half_step(board: Array) -> Dictionary:
    var n: int = board.size()
    var half: int = n / 2
    for line in _lines(n):
        var cells: Array = line["cells"]
        var zeros := 0
        var ones := 0
        var open_cells: Array = []
        for cell in cells:
            var value: int = _at(board, cell)
            if value == 0:
                zeros += 1
            elif value == 1:
                ones += 1
            else:
                open_cells.append(cell)
        if open_cells.is_empty():
            continue
        var filled := -1
        if zeros == half:
            filled = 0
        elif ones == half:
            filled = 1
        if filled == -1:
            continue
        var forced := 1 - filled
        var target: int = open_cells[0]
        var text := ""
        if open_cells.size() == 1:
            text = _t("%s already has %s %s, so its empty square is %s.") % [line["label"], _t(WORDS[half]), _plural(filled), _article(forced)]
        else:
            text = _t("%s already has %s %s, so its empty squares are %s.") % [line["label"], _t(WORDS[half]), _plural(filled), _plural(forced)]
        return {"kind": "reveal", "cells": [target], "value": forced, "area": cells,
            "text": text, "reveal_text": _t("%s is %s.") % [_where(n, target), _article(forced)]}
    return {}


static func _fewest_step(board: Array, solution: Array) -> Dictionary:
    var n: int = board.size()
    var best_cells: Array = []
    var best_label := ""
    var best_open := 1 << 30
    for line in _lines(n):
        var open_count := 0
        for cell in line["cells"]:
            if _at(board, cell) == EMPTY:
                open_count += 1
        if open_count > 0 and open_count < best_open:
            best_open = open_count
            best_cells = line["cells"]
            best_label = str(line["label"])
    var target := -1
    for cell in best_cells:
        if _at(board, cell) == EMPTY:
            target = cell
            break
    var forced: int = _at(solution, target)
    return {"kind": "reveal", "cells": [target], "value": forced, "area": best_cells,
        "text": _t("%s has the fewest empty squares left (%d). Look there. Tap Hint again to see one of them.") % [best_label, best_open],
        "reveal_text": _t("%s is %s.") % [_where(n, target), _article(forced)]}


## Rows first, then columns; each line lists its square indices in reading order.
static func _lines(n: int) -> Array:
    var lines: Array = []
    for r in range(n):
        var row_cells: Array = []
        for c in range(n):
            row_cells.append(r * n + c)
        lines.append({"label": _t("Row %d") % (r + 1), "cells": row_cells})
    for c in range(n):
        var column_cells: Array = []
        for r in range(n):
            column_cells.append(r * n + c)
        lines.append({"label": _t("Column %d") % (c + 1), "cells": column_cells})
    return lines


@warning_ignore("integer_division")
static func _at(grid: Array, cell: int) -> int:
    var n: int = grid.size()
    return int(grid[cell / n][cell % n])


@warning_ignore("integer_division")
static func _where(n: int, cell: int) -> String:
    return _t("Row %d, column %d") % [cell / n + 1, cell % n + 1]


## Hints name the two tokens by shape, the same words the board shows: ring (0) and disc (1).
static func _bare(value: int) -> String:
    return _t("ring") if value == 0 else _t("disc")


static func _plural(value: int) -> String:
    return _t("rings") if value == 0 else _t("discs")


static func _article(value: int) -> String:
    return _t("a ring") if value == 0 else _t("a disc")


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
