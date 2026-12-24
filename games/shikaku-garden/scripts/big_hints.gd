extends RefCounted
## Hints for the big gardens, in the shape HintLog expects. The number a hint circles is always
## the number whose rectangle comes next, and the sentence is true of the board as it stands.
## Order: a wrong rectangle; a number with one rectangle left; a number settled by one step of
## REACH, then of CORE; and last a number that takes several steps, which the hint admits.
const Solver = preload("res://scripts/big_solver.gd")


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func next_hint(puzzle: Dictionary, placed: Array) -> Dictionary:
    for rect in placed:
        if not puzzle["solution"].has(rect):
            return {"kind": "mistake", "cells": _cells(rect, puzzle["cols"]), "clue": -1, "rect": rect,
                "text": _t("This rectangle does not belong here. Undo it or choose another.")}
    var now: Dictionary = Solver.position(puzzle, placed)
    var options: Array = now["options"]
    var open: Array = range(options.size()).filter(func(i: int) -> bool: return now["rects"][i].is_empty())
    if open.is_empty():
        return {"kind": "none", "cells": [], "clue": -1, "rect": [], "text": _t("Every rectangle is in place.")}
    for i in open:
        if options[i].size() == 1:
            return _found(puzzle, Solver.ONLY, i, options[i][0][0], [],
                _t("Only one rectangle still fits the %d in row %d.") % _named(puzzle, i))
    for i in open:
        var own: Array = Solver.only_reach(options, i)
        var left: Array = options[i].filter(func(option: Array) -> bool:
            return (option[1] & own[0]) == own[0] and (option[2] & own[1]) == own[1])
        if left.size() == 1:
            return _found(puzzle, Solver.REACH, i, left[0][0], Solver.cells_of(own[0], own[1]),
                _t("Only the %d in row %d can reach the marked squares.") % _named(puzzle, i))
    for giver in open:
        var held: Array = Solver.core(options[giver])
        for i in open:
            if i == giver:
                continue
            var left: Array = options[i].filter(func(option: Array) -> bool:
                return (option[1] & held[0]) == 0 and (option[2] & held[1]) == 0)
            if left.size() == 1:
                return _found(puzzle, Solver.CORE, i, left[0][0], Solver.cells_of(held[0], held[1]),
                    _t("However you lay the %d in row %d, it covers the marked squares. That leaves one rectangle for the circled %d.") % (
                    _named(puzzle, giver) + [int(puzzle["clues"][i][2])]))
    var last: Dictionary = Solver.solve(puzzle, placed, Solver.CORE, true)["steps"].back()
    return _found(puzzle, last["rule"], last["clue"], last["rect"], [],
        _t("No single step settles a number here. Ruling out squares one by one leads to the %d in row %d.") % _named(puzzle, last["clue"]))


static func _named(puzzle: Dictionary, which: int) -> Array:
    return [int(puzzle["clues"][which][2]), int(puzzle["clues"][which][0]) + 1]


static func _found(puzzle: Dictionary, rule: int, which: int, rect: Array, cells: Array, text: String) -> Dictionary:
    var clue: Array = puzzle["clues"][which]
    return {"kind": "reveal", "rule": rule, "clue": int(clue[0]) * int(puzzle["cols"]) + int(clue[1]),
        "cells": cells, "rect": rect, "text": text,
        "reveal_text": _t("Make the rectangle from row %d, column %d to row %d, column %d.") % [
            rect[0] + 1, rect[1] + 1, rect[0] + rect[2], rect[1] + rect[3]]}


static func _cells(rect: Array, cols: int) -> Array:
    var out: Array = []
    for row in range(rect[0], rect[0] + rect[2]):
        for col in range(rect[1], rect[1] + rect[3]):
            out.append(row * cols + col)
    return out
