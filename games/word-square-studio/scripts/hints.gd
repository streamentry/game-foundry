extends RefCounted
## Pure hint logic for Word Square Studio (contract in hint_log.gd).
## Rows are placed top to bottom, so the next step is always the first empty row.
## A mistake is the first placed row after which no square can be finished with the
## rows placed so far. Otherwise the step is that empty row: its reference card when
## that still fits, else the first card that still fits. The nudge names the letters
## the row must start with, taken from the rows already placed (column = row).

const Rules = preload("res://scripts/rules.gd")
const ORDINALS := ["first", "second", "third", "fourth"]


## Translated hint sentence (the table holds the English keys).
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func next_hint(level: Dictionary, entries: Array, reference: Array) -> Dictionary:
    var size: int = int(level["size"])
    var placed := 0
    for v in entries:
        if int(v) == 0:
            break
        placed += 1
    if Rules.complete(level, entries):
        return {"kind": "none", "cells": [], "area": [],
            "text": _t("Every row and column matches. The square is complete.")}
    for k in range(placed):
        var prefix: Array = entries.duplicate()
        for j in range(k + 1, size):
            prefix[j] = 0
        if not _completable(level, prefix):
            return {"kind": "mistake", "cells": [k], "area": _row_tiles(k, size),
                "text": _t("Row %d does not fit: no square can be finished with it in place. Undo it to try again.") % (k + 1)}
    if placed >= size:
        return {"kind": "none", "cells": [], "area": [],
            "text": _t("No shown word keeps this square on course. Undo to find a route.")}
    var row := placed
    var fits: Array = []
    for option in Rules.options(level, entries):
        var probe: Array = entries.duplicate()
        probe[row] = option
        if _completable(level, probe):
            fits.append(option)
    if fits.is_empty():
        return {"kind": "none", "cells": [], "area": [],
            "text": _t("No shown word keeps this square on course. Undo to find a route.")}
    var chosen := int(reference[row])
    if not fits.has(chosen):
        chosen = int(fits[0])
    var needs: Array = []
    for r in range(row):
        var above := str(level["words"][int(entries[r]) - 1])
        needs.append(_t("the %s letter of row %d, %s") % [_t(ORDINALS[row]), r + 1, above.substr(row, 1)])
    var count := _t("One word fits") if fits.size() == 1 else _t("%d words fit") % fits.size()
    var lead := _t("Row %d is next. %s here.") % [row + 1, count]
    if not needs.is_empty():
        lead = _t("Row %d must start with %s. %s here.") % [row + 1, _t(", then ").join(needs), count]
    var word_here := str(level["words"][chosen - 1])
    return {"kind": "reveal", "cells": [row], "value": chosen, "area": _row_tiles(row, size),
        "text": _t("%s Tap Hint again to see the word.") % lead,
        "why": lead,
        "reveal_text": _t("Row %d is %s.") % [row + 1, word_here]}


## Tile indexes of one row (tiles run row by row, left to right).
static func _row_tiles(row: int, size: int) -> Array:
    var out: Array = []
    for c in range(size):
        out.append(row * size + c)
    return out


## True when some sequence of offered cards finishes the square from `entries`.
static func _completable(level: Dictionary, entries: Array) -> bool:
    if Rules.complete(level, entries):
        return true
    var pos: int = entries.find(0)
    if pos < 0:
        return false
    for option in Rules.options(level, entries):
        var after: Array = entries.duplicate()
        after[pos] = option
        if _completable(level, after):
            return true
    return false
