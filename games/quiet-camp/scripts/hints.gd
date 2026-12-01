extends RefCounted
## Pure hint logic for Quiet Camp (contract in hint_log.gd).
## Mistakes first: a tent off the solution, or a grass note on a solution tent.
## Otherwise, in order: a tree whose only open square is its tent; a row or column
## whose open squares must all hold tents; else the solution tent beside the tree
## with the fewest open squares.
## "Open" means: not a tree, not grass, not beside a placed tent, and in a row and
## column that still need tents. Every claim below follows from those rules.

const Rules = preload("res://scripts/tent_rules.gd")
const TENT := 1
const GRASS := 2


static func next_hint(level: Dictionary, marks: Array, solution: Array) -> Dictionary:
    var n: int = int(level["size"])
    var answer: Array = solution.duplicate()
    answer.sort()
    for i in range(marks.size()):
        if level["trees"].has(i):
            continue
        var value: int = int(marks[i])
        if value == TENT and not answer.has(i):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This tent does not belong here. Tap it to change it.")}
        if value == GRASS and answer.has(i):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("A tent belongs on this square, not grass. Tap it to change it.")}
    var placed: Array = []
    for index in answer:
        if int(marks[int(index)]) == TENT:
            placed.append(int(index))
    if placed.size() == answer.size():
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every tent is in place.")}
    var open: Dictionary = _open_squares(level, marks, placed)

    # 1. A tree with only one open square beside it.
    for tree in level["trees"]:
        var t: int = int(tree)
        if _covered(level, t, placed):
            continue
        var options: Array = _options(level, t, open)
        if options.size() == 1 and answer.has(int(options[0])):
            var spot: int = int(options[0])
            var area: Array = [t] + options
            return _reveal(level, spot, area,
                _t("Look at the tree in row %d, column %d: only one square beside it can still hold its tent. Tap Hint again to see it.") % [t / n + 1, t % n + 1])

    # 2. A row or column whose open squares must all hold tents.
    var counts: Dictionary = Rules.line_counts(level, placed)
    var open_rows: Array = []
    var open_cols: Array = []
    open_rows.resize(n)
    open_cols.resize(n)
    open_rows.fill(0)
    open_cols.fill(0)
    for i in open.keys():
        open_rows[int(i) / n] += 1
        open_cols[int(i) % n] += 1
    for r in range(n):
        var need: int = int(level["rows"][r]) - int(counts["rows"][r])
        if need > 0 and need == int(open_rows[r]):
            var row_area: Array = []
            for c in range(n):
                row_area.append(r * n + c)
            var row_spot: int = _first_unplaced(row_area, answer, placed)
            if row_spot >= 0:
                return _reveal(level, row_spot, row_area,
                    _t("Look at row %d: every open square in it must hold a tent. Tap Hint again to see it.") % (r + 1))
    for c in range(n):
        var col_need: int = int(level["cols"][c]) - int(counts["cols"][c])
        if col_need > 0 and col_need == int(open_cols[c]):
            var col_area: Array = []
            for r in range(n):
                col_area.append(r * n + c)
            var col_spot: int = _first_unplaced(col_area, answer, placed)
            if col_spot >= 0:
                return _reveal(level, col_spot, col_area,
                    _t("Look at column %d: every open square in it must hold a tent. Tap Hint again to see it.") % (c + 1))

    # 3. Otherwise the unplaced solution tent beside the tree with the fewest open squares.
    var best_spot: int = -1
    var best_tree: int = -1
    var best_count: int = 1 << 30
    for s in answer:
        var spot_candidate: int = int(s)
        if placed.has(spot_candidate):
            continue
        for tree in level["trees"]:
            var t: int = int(tree)
            if not Rules.neighbors(level, t).has(spot_candidate):
                continue
            var k: int = _options(level, t, open).size()
            if k > 0 and k < best_count:
                best_count = k
                best_spot = spot_candidate
                best_tree = t
    if best_spot < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("No hint is available right now.")}
    var fallback_area: Array = [best_tree] + _options(level, best_tree, open)
    var tree_row: int = best_tree / n + 1
    var tree_column: int = best_tree % n + 1
    if best_count == 1:
        return _reveal(level, best_spot, fallback_area,
            _t("Look at the tree in row %d, column %d: one open square beside it is still open. Tap Hint again to see it.") % [tree_row, tree_column])
    return _reveal(level, best_spot, fallback_area,
        _t("Look at the tree in row %d, column %d: %d open squares beside it are still open. Tap Hint again to see it.") % [tree_row, tree_column, best_count])


static func _reveal(level: Dictionary, spot: int, area: Array, text: String) -> Dictionary:
    var n: int = int(level["size"])
    return {"kind": "reveal", "cells": [spot], "value": TENT, "area": area,
        "text": text,
        "reveal_text": _t("Tent placed in row %d, column %d.") % [spot / n + 1, spot % n + 1]}


## Squares that could still hold a tent, keyed by index.
static func _open_squares(level: Dictionary, marks: Array, placed: Array) -> Dictionary:
    var n: int = int(level["size"])
    var counts: Dictionary = Rules.line_counts(level, placed)
    var open: Dictionary = {}
    for i in range(n * n):
        if level["trees"].has(i) or int(marks[i]) == GRASS or placed.has(i):
            continue
        var r: int = i / n
        var c: int = i % n
        if counts["rows"][r] >= int(level["rows"][r]) or counts["cols"][c] >= int(level["cols"][c]):
            continue
        var blocked: bool = false
        for p in placed:
            if Rules.touching(level, i, int(p)):
                blocked = true
                break
        if not blocked:
            open[i] = true
    return open


## True when a placed tent already sits beside this tree.
static func _covered(level: Dictionary, tree: int, placed: Array) -> bool:
    for neighbor in Rules.neighbors(level, tree):
        if placed.has(neighbor):
            return true
    return false


static func _options(level: Dictionary, tree: int, open: Dictionary) -> Array:
    var result: Array = []
    for neighbor in Rules.neighbors(level, tree):
        if open.has(neighbor):
            result.append(neighbor)
    return result


static func _first_unplaced(area: Array, answer: Array, placed: Array) -> int:
    for s in answer:
        if area.has(int(s)) and not placed.has(int(s)):
            return int(s)
    return -1


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
