extends RefCounted
## Pure hint logic for Number Pyramid (contract in hint_log.gd).
## Mistakes first: a bottom number that differs from the solution. Otherwise the
## bottom stone with the fewest numbers still possible, given the numbers already
## placed and every printed clue, and the printed clue that narrows it most.

const Rules = preload("res://scripts/rules.gd")

## Each stone as a weighted sum of the four bottom stones (see Rules.values).
const WEIGHTS: Array = [
    [1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1],
    [1, 1, 0, 0], [0, 1, 1, 0], [0, 0, 1, 1],
    [1, 2, 1, 0], [0, 1, 2, 1],
    [1, 3, 3, 1],
]
## Where each upper stone sits, for the nudge text.
const PLACES: Dictionary = {
    4: "left stone of the middle row",
    5: "middle stone of the middle row",
    6: "right stone of the middle row",
    7: "left stone of the upper row",
    8: "right stone of the upper row",
    9: "top stone",
}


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
    var clues: Dictionary = Rules.clues(level)
    var everything: Dictionary = _possible(entries, unknown, clues)
    var target := -1
    var target_count := 1 << 30
    for i in unknown:
        var count: int = everything[int(i)].size()
        if count < target_count:
            target = int(i)
            target_count = count
    var clue := -1
    var clue_count := 1 << 30
    for p in clues:
        if int(p) < 4:
            continue
        var narrowed: int = _possible(entries, unknown, {int(p): int(clues[p])})[target].size()
        if narrowed < clue_count:
            clue = int(p)
            clue_count = narrowed
    var number := target + 1
    var value := int(solution[target])
    var text := ""
    var area: Array = [target]
    if clue < 0:
        text = _t("Look at bottom stone %d, the one with the fewest numbers still open. Tap Hint again to see it.") % number
    elif target_count == 1:
        text = _t("Look at the printed clues, starting with the %d on the %s: with the stones you have, bottom stone %d can only be one number. Tap Hint again to see it.") % [
            int(clues[clue]), _t(PLACES[clue]), number]
        area = [clue, target]
    else:
        text = _t("Look at the %d on the %s: with the stones you have, bottom stone %d has %d possible numbers. Tap Hint again to see it.") % [
            int(clues[clue]), _t(PLACES[clue]), number, target_count]
        area = [clue, target]
    return {"kind": "reveal", "cells": [target], "value": value, "area": area,
        "text": text, "reveal_text": _t("Bottom stone %d is %d.") % [number, value]}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


## Every number each unknown bottom stone can take, given the numbers already
## placed and the printed clues in `clue_set` (stone position -> sum).
static func _possible(entries: Array, unknown: Array, clue_set: Dictionary) -> Dictionary:
    var found: Dictionary = {}
    for i in unknown:
        found[int(i)] = {}
    var digits: Array = []
    for i in range(4):
        digits.append(int(entries[i]))
    _search(0, unknown, digits, clue_set, found)
    return found


static func _search(depth: int, unknown: Array, digits: Array, clue_set: Dictionary, found: Dictionary) -> void:
    if depth == unknown.size():
        if _fits(digits, clue_set):
            for i in unknown:
                found[int(i)][int(digits[int(i)])] = true
        return
    var pos := int(unknown[depth])
    for digit in range(1, 10):
        digits[pos] = digit
        _search(depth + 1, unknown, digits, clue_set, found)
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
