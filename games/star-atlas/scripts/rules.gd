extends RefCounted
## One star per row, column and connected region; no touching in 8 directions.
## A board is square: `size` x `size` cells (5 to 8), `size` regions of `size` cells.

static func side(level: Dictionary) -> int:
    return int(level.get("size", 0))

static func blank(level: Dictionary) -> Array:
    var entries: Array = []
    var total: int = side(level) * side(level)
    entries.resize(total)
    entries.fill(0)
    return entries

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var total: int = side(level) * side(level)
    if total <= 0 or typeof(raw) != TYPE_ARRAY or raw.size() != total:
        return false
    for value in raw:
        if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
            return false
        var number: float = float(value)
        if not is_finite(number) or floorf(number) != number or number < 0.0 or number > 2.0:
            return false
    return true

static func _neighbors(index: int, n: int) -> Array:
    var out: Array = []
    var r: int = int(index / n)
    var c: int = index % n
    for delta in [[-1,0],[1,0],[0,-1],[0,1]]:
        var rr: int = r + int(delta[0])
        var cc: int = c + int(delta[1])
        if rr >= 0 and rr < n and cc >= 0 and cc < n:
            out.append(rr * n + cc)
    return out

static func valid_level(level: Dictionary) -> bool:
    var n: int = side(level)
    if n < 5 or n > 8 or typeof(level.get("regions")) != TYPE_ARRAY or level["regions"].size() != n * n:
        return false
    for value in level["regions"]:
        if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
            return false
        if int(value) < 0 or int(value) >= n:
            return false
    for id in range(n):
        var members: Array = []
        for index in range(n * n):
            if int(level["regions"][index]) == id:
                members.append(index)
        # Standard one-star rules: n connected regions of any size (at least one cell).
        if members.is_empty():
            return false
        var visited: Dictionary = {}
        var stack: Array = [int(members[0])]
        while not stack.is_empty():
            var node: int = stack.pop_back()
            if visited.has(node):
                continue
            visited[node] = true
            for nearby in _neighbors(node, n):
                if int(level["regions"][nearby]) == id and not visited.has(nearby):
                    stack.append(nearby)
        if visited.size() != members.size():
            return false
    return true

## Letter rank per region id, by reading order of each region's first square (row by row,
## top-left first). The region met first is rank 0 (A), the next new region rank 1 (B).
static func region_letter_ranks(level:Dictionary)->Dictionary:
    var firsts:Dictionary={}
    for i in range(level["regions"].size()):
        var rid:int=int(level["regions"][i])
        if not firsts.has(rid):
            firsts[rid]=i
    var ids:Array=firsts.keys()
    ids.sort_custom(func(a, b): return firsts[a] < firsts[b])
    var out:Dictionary={}
    for rank in range(ids.size()):
        out[int(ids[rank])]=rank
    return out

## Region letter (A, B, ...) for a region id, in reading order. Used by the board, hints and labels.
static func region_letter(level:Dictionary, region:int)->String:
    return char(65 + int(region_letter_ranks(level)[region]))

static func stars(entries: Array) -> Array:
    var out: Array = []
    for i in range(entries.size()):
        if int(entries[i]) == 1:
            out.append(i)
    return out

static func touching(a: int, b: int, n: int) -> bool:
    return absi(int(a / n) - int(b / n)) <= 1 and absi(a % n - b % n) <= 1

static func _valid_set(level: Dictionary, selected: Array) -> bool:
    var n: int = side(level)
    var rows: Dictionary = {}
    var cols: Dictionary = {}
    var regions: Dictionary = {}
    for i in range(selected.size()):
        var index: int = int(selected[i])
        var row: int = int(index / n)
        var col: int = index % n
        var region: int = int(level["regions"][index])
        if rows.has(row) or cols.has(col) or regions.has(region):
            return false
        rows[row] = true
        cols[col] = true
        regions[region] = true
        for j in range(i):
            if touching(index, int(selected[j]), n):
                return false
    return true

static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries):
        return false
    var chosen: Array = stars(entries)
    return chosen.size() == side(level) and _valid_set(level, chosen)

## First clashing pair of stars in ascending order (a before b, then by b). The kind
## is "row", "column", "region" or "touch", checked in that priority. {} when none clash.
static func first_clash(level: Dictionary, entries: Array) -> Dictionary:
    var n: int = side(level)
    var chosen: Array = stars(entries)
    for i in range(chosen.size()):
        for j in range(i + 1, chosen.size()):
            var a: int = int(chosen[i])
            var b: int = int(chosen[j])
            var kind: String = _clash_kind(level, a, b, n)
            if kind != "":
                return {"kind": kind, "cells": [a, b]}
    return {}


static func _clash_kind(level: Dictionary, a: int, b: int, n: int) -> String:
    if int(a / n) == int(b / n):
        return "row"
    if a % n == b % n:
        return "column"
    if int(level["regions"][a]) == int(level["regions"][b]):
        return "region"
    if touching(a, b, n):
        return "touch"
    return ""


static func _clash_text(level: Dictionary, clash: Dictionary) -> String:
    var n: int = side(level)
    var cells: Array = clash.get("cells", [])
    if cells.size() != 2:
        return str(TranslationServer.translate("Check: no touching stars, or two in one row, column or region."))
    var a: int = int(cells[0])
    var b: int = int(cells[1])
    match str(clash.get("kind", "")):
        "row":
            return str(TranslationServer.translate("Two stars share row %d.")) % (int(a / n) + 1)
        "column":
            return str(TranslationServer.translate("Two stars share column %d.")) % (a % n + 1)
        "region":
            return str(TranslationServer.translate("Two stars share region %s.")) % str(char(65 + int(level["regions"][a])))
        "touch":
            return str(TranslationServer.translate("Two stars touch (row %d, column %d and row %d, column %d).")) \
                % [int(a / n) + 1, a % n + 1, int(b / n) + 1, b % n + 1]
    return str(TranslationServer.translate("Check: no touching stars, or two in one row, column or region."))


static func status(level: Dictionary, entries: Array) -> String:
    var n: int = side(level)
    var chosen: Array = stars(entries)
    if complete(level, entries):
        return str(TranslationServer.translate("%d stars, one per row, column and region. Beautiful.")) % n
    if chosen.size() > n:
        return str(TranslationServer.translate("There are too many stars. Only %d are needed.")) % n
    if not _valid_set(level, chosen):
        return _clash_text(level, first_clash(level, entries))
    return ""  # the progress line already gives the count; the rule is on screen above

static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var solutions: Dictionary = {"count": 0}
    _search(level, 0, [], solutions, limit)
    return int(solutions["count"])

static func _search(level: Dictionary, row: int, placed: Array,
        solutions: Dictionary, limit: int) -> void:
    var n: int = side(level)
    if int(solutions["count"]) >= limit:
        return
    if row == n:
        if placed.size() == n and _valid_set(level, placed):
            solutions["count"] = int(solutions["count"]) + 1
        return
    for col in range(n):
        var index: int = row * n + col
        var next: Array = placed.duplicate()
        next.append(index)
        if _valid_set(level, next):
            _search(level, row + 1, next, solutions, limit)
            if int(solutions["count"]) >= limit:
                return
