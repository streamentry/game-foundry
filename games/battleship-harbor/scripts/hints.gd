extends RefCounted
## Pure hint logic for Battleship Harbor (contract in hint_log.gd).
## Mistakes first: a ship on a water square, or water on a ship square.
## Otherwise look at the rows and columns that still need ship squares. A line whose
## open squares must all be ships is the deduction to show; failing that, the line
## with the fewest open squares. A reveal always places one ship square. Water is
## never revealed, because water is an optional note in this game.

const SHIP := 1
const WATER := 2
const SIZE := 5


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var answer := {}
    for index in solution:
        answer[int(index)] = true
    for i in range(entries.size()):
        var value := int(entries[i])
        if value == SHIP and not answer.has(i):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": str(TranslationServer.translate("This square is water, not a ship. Tap it to change it."))}
        if value == WATER and answer.has(i):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": str(TranslationServer.translate("A ship belongs on this square. Tap it to change it."))}
    var missing := 0
    for index in solution:
        if int(entries[int(index)]) != SHIP:
            missing += 1
    if missing == 0:
        return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every ship square is in place."))}
    var best := {}
    for forced_only in [true, false]:
        for line in range(2 * SIZE):
            var record := _line_record(entries, answer, line)
            if int(record["need"]) == 0:
                continue
            if forced_only and int(record["need"]) != int(record["open"]):
                continue
            if best.is_empty() or int(record["open"]) < int(best["open"]):
                best = record
        if not best.is_empty():
            break
    var need := int(best["need"])
    var open := int(best["open"])
    var where := _line_name(best)
    var text := ""
    if need == open:
        text = str(TranslationServer.translate("Look at %s: it needs %s, and only %s are open, so every open square is a ship. Tap Hint again to see one.")) % [
            where, _count(need, "%d more ship square", "%d more ship squares"), _count(open, "%d square", "%d squares")]
    else:
        text = str(TranslationServer.translate("Look at %s: %s open, and it still needs %s. Tap Hint again to see one.")) % [
            where, _count(open, "%d square", "%d squares"), _count(need, "%d ship square", "%d ship squares")]
    var cell := int(best["ship"])
    return {"kind": "reveal", "cells": [cell], "value": SHIP, "area": best["cells"],
        "text": text,
        "reveal_text": str(TranslationServer.translate("Row %d, column %d is a ship square.")) % [cell / SIZE + 1, cell % SIZE + 1]}


## Cells of one line (0..4 rows, 5..9 columns) with its open and still-needed counts.
## `ship` is the first unplaced ship square in the line, or -1.
static func _line_record(entries: Array, answer: Dictionary, line: int) -> Dictionary:
    var is_row := line < SIZE
    var k := line % SIZE
    var cells: Array = []
    for j in range(SIZE):
        cells.append(k * SIZE + j if is_row else j * SIZE + k)
    var open := 0
    var need := 0
    var first_ship := -1
    for cell in cells:
        if int(entries[cell]) == 0:
            open += 1
            if answer.has(cell):
                need += 1
                if first_ship < 0:
                    first_ship = cell
    return {"row": is_row, "index": k, "cells": cells, "open": open, "need": need, "ship": first_ship}


static func _line_name(record: Dictionary) -> String:
    var number := int(record["index"]) + 1
    return str(TranslationServer.translate("row %d")) % number if bool(record["row"]) else str(TranslationServer.translate("column %d")) % number


static func _count(n: int, one: String, many: String) -> String:
    return str(TranslationServer.translate(one if n == 1 else many)) % n
