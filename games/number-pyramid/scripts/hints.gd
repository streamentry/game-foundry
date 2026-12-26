extends RefCounted
## Pure hint logic for Number Pyramid (contract in hint_log.gd).
## Mistakes first: a bottom number that differs from the solution. Otherwise the bottom stone
## that the fewest printed clues settle, together with exactly those clues.

const Rules = preload("res://scripts/rules.gd")

## Each stone as a weighted sum of the four bottom stones (see Rules.values).
const WEIGHTS: Array = [
    [1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1],
    [1, 1, 0, 0], [0, 1, 1, 0], [0, 0, 1, 1],
    [1, 2, 1, 0], [0, 1, 2, 1],
    [1, 3, 3, 1],
]

static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    for i in range(4):
        var value := int(entries[i])
        if value != 0 and value != int(solution[i]):
            return {"kind": "mistake", "cells": [i], "area": [i],
                "text": _t("This bottom number does not belong here. Tap it to choose another.")}
    var unknown: Array = []
    for i in range(4):
        if int(entries[i]) == 0:
            unknown.append(i)
    if unknown.is_empty():
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every bottom number is in place.")}
    var found := _deciding(entries, unknown, Rules.clues(level))
    var target: int = found["stone"]
    var number := target + 1
    var value := int(solution[target])
    var area: Array = found["clues"].duplicate()
    area.append(target)
    var text := _t("Look at the lit stones. With the stones you have, bottom stone %d can only be one number.") % number
    return {"kind": "reveal", "cells": [target], "value": value, "area": area,
        "text": text, "reveal_text": _t("Bottom stone %d is %d.") % [number, value]}


## The open bottom stone that the fewest printed clues settle, and those clues. Every board has one
## solution, so all its clues together always settle every stone.
static func _deciding(entries: Array, unknown: Array, clues: Dictionary) -> Dictionary:
    var upper: Array = clues.keys().filter(func(p: Variant) -> bool: return int(p) >= 4)
    upper.sort()
    var fitting: Dictionary = {}
    for p in upper:
        fitting[p] = _fillings(entries, unknown, {int(p): int(clues[p])})
    for size in range(1, upper.size() + 1):
        for group in _groups(upper, size, 0):
            var left: Array = fitting[group[0]].filter(func(digits: Array) -> bool:
                return group.all(func(p: Variant) -> bool: return _fits(digits, {int(p): int(clues[p])})))
            for stone in unknown:
                if left.all(func(digits: Array) -> bool: return digits[int(stone)] == left[0][int(stone)]):
                    return {"stone": int(stone), "clues": group}
    return {"stone": int(unknown[0]), "clues": upper}


## Every way to pick `size` items of `items`, in order.
static func _groups(items: Array, size: int, from: int) -> Array:
    if size == 0:
        return [[]]
    var out: Array = []
    for i in range(from, items.size() - size + 1):
        for rest in _groups(items, size - 1, i + 1):
            out.append([items[i]] + rest)
    return out


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Every way to fill the open bottom stones that fits the clues in `clue_set`.
static func _fillings(entries: Array, unknown: Array, clue_set: Dictionary) -> Array:
    var digits: Array = []
    for i in range(4):
        digits.append(int(entries[i]))
    var out: Array = []
    _search(0, unknown, digits, clue_set, out)
    return out


static func _search(depth: int, unknown: Array, digits: Array, clue_set: Dictionary, out: Array) -> void:
    if depth == unknown.size():
        if _fits(digits, clue_set):
            out.append(digits.duplicate())
        return
    var pos := int(unknown[depth])
    for digit in range(1, 10):
        digits[pos] = digit
        _search(depth + 1, unknown, digits, clue_set, out)
    digits[pos] = 0


static func _fits(digits: Array, clue_set: Dictionary) -> bool:
    for p in clue_set:
        var weights: Array = WEIGHTS[int(p)]
        var total := 0
        for j in range(4):
            total += int(weights[j]) * int(digits[j])
        if total != int(clue_set[p]):
            return false
    return true
