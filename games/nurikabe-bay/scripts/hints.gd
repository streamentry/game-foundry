extends RefCounted
## Pure hint logic for Nurikabe Bay (contract in hint_log.gd).
## Mistakes first (a square marked differently from the solution). Otherwise the
## first forced square, checking these deductions in order:
##   1. a blank square touching two different numbered islands is sea;
##   2. a blank square beside a finished numbered island is sea;
##   3. a numbered island still short of its size with exactly one open square
##      touching it grows into that square;
##   4. a blank square whose 2x2 block already holds three sea squares is island;
##   5. a blank square no numbered island can reach within its size is sea;
##   6. an island short by exactly the number of open squares that can reach it:
##      all of those squares are island;
##   7. a blank square whose island would cut the existing sea in two is sea;
##   8. every numbered island is finished: the squares left over are sea.
## When none of those settles a square, the nudge points at the unfinished island
## with the fewest open squares, and the reveal fills one of its solution squares.
## Every reveal takes the solution class of that square.

const SEA := 1
const LAND := 2


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var n: int = int(level["size"])
    for i in range(entries.size()):
        var value := int(entries[i])
        if value != 0 and value != int(solution[i]):
            var text := str(TranslationServer.translate("This sea square is part of an island. Tap it to change it."))
            if value == LAND:
                text = str(TranslationServer.translate("This island square is sea. Tap it to change it."))
            return {"kind": "mistake", "cells": [i], "area": [i], "text": text}
    if _blank_cells(entries).is_empty():
        return {"kind": "none", "cells": [], "area": [],
            "text": str(TranslationServer.translate("Every square is classified. This bay is solved."))}
    var islands := _islands(level, entries, n)
    var found := _forced(level, entries, n, islands)
    if found.is_empty():
        found = _guide(entries, solution, n, islands)
    if found.is_empty():
        return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("No hint is available here."))}
    var cell: int = int(found["cell"])
    var value: int = int(found["value"])
    var word := str(TranslationServer.translate("sea" if value == SEA else "island"))
    return {"kind": "reveal", "cells": [cell], "value": value,
        "area": found["area"], "text": found["text"],
        "reveal_text": str(TranslationServer.translate("Row %d, column %d is %s.")) % [cell / n + 1, cell % n + 1, word]}


## The first square that one of the deductions settles, or {} if none does.
static func _forced(level: Dictionary, entries: Array, n: int, islands: Array) -> Dictionary:
    var owner: Dictionary = {}
    for k in range(islands.size()):
        for c in islands[k]["cells"]:
            owner[int(c)] = k
    var blank := _blank_cells(entries)
    # 1. Between two numbered islands.
    for c in blank:
        var touching: Dictionary = {}
        for nearby in _neighbors(c, n):
            if owner.has(nearby) and int(islands[owner[nearby]]["clues"]) == 1:
                touching[owner[nearby]] = true
        if touching.size() >= 2:
            var area: Array = [c]
            for nearby in _neighbors(c, n):
                if owner.has(nearby) and touching.has(owner[nearby]):
                    area.append(nearby)
            return _found(c, SEA, area,
                str(TranslationServer.translate("Look at row %d, column %d: it touches two different numbered islands. Joining them would break the rule, so it is sea.")) % [c / n + 1, c % n + 1])
    # 2. Beside a finished island.
    for island in islands:
        if int(island["clues"]) != 1 or int(island["cells"].size()) != int(island["number"]):
            continue
        var edge := _open_edge(island["cells"], entries, n)
        if edge.is_empty():
            continue
        var clue: int = int(island["clue"])
        var area: Array = island["cells"].duplicate()
        area.append(int(edge[0]))
        return _found(int(edge[0]), SEA, area,
            str(TranslationServer.translate("Look at the %d in row %d, column %d: its island is complete, so the squares beside it are sea.")) % [int(island["number"]), clue / n + 1, clue % n + 1])
    # 3. An unfinished island with only one open square to grow into.
    for island in islands:
        if int(island["clues"]) != 1 or int(island["cells"].size()) >= int(island["number"]):
            continue
        var edge := _open_edge(island["cells"], entries, n)
        if edge.size() != 1:
            continue
        var clue: int = int(island["clue"])
        var missing: int = int(island["number"]) - int(island["cells"].size())
        var area: Array = island["cells"].duplicate()
        area.append(int(edge[0]))
        var template := "Look at the %d in row %d, column %d: it needs %d more square and only one open square touches it, so that square is island."
        if missing != 1:
            template = "Look at the %d in row %d, column %d: it needs %d more squares and only one open square touches it, so that square is island."
        return _found(int(edge[0]), LAND, area,
            str(TranslationServer.translate(template)) % [int(island["number"]), clue / n + 1, clue % n + 1, missing])
    # 4. A 2x2 block that would otherwise be all sea.
    for c in blank:
        var row: int = c / n
        var col: int = c % n
        for r0 in [row - 1, row]:
            for c0 in [col - 1, col]:
                if r0 < 0 or c0 < 0 or r0 + 1 >= n or c0 + 1 >= n:
                    continue
                var block: Array = [r0 * n + c0, r0 * n + c0 + 1, (r0 + 1) * n + c0, (r0 + 1) * n + c0 + 1]
                var others_sea := true
                for member in block:
                    if member != c and int(entries[member]) != SEA:
                        others_sea = false
                if others_sea:
                    return _found(c, LAND, block,
                        str(TranslationServer.translate("Look at row %d, column %d: the other three squares of its 2×2 block are already sea. Sea here would break the rule, so it is island.")) % [row + 1, col + 1])
    # 5. Out of reach: no numbered island can grow this far, so the square is sea.
    var reach := _reach(level, entries, n)
    for c in blank:
        if not reach.has(c):
            return _found(c, SEA, [c],
                str(TranslationServer.translate("Look at row %d, column %d: no numbered island can grow this far, so it is sea.")) % [c / n + 1, c % n + 1])
    # 6. Exactly enough squares reachable from the island to finish it: all are island.
    for k in range(islands.size()):
        var island: Dictionary = islands[k]
        if int(island["clues"]) != 1 or int(island["cells"].size()) >= int(island["number"]):
            continue
        var need: int = int(island["number"]) - int(island["cells"].size())
        var reached := _reachable(k, islands, owner, entries, n)
        if reached.size() != need:
            continue
        var clue: int = int(island["clue"])
        var area: Array = island["cells"].duplicate()
        area.append_array(reached)
        for c in reached:
            if int(entries[c]) == 0:
                var template := "Look at the %d in row %d, column %d: it needs %d more squares and only %d squares can reach it, so all of them are island."
                if need == 1:
                    template = "Look at the %d in row %d, column %d: it needs %d more square and only %d square can reach it, so that square is island."
                return _found(int(c), LAND, area,
                    str(TranslationServer.translate(template)) % [int(island["number"]), clue / n + 1, clue % n + 1, need, reached.size()])
    # 7. Sea stays connected: a blank square that would cut existing sea in two is sea.
    var sea_cells: Array = []
    for i in range(entries.size()):
        if int(entries[i]) == SEA:
            sea_cells.append(i)
    if not sea_cells.is_empty():
        for c in blank:
            var seen := _sea_reach(int(sea_cells[0]), int(c), entries, n)
            var cut: Array = []
            for p in sea_cells:
                if not seen.has(p):
                    cut.append(p)
            if not cut.is_empty():
                var area: Array = [c]
                area.append_array(cut)
                return _found(c, SEA, area,
                    str(TranslationServer.translate("Look at row %d, column %d: marking it island would cut the sea in two, so it is sea.")) % [c / n + 1, c % n + 1])
    # 8. Every island is finished, so anything left over must be sea.
    for island in islands:
        if int(island["clues"]) != 1 or int(island["cells"].size()) != int(island["number"]):
            return {}
    return _found(int(blank[0]), SEA, [int(blank[0])],
        str(TranslationServer.translate("Every numbered island is complete, so the squares left over are sea.")))


## Fallback nudge: the unfinished island with the fewest open squares. Its reveal is
## one of its squares from the solution, taken nearest its number first.
static func _guide(entries: Array, solution: Array, n: int, islands: Array) -> Dictionary:
    var best := -1
    var best_room := 1 << 30
    for k in range(islands.size()):
        var island: Dictionary = islands[k]
        if int(island["clues"]) != 1 or int(island["cells"].size()) >= int(island["number"]):
            continue
        var room := _open_room(island["cells"], entries, n).size()
        if room < best_room:
            best_room = room
            best = k
    if best < 0:
        return {}
    var island: Dictionary = islands[best]
    var clue: int = int(island["clue"])
    var missing: int = int(island["number"]) - int(island["cells"].size())
    var target := -1
    var seen: Dictionary = {clue: true}
    var pending: Array = [clue]
    while not pending.is_empty() and target < 0:
        var here: int = pending.pop_front()
        if int(entries[here]) == 0:
            target = here
            break
        for nearby in _neighbors(here, n):
            if int(solution[nearby]) == LAND and not seen.has(nearby):
                seen[nearby] = true
                pending.append(nearby)
    if target < 0:
        return {}
    var area: Array = island["cells"].duplicate()
    area.append(target)
    var template := "Look at the %d in row %d, column %d: its island still needs %d more squares. Tap Hint again to see one of them."
    if missing == 1:
        template = "Look at the %d in row %d, column %d: its island still needs %d more square. Tap Hint again to see it."
    return _found(target, LAND, area,
        str(TranslationServer.translate(template)) % [int(island["number"]), clue / n + 1, clue % n + 1, missing])


static func _found(cell: int, value: int, area: Array, text: String) -> Dictionary:
    return {"cell": cell, "value": value, "area": area, "text": text}


## Every land group: its sorted cells, how many numbers it holds, its number and
## the cell of its clue (only meaningful when it holds exactly one).
static func _islands(level: Dictionary, entries: Array, n: int) -> Array:
    var known: Dictionary = {}
    for clue in level["clues"]:
        known[int(clue[0])] = int(clue[1])
    var seen: Dictionary = {}
    var out: Array = []
    for id in range(entries.size()):
        if int(entries[id]) != LAND or seen.has(id):
            continue
        var cells := _group(entries, n, id)
        for c in cells:
            seen[c] = true
        cells.sort()
        var clues := 0
        var clue := -1
        var number := 0
        for c in cells:
            if known.has(c):
                clues += 1
                clue = int(c)
                number = int(known[c])
        out.append({"cells": cells, "clues": clues, "clue": clue, "number": number})
    return out


## Blank squares (value 0) next to a group, sorted and without repeats.
static func _open_edge(cells: Array, entries: Array, n: int) -> Array:
    var found: Dictionary = {}
    for c in cells:
        for nearby in _neighbors(int(c), n):
            if int(entries[nearby]) == 0:
                found[nearby] = true
    var out: Array = found.keys()
    out.sort()
    return out


## Squares reachable from island k through non-sea squares, never entering another
## numbered island. Any island k could still grow into is among them.
static func _reachable(k: int, islands: Array, owner: Dictionary, entries: Array, n: int) -> Array:
    var own: Dictionary = {}
    for c in islands[k]["cells"]:
        own[int(c)] = true
    var seen: Dictionary = own.duplicate()
    var pending: Array = islands[k]["cells"].duplicate()
    var out: Array = []
    while not pending.is_empty():
        var here: int = pending.pop_back()
        for nearby in _neighbors(here, n):
            if seen.has(nearby) or int(entries[nearby]) == SEA:
                continue
            if owner.has(nearby) and int(owner[nearby]) != k and int(islands[owner[nearby]]["clues"]) >= 1:
                continue
            seen[nearby] = true
            pending.append(nearby)
            out.append(nearby)
    out.sort()
    return out


## Squares reachable from origin through squares that are not land and not skip, as a
## set. Mirrors _rule_connect in level_plan.gd: with skip made land, any sea square
## missing from this set would be cut off.
static func _sea_reach(origin: int, skip: int, entries: Array, n: int) -> Dictionary:
    var seen: Dictionary = {origin: true}
    var pending: Array = [origin]
    while not pending.is_empty():
        var here: int = pending.pop_back()
        for nearby in _neighbors(here, n):
            if nearby != skip and int(entries[nearby]) != LAND and not seen.has(nearby):
                seen[nearby] = true
                pending.append(nearby)
    return seen


## Blank squares that could still join a group: every blank square reachable from
## the group's edge through blank squares only, sorted.
static func _open_room(cells: Array, entries: Array, n: int) -> Array:
    var seen: Dictionary = {}
    var pending: Array = _open_edge(cells, entries, n)
    for c in pending:
        seen[c] = true
    var out: Array = []
    while not pending.is_empty():
        var here: int = pending.pop_back()
        out.append(here)
        for nearby in _neighbors(here, n):
            if int(entries[nearby]) == 0 and not seen.has(nearby):
                seen[nearby] = true
                pending.append(nearby)
    out.sort()
    return out


## Squares some numbered island could still reach: a path of non-sea squares from
## its number, no longer than the number's size.
static func _reach(level: Dictionary, entries: Array, n: int) -> Dictionary:
    var out: Dictionary = {}
    for clue in level["clues"]:
        var origin := int(clue[0])
        var limit := int(clue[1]) - 1
        var depth: Dictionary = {origin: 0}
        var pending: Array = [origin]
        while not pending.is_empty():
            var here: int = pending.pop_front()
            out[here] = true
            if int(depth[here]) >= limit:
                continue
            for nearby in _neighbors(here, n):
                if int(entries[nearby]) != SEA and not depth.has(nearby):
                    depth[nearby] = int(depth[here]) + 1
                    pending.append(nearby)
    return out


static func _blank_cells(entries: Array) -> Array:
    var out: Array = []
    for i in range(entries.size()):
        if int(entries[i]) == 0:
            out.append(i)
    return out


static func _group(entries: Array, n: int, origin: int) -> Array:
    var seen: Dictionary = {origin: true}
    var pending: Array = [origin]
    var out: Array = []
    while not pending.is_empty():
        var here: int = pending.pop_back()
        out.append(here)
        for nearby in _neighbors(here, n):
            if int(entries[nearby]) == LAND and not seen.has(nearby):
                seen[nearby] = true
                pending.append(nearby)
    return out


static func _neighbors(index: int, n: int) -> Array:
    var out: Array = []
    if index >= n:
        out.append(index - n)
    if index < n * (n - 1):
        out.append(index + n)
    if index % n > 0:
        out.append(index - 1)
    if index % n < n - 1:
        out.append(index + 1)
    return out
