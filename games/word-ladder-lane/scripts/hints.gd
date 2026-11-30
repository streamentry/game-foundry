extends RefCounted
## Pure hint logic for Word Ladder (contract in hint_log.gd).
## A mistake is the earliest rung after which the ladder can no longer reach the
## goal in the moves left, using only cards not yet placed (or a goal reached early).
## Otherwise the next step is the first word on a shortest route from the last rung
## (BFS over the offered cards); the nudge names the letter slot that changes.

const Rules = preload("res://scripts/rules.gd")
const UNREACHABLE := 1 << 20
const ORDINALS := ["first", "second", "third", "fourth"]


static func next_hint(level: Dictionary, entries: Array) -> Dictionary:
    var words: Array = level["words"]
    var goal := str(level["goal"])
    var moves := int(level["moves"])
    var placed := 0
    for v in entries:
        if int(v) == 0:
            break
        placed += 1
    var word := str(level["start"])
    var blocked := {}
    for k in range(placed):
        var card := int(entries[k]) - 1
        blocked[card] = true
        var current := str(words[card])
        var remaining := moves - (k + 1)
        var dead_end := (current == goal and remaining > 0) \
            or _steps_to_goal(words, goal, current, blocked) > remaining
        if dead_end:
            return _mistake(k, placed, current, goal)
        word = current
    if placed == moves:
        return {"kind": "none", "cells": [], "area": [],
            "text": _t("This ladder is complete. Every move changes one letter.")}
    var left_after := moves - placed - 1
    for card in range(words.size()):
        if blocked.has(card) or not Rules.one_letter(word, str(words[card])):
            continue
        var after := blocked.duplicate()
        after[card] = true
        if _steps_to_goal(words, goal, str(words[card]), after) <= left_after:
            return _reveal(placed, card, word, str(words[card]))
    return {"kind": "none", "cells": [], "area": [],
        "text": _t("No shown word keeps this ladder on course. Undo to find a route.")}


## Translated text of one hint sentence (the table holds the English keys).
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))


static func _mistake(step: int, placed: int, word: String, goal: String) -> Dictionary:
    var undo_count := placed - step
    var reason := (_t("%s cannot reach %s in the moves left") % [word, goal]) if word != goal \
        else (_t("%s is reached too early") % word)
    var template := _t("STEP %d does not work: %s. Undo %d move to go back before it.") if undo_count == 1 \
        else _t("STEP %d does not work: %s. Undo %d moves to go back before it.")
    return {"kind": "mistake", "cells": [step], "area": [0, 1, 2, 3],
        "text": template % [step + 1, reason, undo_count]}


static func _reveal(placed: int, card: int, from: String, to: String) -> Dictionary:
    var letter := 0
    for i in range(4):
        if from[i] != to[i]:
            letter = i
            break
    return {"kind": "reveal", "cells": [placed], "value": card + 1, "area": [letter],
        "text": _t("Look at STEP %d: change the %s letter next. Tap Hint again to see the word.") % [
            placed + 1, _t(ORDINALS[letter])],
        "reveal_text": _t("STEP %d is %s.") % [placed + 1, to]}


## Fewest moves from `from` to `goal` using cards not in `blocked` (card index keys).
## Returns UNREACHABLE when there is no route.
static func _steps_to_goal(words: Array, goal: String, from: String, blocked: Dictionary) -> int:
    if from == goal:
        return 0
    var dist := {from: 0}
    var queue: Array = [from]
    var head := 0
    while head < queue.size():
        var current := str(queue[head])
        head += 1
        for card in range(words.size()):
            if blocked.has(card):
                continue
            var next := str(words[card])
            if dist.has(next) or not Rules.one_letter(current, next):
                continue
            dist[next] = int(dist[current]) + 1
            if next == goal:
                return int(dist[next])
            queue.append(next)
    return UNREACHABLE
