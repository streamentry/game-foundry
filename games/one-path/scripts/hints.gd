extends RefCounted
## Pure hint logic for One Path (contract in hint_log.gd).
## One Path has no single fixed answer, so it works from the rules alone: a trail
## is "finishable" when every unused line can still be traced from its last dot.
## Mistake: the first line that made the remaining lines impossible to finish.
## Next step: a line from the current dot that keeps the rest finishable (a bridge
## is only taken when nothing else works), preferring the dot with the fewest
## open lines so sparse corners are finished while the choice is still free.

const Rules = preload("res://scripts/trail_rules.gd")


static func next_hint(level: Dictionary, path: Array) -> Dictionary:
    if Rules.complete(level, path):
        return {"kind": "none", "cells": [], "area": [], "text": _t("Every line is connected.")}
    if path.is_empty():
        return _start_hint(level)
    var broken := _first_broken(level, path)
    if broken >= 0:
        return _mistake(path, broken)
    return _next_line_hint(level, path)



static func letter(index: int) -> String:
    return char(65 + index)


## Index of the first prefix of the trail that can no longer be finished, or -1.
static func _first_broken(level: Dictionary, path: Array) -> int:
    for j in range(path.size()):
        if not _finishable(level, path.slice(0, j + 1)):
            return j
    return -1


## True when every unused line can be traced in one walk starting at the last dot.
static func _finishable(level: Dictionary, path: Array) -> bool:
    var open := _open_lines(level, path)
    if open.is_empty():
        return true
    var end: int = int(path[path.size() - 1])
    var reach := {end: true}
    var frontier: Array = [end]
    while not frontier.is_empty():
        var node: int = frontier.pop_back()
        for line in open:
            var other := _other(line, node)
            if other >= 0 and not reach.has(other):
                reach[other] = true
                frontier.append(other)
    for line in open:
        if not reach.has(int(line[0])):
            return false
    var odd := _odd_nodes(level, open)
    return odd.is_empty() or (odd.size() == 2 and odd.has(end))


static func _open_lines(level: Dictionary, path: Array) -> Array:
    var open: Array = []
    for edge in level["edges"]:
        var a: int = int(edge[0])
        var b: int = int(edge[1])
        var used := false
        for i in range(path.size() - 1):
            if (int(path[i]) == a and int(path[i + 1]) == b) \
                    or (int(path[i]) == b and int(path[i + 1]) == a):
                used = true
                break
        if not used:
            open.append([a, b])
    return open


static func _other(line: Array, node: int) -> int:
    if int(line[0]) == node:
        return int(line[1])
    if int(line[1]) == node:
        return int(line[0])
    return -1


static func _degree(lines: Array, node: int) -> int:
    var count := 0
    for line in lines:
        if _other(line, node) >= 0:
            count += 1
    return count


static func _odd_nodes(level: Dictionary, lines: Array) -> Array:
    var odd: Array = []
    for node in range(level["nodes"].size()):
        if _degree(lines, node) % 2 == 1:
            odd.append(node)
    return odd


static func _start_hint(level: Dictionary) -> Dictionary:
    var open := _open_lines(level, [])
    var odd := _odd_nodes(level, open)
    var pool: Array = odd if odd.size() == 2 else []
    if pool.is_empty():
        for node in range(level["nodes"].size()):
            if _degree(open, node) > 0:
                pool.append(node)
    var best := -1
    var best_degree := 1 << 30
    for node in pool:
        var degree := _degree(open, int(node))
        if degree < best_degree:
            best_degree = degree
            best = int(node)
    var text := ""
    if odd.size() == 2:
        text = _t("Start at dot %s, one of the two highlighted end dots. An open trail must begin at one of them.") % letter(best)
    else:
        text = _t("Start at dot %s. A loop can begin at any dot that has lines.") % letter(best)
    return {"kind": "reveal", "cells": [best], "area": [best], "edge": [],
        "text": text,
        "reveal_text": _t("Dot %s is where the trail starts.") % letter(best)}


static func _next_line_hint(level: Dictionary, path: Array) -> Dictionary:
    var from: int = int(path[path.size() - 1])
    var open := _open_lines(level, path)
    var safe: Array = []
    var unsafe: Array = []
    for line in open:
        var target := _other(line, from)
        if target < 0:
            continue
        var after := path.duplicate()
        after.append(target)
        if _finishable(level, after):
            safe.append(target)
        else:
            unsafe.append(target)
    if safe.is_empty():
        return {"kind": "none", "cells": [], "area": [],
            "text": _t("Choose another connected dot.")}
    var target := -1
    var best_degree := 1 << 30
    for node in safe:
        var degree := _degree(open, int(node))
        if degree < best_degree:
            best_degree = degree
            target = int(node)
    var text := _t("From %s, go to %s next.") % [letter(from), letter(target)]
    if not unsafe.is_empty():
        var lost := _stranded(level, path, int(unsafe[0]))
        var blocked := letter(int(unsafe[0]))
        if lost == 1:
            text = _t("From %s, go to %s next. Going to %s would strand %d line.") % [
                letter(from), letter(target), blocked, lost]
        elif lost > 1:
            text = _t("From %s, go to %s next. Going to %s would strand %d lines.") % [
                letter(from), letter(target), blocked, lost]
        else:
            text = _t("From %s, go to %s next. Going to %s would leave the lines with no way to finish.") % [
                letter(from), letter(target), blocked]
    return {"kind": "reveal", "cells": [target], "area": [from, target],
        "edge": [from, target], "text": text,
        "reveal_text": _t("The next line goes from %s to %s.") % [letter(from), letter(target)]}


## Lines that could no longer be reached if the trail moved on to `target`.
static func _stranded(level: Dictionary, path: Array, target: int) -> int:
    var after := path.duplicate()
    after.append(target)
    var open := _open_lines(level, after)
    var reach := {target: true}
    var frontier: Array = [target]
    while not frontier.is_empty():
        var node: int = frontier.pop_back()
        for line in open:
            var other := _other(line, node)
            if other >= 0 and not reach.has(other):
                reach[other] = true
                frontier.append(other)
    var lost := 0
    for line in open:
        if not reach.has(int(line[0])):
            lost += 1
    return lost


static func _mistake(path: Array, broken: int) -> Dictionary:
    if broken == 0:
        return {"kind": "mistake", "cells": [int(path[0])], "area": [int(path[0])], "edge": [],
            "text": _t("Dot %s cannot start a trail through every line. Undo it.") % letter(int(path[0]))}
    var a: int = int(path[broken - 1])
    var b: int = int(path[broken])
    var text_format := _t("The line %s to %s leaves some lines impossible to finish. Undo this line.") \
        if broken == path.size() - 1 \
        else _t("The line %s to %s leaves some lines impossible to finish. Undo back to before it.")
    return {"kind": "mistake", "cells": [a, b], "area": [a, b], "edge": [a, b],
        "text": text_format % [letter(a), letter(b)]}


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
