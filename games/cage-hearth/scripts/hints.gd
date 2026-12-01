extends RefCounted
## Pure hint logic for Cage Hearth (contract in hint_log.gd).
## A digit that differs from the solution comes first. Otherwise the empty square
## with the fewest digits still allowed by its row, its column and its cage's clue
## (a single-square cage wins a tie). Its cage is named in the nudge.

const Rules = preload("res://scripts/rules.gd")


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    for i in range(solution.size()):
        var placed: int = int(entries[i])
        if placed != 0 and placed != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("The %d here does not fit the solution. Tap the square and choose another number.") % placed}
    var best_cell := -1
    var best_options: Array = []
    var best_empty := 1 << 30
    for cell in range(entries.size()):
        if int(entries[cell]) != 0:
            continue
        var options: Array = _options(level, entries, cell)
        var cell_cage: Dictionary = _cage_of(level, cell)
        var empty: int = _empty_in(cell_cage, entries)
        if best_cell < 0 or options.size() < best_options.size() \
                or (options.size() == best_options.size() and empty < best_empty):
            best_cell = cell
            best_options = options
            best_empty = empty
    if best_cell < 0:
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is in place.")}
    var cage: Dictionary = _cage_of(level, best_cell)
    var cage_cells: Array = []
    for id in cage["cells"]:
        cage_cells.append(int(id))
    var anchor: int = 16
    for id in cage_cells:
        anchor = mini(anchor, id)
    var label := "%d%s" % [int(cage["target"]), str(cage["op"])]
    var count_text := _t("only one number still fits") if best_options.size() == 1 \
        else _t("%d numbers still fit") % best_options.size()
    var value: int = int(solution[best_cell])
    return {"kind": "reveal", "cells": [best_cell], "value": value, "area": cage_cells,
        "text": _t("Look at the cage marked %s in the %s: %s. Tap Hint again to see it.") % [
            label, _where(anchor), count_text],
        "reveal_text": _t("Row %d, column %d is %d.") % [best_cell / 4 + 1, best_cell % 4 + 1, value]}


## Digits 1-4 that keep the board free of conflicts and leave the cell's cage completable.
static func _options(level: Dictionary, entries: Array, cell: int) -> Array:
    var out: Array = []
    var cage: Dictionary = _cage_of(level, cell)
    for digit in range(1, 5):
        var trial: Array = entries.duplicate()
        trial[cell] = digit
        if Rules.has_conflict(level, trial):
            continue
        var empties: Array = []
        for id in cage["cells"]:
            if int(trial[int(id)]) == 0:
                empties.append(int(id))
        if _cage_can_finish(cage, trial, empties, 0):
            out.append(digit)
    return out


## True when the cage's empty squares can take values that satisfy its clue.
static func _cage_can_finish(cage: Dictionary, entries: Array, empties: Array, at: int) -> bool:
    if at == empties.size():
        return Rules.cage_done(cage, entries)
    for digit in range(1, 5):
        var trial: Array = entries.duplicate()
        trial[int(empties[at])] = digit
        if _cage_can_finish(cage, trial, empties, at + 1):
            return true
    return false


static func _cage_of(level: Dictionary, cell: int) -> Dictionary:
    for cage in level["cages"]:
        if cage["cells"].has(cell):
            return cage
    return {}


static func _empty_in(cage: Dictionary, entries: Array) -> int:
    var count := 0
    for id in cage["cells"]:
        if int(entries[int(id)]) == 0:
            count += 1
    return count


## Position words for a square, e.g. "top left" for the first row and column.
@warning_ignore("integer_division")
static func _where(cell: int) -> String:
    var vertical := _t("top") if cell / 4 < 2 else _t("bottom")
    var horizontal := _t("left") if cell % 4 < 2 else _t("right")
    return "%s %s" % [vertical, horizontal]


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
