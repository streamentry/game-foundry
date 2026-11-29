extends RefCounted
## Pure hint logic for Numberlink Paths (contract in hint_log.gd).
## Mistakes first: a square painted with a pen other than the solution's pen.
## Otherwise look at every pen's trail from each of its two ends (its endpoint, or the
## last square of the correct trail painted from that end) and propose the next square
## of the solution. Prefer the end with the fewest empty neighbours (a forced step),
## then the pen with the fewest squares still to paint, then the lower pen number.
const Rules = preload("res://scripts/rules.gd")


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = int(level["size"])
    for i in range(entries.size()):
        var value := int(entries[i])
        if value != 0 and value != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("Pen %d does not belong on this square. Select pen %d and tap it to clear it.") % [value, value]}
    var best := {}
    for pen in range(1, Rules.pair_count(level) + 1):
        var ordered: Array = _route(level, solution, pen)
        var last: int = ordered.size() - 1
        var front := 0
        while front < last and int(entries[ordered[front + 1]]) == pen:
            front += 1
        var back: int = last
        while back > 0 and int(entries[ordered[back - 1]]) == pen:
            back -= 1
        var left := 0
        for cell in ordered:
            if int(entries[cell]) == 0:
                left += 1
        if front < last:
            _consider(best, level, entries, ordered, ordered[front], ordered[front + 1], pen, left)
        if back > 0:
            _consider(best, level, entries, ordered, ordered[back], ordered[back - 1], pen, left)
    if best.is_empty():
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every square is painted. The puzzle is solved.")}
    var from: int = int(best["from"])
    var to: int = int(best["to"])
    var pen_number: int = int(best["pen"])
    var where: String = _t("its endpoint") if bool(best["end"]) else _t("the end of its trail")
    var options: int = int(best["options"])
    var text: String
    if options == 1:
        text = _t("Look at pen %d: from %s the path can only go %s. Tap Hint again to see it.") % [
            pen_number, where, _direction(from, to, n)]
    else:
        text = _t("Look at pen %d: from %s, %d squares are still open. Tap Hint again to see the next square.") % [
            pen_number, where, options]
    return {"kind": "reveal", "cells": [to], "value": pen_number, "area": [from, to], "text": text,
        "reveal_text": _t("Pen %d paints row %d, column %d.") % [pen_number, _row(to, n) + 1, _column(to, n) + 1]}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Keep the candidate with fewer open neighbours, then fewer squares left, then the first found.
static func _consider(best: Dictionary, level: Dictionary, entries: Array, ordered: Array,
        from: int, to: int, pen: int, left: int) -> void:
    var n: int = int(level["size"])
    var options := _open_count(entries, n, from)
    if not best.is_empty():
        if options > int(best["options"]):
            return
        if options == int(best["options"]) and left >= int(best["left"]):
            return
    best.clear()
    best.merge({"from": from, "to": to, "pen": pen, "options": options, "left": left,
        "end": from == int(ordered[0]) or from == int(ordered[ordered.size() - 1])})


## The pen's cells in solution order, starting at its first endpoint.
static func _route(level: Dictionary, solution: Array, pen: int) -> Array:
    var n: int = int(level["size"])
    var start := -1
    for pair in level["endpoints"]:
        if int(pair[1]) == pen:
            start = int(pair[0])
            break
    var ordered: Array = [start]
    var seen := {start: true}
    var here: int = start
    while true:
        var step := -1
        for other in Rules.neighbors(here, n):
            if int(solution[other]) == pen and not seen.has(other):
                step = other
                break
        if step < 0:
            break
        ordered.append(step)
        seen[step] = true
        here = step
    return ordered


static func _open_count(entries: Array, n: int, cell: int) -> int:
    var count := 0
    for other in Rules.neighbors(cell, n):
        if int(entries[other]) == 0:
            count += 1
    return count


@warning_ignore("integer_division")
static func _row(cell: int, n: int) -> int:
    return cell / n


static func _column(cell: int, n: int) -> int:
    return cell % n


static func _direction(from: int, to: int, n: int) -> String:
    var rows: int = _row(to, n) - _row(from, n)
    var columns: int = _column(to, n) - _column(from, n)
    if rows == 1:
        return _t("down")
    if rows == -1:
        return _t("up")
    if columns == 1:
        return _t("right")
    return _t("left")
