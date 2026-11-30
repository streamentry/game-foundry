extends RefCounted
## Pure hint logic for Hidato Walk (contract in hint_log.gd).
## Mistakes first (a number that differs from the solution); else the missing number
## with the fewest free squares that touch its placed neighbours, then its square.
## Entries and solution are indexed by square; each holds its number (0 = empty).

const Rules = preload("res://scripts/rules.gd")


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var size: int = Rules.side(level)
    var total: int = size * size
    for i in range(total):
        var value := int(entries[i])
        if value != 0 and value != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": str(TranslationServer.translate("This number does not belong here. Tap the square and choose another number."))}
    var position := {}
    for i in range(total):
        if int(entries[i]) != 0:
            position[int(entries[i])] = i
    var best_number := -1
    var best_free: Array = []
    var best_neighbours: Array = []
    for number in range(1, total + 1):
        if position.has(number):
            continue
        var neighbours: Array = []
        var anchors: Array = []
        for near in [number - 1, number + 1]:
            if position.has(near):
                neighbours.append(near)
                anchors.append(int(position[near]))
        if anchors.is_empty():
            continue
        var free := _free_touching(size, entries, anchors)
        if best_number < 0 or free.size() < best_free.size():
            best_number = number
            best_free = free
            best_neighbours = neighbours
    if best_number < 0:
        return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every number is in place."))}
    var target := -1
    for i in range(total):
        if int(solution[i]) == best_number:
            target = i
            break
    var near_text := ""
    if best_neighbours.size() == 2:
        near_text = str(TranslationServer.translate("both %d and %d")) % [best_neighbours[0], best_neighbours[1]]
    else:
        near_text = str(best_neighbours[0])
    var look := ""
    if best_free.size() == 1:
        look = str(TranslationServer.translate("Look around the %d: only one free square touches %s. Tap Hint again to see it.")) % [best_number, near_text]
    else:
        look = str(TranslationServer.translate("Look around the %d: %d free squares touch %s. Tap Hint again to see it.")) % [best_number, best_free.size(), near_text]
    return {"kind": "reveal", "cells": [target], "value": best_number, "area": best_free,
        "text": look,
        "reveal_text": str(TranslationServer.translate("The %d goes in row %d, column %d.")) % [best_number,
            target / size + 1, target % size + 1]}


## Empty squares that touch every anchor square (a square touching itself does not count).
static func _free_touching(size: int, entries: Array, anchors: Array) -> Array:
    var out: Array = []
    for i in range(entries.size()):
        if int(entries[i]) != 0:
            continue
        var touches_all := true
        for anchor in anchors:
            if not Rules.adjacent(i, int(anchor), size):
                touches_all = false
                break
        if touches_all:
            out.append(i)
    return out
