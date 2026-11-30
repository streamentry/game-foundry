extends RefCounted
## Pure hint logic for Loop Lantern (contract in hint_log.gd).
## Mistakes first: a drawn side the solution does not use. Otherwise the clue with
## the fewest open sides to choose from (a clue whose open sides must all be drawn
## comes first), and one of its missing sides is the next step. With no clue to go
## on, the loop is followed from a side already drawn.
## "cells" holds an edge index (Rules.edge_vertices order); "area" and "focus" hold
## square indices (row-major, as on the board).

const Rules = preload("res://scripts/rules.gd")
const EDGE := 1
const SIDE_NAMES := ["top", "right", "bottom", "left"]

## Translated player text (static code has no tr(); TranslationServer does the same lookup).
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = Rules.size_of(level)
    for i in range(entries.size()):
        if int(entries[i]) == EDGE and not solution.has(i):
            var wrong_square: int = _squares_of_edge(level, i)[0]
            return {"kind": "mistake", "cells": [i], "area": [wrong_square], "focus": wrong_square,
                "text": _t("This side is not part of the loop. Tap it to erase it.")}
    if _missing(entries, solution).is_empty():
        return {"kind": "none", "cells": [], "area": [], "focus": -1,
            "text": _t("Every side of the loop is in place.")}
    var best: Dictionary = _best_clue(level, entries)
    if best.is_empty():
        var edge: int = _continuation(level, entries, solution)
        var touching: Array = _squares_of_edge(level, edge)
        var square: int = touching[0]
        return {"kind": "reveal", "cells": [edge], "value": EDGE, "area": touching, "focus": square,
            "text": _t("No number points to the next side, so follow the loop from the lines already drawn. Tap Hint again to see one."),
            "reveal_text": _t("The %s side of the square in row %d, column %d is now drawn.") % [
                _side_name(level, square, edge), square / n + 1, square % n + 1]}
    var clue_square: int = int(best["square"])
    var clue: int = int(best["clue"])
    var edge_of_clue: int = _missing_side(level, entries, solution, clue_square)
    var row: int = clue_square / n + 1
    var col: int = clue_square % n + 1
    var how := ""
    if int(best["slack"]) == 0:
        how = _t("All of its open sides belong to the loop.")
    else:
        how = _t("%d of its %d open sides belong to the loop.") % [int(best["need"]), int(best["free"])]
    return {"kind": "reveal", "cells": [edge_of_clue], "value": EDGE, "area": [clue_square], "focus": clue_square,
        "text": _t("Look at the %d in row %d, column %d. %s Tap Hint again to see one.") % [clue, row, col, how],
        "reveal_text": _t("The %s side of the %d in row %d, column %d is now drawn.") % [
            _side_name(level, clue_square, edge_of_clue), clue, row, col]}


## The clue that still needs sides and has the least slack (open sides minus sides
## still needed). Empty when no clue needs another side.
static func _best_clue(level: Dictionary, entries: Array) -> Dictionary:
    var best: Dictionary = {}
    for square in range(Rules.cell_count(level)):
        var clue: int = int(level["clues"][square])
        if clue < 0:
            continue
        var drawn := 0
        var free := 0
        for edge in Rules.cell_edges(level, square):
            if int(entries[int(edge)]) == EDGE:
                drawn += 1
            else:
                free += 1
        var need: int = clue - drawn
        var slack: int = free - need
        if need > 0 and (best.is_empty() or slack < int(best["slack"])):
            best = {"square": square, "clue": clue, "need": need, "free": free, "slack": slack}
    return best


## A side of this square that the solution uses and that is not drawn yet.
static func _missing_side(level: Dictionary, entries: Array, solution: Array, square: int) -> int:
    for edge in Rules.cell_edges(level, square):
        if solution.has(int(edge)) and int(entries[int(edge)]) != EDGE:
            return int(edge)
    return -1


## Sides the solution uses that are not drawn yet, in solution order.
static func _missing(entries: Array, solution: Array) -> Array:
    var out: Array = []
    for index in solution:
        if int(entries[int(index)]) != EDGE:
            out.append(int(index))
    return out


## A missing side that touches a drawn side, else the first missing side.
static func _continuation(level: Dictionary, entries: Array, solution: Array) -> int:
    var graph: Array = Rules.edge_vertices(level)
    var touched: Dictionary = {}
    for i in range(entries.size()):
        if int(entries[i]) == EDGE:
            for v in graph[i]:
                touched[int(v)] = true
    var first := -1
    for edge in _missing(entries, solution):
        if touched.has(int(graph[edge][0])) or touched.has(int(graph[edge][1])):
            return edge
        if first < 0 or edge < first:
            first = edge
    return first


static func _squares_of_edge(level: Dictionary, edge: int) -> Array:
    var out: Array = []
    for square in range(Rules.cell_count(level)):
        if Rules.cell_edges(level, square).has(edge):
            out.append(square)
    return out


static func _side_name(level: Dictionary, square: int, edge: int) -> String:
    return _t(SIDE_NAMES[Rules.cell_edges(level, square).find(edge)])
