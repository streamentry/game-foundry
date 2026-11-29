extends RefCounted
## Pure hint logic for Bridge Isles (contract in hint_log.gd).
## A mistake is a pair with more bridges than the answer allows.
## Otherwise the next step is a pair that the board itself forces to take a bridge:
## an island needs N more bridges, and its other open pairs can take only M < N, so
## this pair must take at least N - M. A pair is also closed when it would cross a bridge
## that is already placed or certain. One reveal adds one bridge to one pair, the same as
## one tap on that pair.

const Rules = preload("res://scripts/rules.gd")


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    for edge in range(entries.size()):
        if int(entries[edge]) > int(solution[edge]):
            var wrong: Array = level["edges"][edge]
            return {"kind": "mistake", "cells": [edge],
                "area": [int(wrong[0]), int(wrong[1])],
                "text": str(TranslationServer.translate("Too many bridges between islands %s and %s. Tap that pair to change it.")) % [
                    _name(int(wrong[0])), _name(int(wrong[1]))]}
    if _same(entries, solution):
        return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every island matches and every bridge connects."))}
    var remaining := _remaining(level, entries)
    var cap := _capacities(level, entries, remaining, _certain(level, entries, remaining))
    var best_node := -1
    var best_edge := -1
    var best_rank := 1 << 30
    var best_rest := 0
    var best_open := 0
    for node in range(remaining.size()):
        if int(remaining[node]) <= 0:
            continue
        var open := _open_at(level, cap, node)
        var total := 0
        for edge in open:
            total += int(cap[edge])
        for edge in open:
            var lower := int(remaining[node]) - (total - int(cap[edge]))
            if lower <= 0 or int(solution[edge]) <= int(entries[edge]):
                continue
            if open.size() < best_rank:
                best_rank = open.size()
                best_node = node
                best_edge = edge
                best_rest = total - int(cap[edge])
                best_open = open.size()
            break
    if best_node < 0:
        return _plain_step(level, entries, remaining, cap, solution)
    var pair: Array = level["edges"][best_edge]
    var other := _other(level, best_edge, best_node)
    var letter := _name(best_node)
    var text := ""
    if best_open == 1:
        text = str(TranslationServer.translate("Look at island %s, which still needs %d more bridge: island %s is its only open neighbour. Tap Hint again to see it." if int(remaining[best_node]) == 1 else "Look at island %s, which still needs %d more bridges: island %s is its only open neighbour. Tap Hint again to see it.")) % [
            letter, int(remaining[best_node]), _name(other)]
    else:
        text = str(TranslationServer.translate("Look at island %s, which still needs %d more bridge. Its other open neighbours can take only %d, so the pair %s and %s must take one more. Tap Hint again to see it." if int(remaining[best_node]) == 1 else "Look at island %s, which still needs %d more bridges. Its other open neighbours can take only %d, so the pair %s and %s must take one more. Tap Hint again to see it.")) % [
            letter, int(remaining[best_node]), best_rest, letter, _name(other)]
    var island_total := int(level["clues"][best_node])
    return {"kind": "reveal", "cells": [best_edge], "value": int(entries[best_edge]) + 1,
        "area": [best_node, other], "forced": true, "text": text,
        "reveal_text": str(TranslationServer.translate("Added one bridge between islands %s and %s. Island %s now has %d of %d.")) % [
            letter, _name(other), letter, island_total - int(remaining[best_node]) + 1, island_total]}


## Used only when the board needs a deeper argument than the rules above: a plain
## step on the island with the fewest open pairs, marked as not forced.
static func _plain_step(level: Dictionary, entries: Array, remaining: Array, cap: Array, solution: Array) -> Dictionary:
    var best_node := -1
    var best_edge := -1
    var best_open := 1 << 30
    for node in range(remaining.size()):
        if int(remaining[node]) <= 0:
            continue
        var open := _open_at(level, cap, node)
        for edge in open:
            if int(solution[edge]) > int(entries[edge]) and open.size() < best_open:
                best_open = open.size()
                best_node = node
                best_edge = edge
    if best_node < 0:
        return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every island matches and every bridge connects."))}
    var other := _other(level, best_edge, best_node)
    var letter := _name(best_node)
    return {"kind": "reveal", "cells": [best_edge], "value": int(entries[best_edge]) + 1,
        "area": [best_node, other], "forced": false,
        "text": str(TranslationServer.translate("Look at island %s: it still needs %d more bridge. Tap Hint again to see one." if int(remaining[best_node]) == 1 else "Look at island %s: it still needs %d more bridges. Tap Hint again to see one.")) % [
            letter, int(remaining[best_node])],
        "reveal_text": str(TranslationServer.translate("Added one bridge between islands %s and %s.")) % [letter, _name(other)]}


static func _name(node: int) -> String:
    return char(65 + node)


static func _same(entries: Array, solution: Array) -> bool:
    for edge in range(entries.size()):
        if int(entries[edge]) != int(solution[edge]):
            return false
    return true


## Bridges each island still needs: its number minus the bridges already on it.
static func _remaining(level: Dictionary, entries: Array) -> Array:
    var out: Array = []
    for node in range(level["nodes"].size()):
        out.append(int(level["clues"][node]))
    for edge in range(entries.size()):
        var pair: Array = level["edges"][edge]
        out[int(pair[0])] -= int(entries[edge])
        out[int(pair[1])] -= int(entries[edge])
    return out


static func _other(level: Dictionary, edge: int, node: int) -> int:
    var pair: Array = level["edges"][edge]
    return int(pair[1]) if int(pair[0]) == node else int(pair[0])


## Lower bounds on the extra bridges each pair must take, found by repeating the
## island rule until nothing changes. Returns {edge: lower bound} for certain pairs.
static func _certain(level: Dictionary, entries: Array, remaining: Array) -> Dictionary:
    var must := {}
    for _round in range(entries.size() + 1):
        var cap := _capacities(level, entries, remaining, must)
        var grew := false
        for node in range(remaining.size()):
            if int(remaining[node]) <= 0:
                continue
            var open := _open_at(level, cap, node)
            var total := 0
            for edge in open:
                total += int(cap[edge])
            for edge in open:
                var lower := int(remaining[node]) - (total - int(cap[edge]))
                if lower > int(must.get(edge, 0)):
                    must[edge] = lower
                    grew = true
        if not grew:
            break
    return must


## Most extra bridges each pair can still take. A pair is closed when it already has
## two bridges, a placed bridge crosses it, a certain pair crosses it, or an end is full.
static func _capacities(level: Dictionary, entries: Array, remaining: Array, must: Dictionary) -> Array:
    var cap: Array = []
    for edge in range(entries.size()):
        var pair: Array = level["edges"][edge]
        var room := 0
        if int(entries[edge]) < 2 and int(remaining[int(pair[0])]) > 0 and int(remaining[int(pair[1])]) > 0 \
                and not _blocked(level, entries, must, edge):
            room = mini(2 - int(entries[edge]), mini(int(remaining[int(pair[0])]), int(remaining[int(pair[1])])))
        cap.append(room)
    return cap


static func _blocked(level: Dictionary, entries: Array, must: Dictionary, edge: int) -> bool:
    for other in range(entries.size()):
        if other == edge:
            continue
        if int(entries[other]) > 0 or int(must.get(other, 0)) > 0:
            if Rules.edge_crosses(level, edge, other):
                return true
    return false


## Pairs at this island that can still take at least one bridge.
static func _open_at(level: Dictionary, cap: Array, node: int) -> Array:
    var out: Array = []
    for edge in range(cap.size()):
        var pair: Array = level["edges"][edge]
        if (int(pair[0]) == node or int(pair[1]) == node) and int(cap[edge]) > 0:
            out.append(edge)
    return out
