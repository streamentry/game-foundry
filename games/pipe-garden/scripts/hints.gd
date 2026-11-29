extends RefCounted
const Rules = preload("res://scripts/rules.gd")
## Pure hint logic for Pipe Garden (contract in hint_log.gd).
## Pipes are never marks, so nothing is a "mistake". The next step is the first pipe on
## the reference route from the water source that does not yet match its solution ports.
## The pipe before it already matches, so the way it must face is forced.


## The next pipe to turn, as a reveal of its solution orientation; "none" when solved.
@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = Rules.side(level)
    var route: Array = _route(level, solution)
    for k in range(route.size()):
        var cell: int = int(route[k])
        if _same_ports(level, cell, int(entries[cell]), int(solution[cell])):
            continue
        var text := _t("Look at the next pipe along the route: it must turn to face the pipe before it.")
        if k == 0:
            text = _t("Look at the water source: its open end must face the next pipe along the route.")
        return {"kind": "reveal", "cells": [cell], "value": int(solution[cell]), "area": [cell],
            "text": text,
            "reveal_text": _t("The pipe in row %d, column %d now joins the route.") % [cell / n + 1, cell % n + 1]}
    return {"kind": "none", "cells": [], "area": [], "text": _t("Every pipe already joins the route.")}


## Presses of one tile needed to go from `current` to `target` (1-based orientations).
static func turns_needed(kind: String, current: int, target: int) -> int:
    var steps: int = Rules.orientation_count(kind)
    return (target - current + steps) % steps


## Cells in order from the water source along the reference route. Any cell the
## route does not reach is appended in index order so no pipe is ever skipped.
static func _route(level: Dictionary, solution: Array) -> Array:
    var n: int = Rules.side(level)
    var total: int = n * n
    var route: Array = []
    var seen := {}
    var source := -1
    for i in range(total):
        if str(level["types"][i]) == "E":
            source = i
            break
    var here := source
    while here >= 0 and not seen.has(here):
        seen[here] = true
        route.append(here)
        var next := -1
        for d in Rules.ports(str(level["types"][here]), int(solution[here])):
            var q: int = Rules.neighbor(here, int(d), n)
            if q >= 0 and not seen.has(q) \
                    and Rules.ports(str(level["types"][q]), int(solution[q])).has((int(d) + 2) % 4):
                next = q
                break
        here = next
    for i in range(total):
        if not seen.has(i):
            route.append(i)
    return route


## Two orientations of one pipe connect the same sides.
static func _same_ports(level: Dictionary, cell: int, value: int, target: int) -> bool:
    var kind: String = str(level["types"][cell])
    var have: Array = Rules.ports(kind, value)
    var want: Array = Rules.ports(kind, target)
    if have.size() != want.size():
        return false
    for d in have:
        if not want.has(d):
            return false
    return true


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
