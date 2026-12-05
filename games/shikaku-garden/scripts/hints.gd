extends RefCounted
## Pure hint logic for Shikaku Garden (contract in hint_log.gd).
## One step is one rectangle. Mistakes first: a placed rectangle that is not in
## the solution. Otherwise the number with the fewest rectangles that can still
## fit around it (lowest reading order on a tie), then that number's solution
## rectangle.

const Rules = preload("res://scripts/rectangle_rules.gd")


## `puzzle` is Factory.make(level), `placed` the player's rectangles as
## [row, column, height, width], `solution` is Factory.solution(level).
@warning_ignore("integer_division")
static func next_hint(puzzle: Dictionary, placed: Array, solution: Array) -> Dictionary:
    var n: int = puzzle["size"]
    for rect in placed:
        if not solution.has(rect):
            var top: int = int(rect[0]) * n + int(rect[1])
            return {"kind": "mistake", "cells": [top], "area": _cells_of(rect, n),
                "text": _t("This rectangle does not belong here. Undo it or choose another.")}
    if placed.size() == solution.size():
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every rectangle is in place.")}
    var best_count: int = 1 << 30
    var best_cell: int = -1
    var best_clue: Array = []
    var best_rect: Array = []
    for clue in puzzle["clues"]:
        var rect: Array = _solution_rect(solution, int(clue[0]), int(clue[1]))
        if rect.is_empty() or placed.has(rect):
            continue
        var count: int = _candidates(puzzle, placed, clue).size()
        var cell: int = int(clue[0]) * n + int(clue[1])
        if count < best_count or (count == best_count and cell < best_cell):
            best_count = count
            best_cell = cell
            best_clue = clue
            best_rect = rect
    if best_clue.is_empty():
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every rectangle is in place.")}
    var area: int = int(best_clue[2])
    var reason: String = _reason(puzzle, best_clue, best_count)
    var where: String = _reason_text(reason, area, best_count)
    return {"kind": "reveal", "cells": [best_cell], "area": [best_cell], "rect": best_rect, "reason": reason,
        "text": "%s %s" % [_t("Look at the %d in row %d: %s") % [area, int(best_clue[0]) + 1, where], _t("Tap Hint again to see it.")],
        "reveal_text": _t("Make the rectangle from row %d, column %d to row %d, column %d.") % [
            best_rect[0] + 1, best_rect[1] + 1, best_rect[0] + best_rect[2], best_rect[1] + best_rect[3]]}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Why this number is the next step, from the board alone. "forced": the beds
## placed so far leave one place for it, though it had several on an empty board.
## "only_one": one rectangle ever fits it. "strip": a prime area can only be a
## straight strip. "fewest": several rectangles still fit.
static func _reason(puzzle: Dictionary, clue: Array, best_count: int) -> String:
    if best_count == 1:
        return "forced" if _candidates(puzzle, [], clue).size() > 1 else "only_one"
    var area: int = int(clue[2])
    if area == 3 or area == 5 or area == 7:
        return "strip"
    return "fewest"


static func _reason_text(reason: String, area: int, count: int) -> String:
    match reason:
        "forced":
            return _t("the beds already placed leave only one place for it.")
        "only_one":
            return _t("only one %d-square rectangle can ever hold it.") % area
        "strip":
            return _t("%d squares can only make a straight strip, one square wide.") % area
    return _t("%d %d-square rectangles can still fit around it.") % [count, area]


## Every rectangle of the clue's area that holds only that clue and does not
## overlap a rectangle already placed.
@warning_ignore("integer_division")
static func _candidates(puzzle: Dictionary, placed: Array, clue: Array) -> Array:
    var n: int = puzzle["size"]
    var row: int = int(clue[0])
    var col: int = int(clue[1])
    var area: int = int(clue[2])
    var out: Array = []
    for height in range(1, n + 1):
        if area % height != 0:
            continue
        var width: int = area / height
        if width > n:
            continue
        for top in range(maxi(0, row - height + 1), mini(row, n - height) + 1):
            for left in range(maxi(0, col - width + 1), mini(col, n - width) + 1):
                var rect: Array = [top, left, height, width]
                if Rules.valid_rectangle(puzzle, placed, rect).is_empty():
                    out.append(rect)
    return out


static func _solution_rect(solution: Array, row: int, col: int) -> Array:
    for rect in solution:
        if row >= rect[0] and row < rect[0] + rect[2] and col >= rect[1] and col < rect[1] + rect[3]:
            return rect
    return []


static func _cells_of(rect: Array, n: int) -> Array:
    var out: Array = []
    for r in range(rect[0], rect[0] + rect[2]):
        for c in range(rect[1], rect[1] + rect[3]):
            out.append(r * n + c)
    return out
