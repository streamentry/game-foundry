extends RefCounted
## Pure rules for "Big pyramids": 5 or 6 bottom stones, and the player writes on every stone that is not a clue.
## Index: bottom row 0..n-1 left to right, then each row up; the top stone is last. No scene, no state.

const Look = preload("res://scripts/look.gd")

const SIZES := [5, 6]
const MAX_VALUE := 999


static func size_of(level: Dictionary) -> int:
    return int(level.get("size", 0))


static func count(n: int) -> int:
    return n * (n + 1) / 2


static func row_start(n: int, row: int) -> int:
    var start := 0
    for k in range(row):
        start += n - k
    return start


static func row_of(n: int, index: int) -> int:
    var row := 0
    while index >= row_start(n, row) + (n - row):
        row += 1
    return row


## Each upper stone with the two stones directly below it: [top, left, right].
static func triangles(n: int) -> Array:
    var out: Array = []
    for row in range(1, n):
        for j in range(n - row):
            var left := row_start(n, row - 1) + j
            out.append([row_start(n, row) + j, left, left + 1])
    return out


## Printed clues as position -> value. Malformed pairs are skipped, never trusted.
static func clues(level: Dictionary) -> Dictionary:
    var out: Dictionary = {}
    var pairs: Variant = level.get("clues", [])
    if typeof(pairs) != TYPE_ARRAY:
        return out
    for pair in pairs:
        if typeof(pair) == TYPE_ARRAY and pair.size() == 2:
            out[int(pair[0])] = int(pair[1])
    return out


## Every stone, with the clues filled and 0 where the player still has to write.
static func blank(level: Dictionary) -> Array:
    var total := count(size_of(level))
    var out: Array = []
    for i in range(total):
        out.append(0)
    for pos in clues(level):
        if int(pos) >= 0 and int(pos) < total:
            out[int(pos)] = int(clues(level)[pos])
    return out


static func valid_level(level: Dictionary) -> bool:
    var n := size_of(level)
    if not SIZES.has(n) or typeof(level.get("clues")) != TYPE_ARRAY:
        return false
    var total := count(n)
    var seen: Dictionary = {}
    for pair in level["clues"]:
        if typeof(pair) != TYPE_ARRAY or pair.size() != 2 or not _whole(pair[0]) or not _whole(pair[1]):
            return false
        var pos := int(pair[0])
        var value := int(pair[1])
        if pos < 0 or pos >= total or seen.has(pos):
            return false
        if value < 1 or value > MAX_VALUE or (pos < n and value > 9):
            return false
        seen[pos] = true
    return not seen.is_empty()


## Whole numbers only; JSON gives floats such as 3.0, which are accepted.
static func _whole(v: Variant) -> bool:
    if typeof(v) not in [TYPE_INT, TYPE_FLOAT]:
        return false
    var f := float(v)
    return is_finite(f) and floorf(f) == f and absf(f) <= 1.0e9


static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var n := size_of(level)
    if not SIZES.has(n) or typeof(raw) != TYPE_ARRAY or raw.size() != count(n):
        return false
    for i in range(raw.size()):
        if not _whole(raw[i]):
            return false
        var v := float(raw[i])
        if v < 0.0 or v > MAX_VALUE or (i < n and v > 9.0):
            return false
    var printed := clues(level)
    for pos in printed:
        if int(pos) < 0 or int(pos) >= raw.size() or int(raw[int(pos)]) != int(printed[pos]):
            return false
    return true


static func _known(entries: Array, i: int) -> bool:
    return int(entries[i]) > 0


## Triangles whose three stones are all written but do not add up.
static func broken(level: Dictionary, entries: Array) -> Array:
    var out: Array = []
    var n := size_of(level)
    if entries.size() != count(n):
        return out
    for tri in triangles(n):
        var top := int(tri[0])
        var left := int(tri[1])
        var right := int(tri[2])
        if _known(entries, top) and _known(entries, left) and _known(entries, right):
            if int(entries[top]) != int(entries[left]) + int(entries[right]):
                out.append(tri)
    return out


static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries):
        return false
    for i in range(entries.size()):
        if int(entries[i]) < 1:
            return false
    return broken(level, entries).is_empty()


## The next step a player can take from the stones already written, or {} when none is left.
## Tried in order over the whole board: add, take, middle.
static func next_step(level: Dictionary, entries: Array) -> Dictionary:
    var n := size_of(level)
    if not valid_entries(level, entries) or not broken(level, entries).is_empty():
        return {}
    var step := _add_step(n, entries)
    if step.is_empty():
        step = _take_step(n, entries)
    if step.is_empty():
        step = _middle_step(n, entries)
    return step


static func _add_step(n: int, entries: Array) -> Dictionary:
    for tri in triangles(n):
        var top := int(tri[0])
        var left := int(tri[1])
        var right := int(tri[2])
        if _known(entries, top) or not _known(entries, left) or not _known(entries, right):
            continue
        var total := int(entries[left]) + int(entries[right])
        return {"kind": "add", "cell": top, "value": total, "from": [left, right],
            "numbers": [int(entries[left]), int(entries[right]), total]}
    return {}


static func _take_step(n: int, entries: Array) -> Dictionary:
    for tri in triangles(n):
        var top := int(tri[0])
        var left := int(tri[1])
        var right := int(tri[2])
        if not _known(entries, top) or _known(entries, left) == _known(entries, right):
            continue
        var known := left if _known(entries, left) else right
        var cell := right if known == left else left
        var difference := int(entries[top]) - int(entries[known])
        if difference < 1:
            continue
        return {"kind": "take", "cell": cell, "value": difference, "from": [top, known],
            "numbers": [int(entries[top]), int(entries[known]), difference]}
    return {}


## Three neighbours a, b, c in one row: top (two rows up, above b) = a + 2b + c.
static func _middle_step(n: int, entries: Array) -> Dictionary:
    for row in range(0, n - 2):
        for p in range(n - row - 2):
            var a := row_start(n, row) + p
            var b := a + 1
            var c := a + 2
            var top := row_start(n, row + 2) + p
            if _known(entries, b) or not (_known(entries, a) and _known(entries, c) and _known(entries, top)):
                continue
            var rest := int(entries[top]) - int(entries[a]) - int(entries[c])
            if rest < 2 or rest % 2 != 0:
                continue
            var half := rest / 2
            return {"kind": "middle", "cell": b, "value": half, "from": [a, c, top],
                "numbers": [int(entries[top]), int(entries[a]), int(entries[c]), rest, half]}
    return {}


## Runs the three steps until none is left. Only the steps decide; no search.
static func solve(level: Dictionary) -> Dictionary:
    var steps: Array = []
    if not valid_level(level):
        return {"solved": false, "steps": steps}
    var entries := blank(level)
    while true:
        var step := next_step(level, entries)
        if step.is_empty():
            break
        entries[int(step["cell"])] = int(step["value"])
        steps.append(step)
    return {"solved": complete(level, entries), "steps": steps}


## Counts bottom-row digits 1..9 that meet every clue. Independent of next_step.
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var n := size_of(level)
    var printed := clues(level)
    var due: Dictionary = {}
    for pos in printed:
        var leaf := _highest_leaf(n, int(pos))
        if not due.has(leaf):
            due[leaf] = []
        due[leaf].append(int(pos))
    var bottom: Array = blank({"size": n, "clues": []})
    return _count_from(0, n, bottom, due, printed, limit)


## The bottom stone a stone depends on furthest to the right.
static func _highest_leaf(n: int, pos: int) -> int:
    if pos < n:
        return pos
    var row := row_of(n, pos)
    return pos - row_start(n, row) + row


static func _count_from(depth: int, n: int, bottom: Array, due: Dictionary, printed: Dictionary, limit: int) -> int:
    if depth == n:
        return 1
    var total := 0
    for digit in range(1, 10):
        bottom[depth] = digit
        if _due_fit(n, bottom, due.get(depth, []), printed):
            total += _count_from(depth + 1, n, bottom, due, printed, limit)
            if total >= limit:
                break
    bottom[depth] = 0
    return mini(total, limit)


static func _due_fit(n: int, bottom: Array, positions: Array, printed: Dictionary) -> bool:
    if positions.is_empty():
        return true
    var values := _pyramid(n, bottom)
    for pos in positions:
        if values[int(pos)] != int(printed[pos]):
            return false
    return true


static func _pyramid(n: int, bottom: Array) -> Array:
    var vals: Array = bottom.duplicate()
    for row in range(1, n):
        for j in range(n - row):
            var left := row_start(n, row - 1) + j
            vals[row_start(n, row) + j] = int(vals[left]) + int(vals[left + 1])
    return vals


## One press of Hint. A wrong written stone is named first; otherwise the next step, nudged then revealed.
static func hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
    var printed := clues(level)
    if solution.size() != entries.size():
        return _none(Look.t("Every stone is in place."))
    for i in range(entries.size()):
        if int(entries[i]) > 0 and not printed.has(i) and int(entries[i]) != int(solution[i]):
            var text := Look.t("This number does not fit here. Tap it to choose another.")
            return {"kind": "mistake", "cells": [i], "value": int(solution[i]), "area": [i],
                "text": text, "reveal_text": "", "why": text}
    var step := next_step(level, entries)
    if step.is_empty():
        if complete(level, entries):
            return _none(Look.t("Every stone is in place."))
        return _none(Look.t("No next step is shown from these stones. Check the stones you have written."))
    var nudge := _nudge(str(step["kind"]))
    var reveal := _reveal(step)
    var area: Array = step["from"].duplicate()
    area.append(int(step["cell"]))
    return {"kind": "reveal", "cells": [int(step["cell"])], "value": int(step["value"]), "area": area,
        "text": nudge, "reveal_text": reveal, "why": nudge + " " + reveal}


static func _none(text: String) -> Dictionary:
    return {"kind": "none", "cells": [], "value": 0, "area": [], "text": text, "reveal_text": "", "why": text}


static func _nudge(kind: String) -> String:
    match kind:
        "add":
            return Look.t("Two lit stones side by side: what do they add up to?")
        "take":
            return Look.t("The upper lit stone is a sum, and you know one part. What is the other?")
    return Look.t("Take both outer stones from the top one. What is left is the middle stone twice.")


static func _reveal(step: Dictionary) -> String:
    var numbers: Array = step["numbers"]
    match str(step["kind"]):
        "add":
            return Look.t("%d + %d = %d") % numbers
        "take":
            return Look.t("%d − %d = %d") % numbers
    return Look.t("%d − %d − %d = %d, and half of that is %d.") % numbers
