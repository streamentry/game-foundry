extends RefCounted
## Ideas a fixed level uses, computed from its clues and size (DESIGN.md § Level plan).
## An idea is a rule the board's unique solution needs (the solver is run with that rule
## switched off) or a feature of its clues. The solver here is the same search as
## tools/levelgen/takuzu-lab.py solve(), so the generator and the game agree.
## Pure: no UI, no randomness.

const IDEA_NAMES := {
    "identical": "two finished lines may not match",  # z4: not ui
    "size6": "the 6 by 6 board",  # z4: not ui
    "triple": "no three equal tokens in a row",  # z4: not ui
    "corner": "a clue in a corner square",  # z4: not ui
    "centre": "a clue in one of the four centre squares of a 6 by 6 board",  # z4: not ui
    "few_clues": "few starting clues (5 or fewer on 4 by 4, 10 or fewer on 6 by 6)",  # z4: not ui
    "many_clues": "twenty or more starting clues on a 6 by 6 board",  # z4: not ui
    "uniform": "every starting clue has the same token",  # z4: not ui
    "empty_line": "a row or column with no starting clue",  # z4: not ui
    "crowded_line": "five or more starting clues in one row or column of a 6 by 6 board",  # z4: not ui
}

## The order the ideas are listed in. Keys are the same as IDEA_NAMES.
const IDEA_ORDER := [
    "identical", "size6", "triple", "corner", "centre",
    "few_clues", "many_clues", "uniform", "empty_line", "crowded_line",
]


## Idea tags a level uses, in IDEA_ORDER. level needs "size" and "givens" (blank = -1).
static func ideas_in(level: Dictionary) -> Array:
    var n: int = int(level["size"])
    var givens: Array = level["givens"]
    var tags: Dictionary = {}
    var total := 0
    var values := {}
    var row_counts: Array = []
    var col_counts: Array = []
    for i in range(n):
        row_counts.append(0)
        col_counts.append(0)
    var last := n - 1
    for r in range(n):
        for c in range(n):
            var v: int = int(givens[r][c])
            if v == -1:
                continue
            total += 1
            values[v] = true
            row_counts[r] += 1
            col_counts[c] += 1
            if (r == 0 or r == last) and (c == 0 or c == last):
                tags["corner"] = true
            if n == 6 and (r == 2 or r == 3) and (c == 2 or c == 3):
                tags["centre"] = true

    if solve(givens, true, false, 2)["count"] != 1:
        tags["identical"] = true
    if n == 6:
        tags["size6"] = true
        if solve(givens, false, true, 2)["count"] != 1:
            tags["triple"] = true
    if total <= (5 if n == 4 else 10):
        tags["few_clues"] = true
    if n == 6 and total >= 20:
        tags["many_clues"] = true
    if total >= 2 and values.size() == 1:
        tags["uniform"] = true
    if total > 0 and (row_counts.has(0) or col_counts.has(0)):
        tags["empty_line"] = true
    if n == 6 and (row_counts.max() >= 5 or col_counts.max() >= 5):
        tags["crowded_line"] = true

    var out: Array = []
    for tag in IDEA_ORDER:
        if tags.has(tag):
            out.append(tag)
    return out


## Row placements made by a full search (limit 0) or until limit solutions are found.
## The breather rule uses this as the board's solver effort.
static func effort(givens: Array) -> int:
    return int(solve(givens, true, true, 0)["nodes"])


## Solutions and row placements of a row-by-row search. triple and identical switch
## the no-three and no-identical rules on or off. Returns {"count": int, "nodes": int}.
static func solve(givens: Array, triple: bool, identical: bool, limit: int) -> Dictionary:
    var n: int = givens.size()
    var half: int = n / 2
    var patterns: Array = _row_patterns(n, triple)
    var choices: Array = []
    for r in range(n):
        var allowed: Array = []
        for pattern in patterns:
            if _fits_clues(pattern, givens[r]):
                allowed.append(pattern)
        if allowed.is_empty():
            return {"count": 0, "nodes": 0}
        choices.append(allowed)
    var state := {"count": 0, "nodes": 0, "limit": limit, "used": {}, "cols": []}
    for c in range(n):
        state["cols"].append([])
    _dfs(0, n, half, triple, identical, choices, state)
    return {"count": state["count"], "nodes": state["nodes"]}


static func _dfs(r: int, n: int, half: int, triple: bool, identical: bool,
        choices: Array, state: Dictionary) -> void:
    if r == n:
        if identical and _columns_repeat(state["cols"]):
            return
        state["count"] += 1
        return
    for pattern in choices[r]:
        var key := str(pattern)
        if identical and state["used"].has(key):
            continue
        if not _columns_ok(state["cols"], pattern, half, triple):
            continue
        state["nodes"] += 1
        state["used"][key] = true
        for c in range(n):
            state["cols"][c].append(pattern[c])
        _dfs(r + 1, n, half, triple, identical, choices, state)
        for c in range(n):
            state["cols"][c].pop_back()
        state["used"].erase(key)
        if state["limit"] > 0 and state["count"] >= state["limit"]:
            return


static func _row_patterns(n: int, triple: bool) -> Array:
    var rows: Array = []
    for mask in range(1 << n):
        var row: Array = []
        var zeros := 0
        for c in range(n):
            var bit: int = (mask >> (n - 1 - c)) & 1
            row.append(bit)
            if bit == 0:
                zeros += 1
        if zeros != n / 2:
            continue
        if triple and _has_triple(row):
            continue
        rows.append(row)
    return rows


static func _fits_clues(pattern: Array, row: Array) -> bool:
    for c in range(pattern.size()):
        var g: int = int(row[c])
        if g != -1 and g != int(pattern[c]):
            return false
    return true


static func _columns_ok(cols: Array, pattern: Array, half: int, triple: bool) -> bool:
    for c in range(cols.size()):
        var line: Array = cols[c].duplicate()
        line.append(pattern[c])
        if not _line_ok(line, half, triple):
            return false
    return true


static func _line_ok(line: Array, half: int, triple: bool) -> bool:
    var zeros := 0
    for v in line:
        if int(v) == 0:
            zeros += 1
    if zeros > half or line.size() - zeros > half:
        return false
    return not (triple and _has_triple(line))


static func _has_triple(line: Array) -> bool:
    for i in range(line.size() - 2):
        if line[i] == line[i + 1] and line[i] == line[i + 2]:
            return true
    return false


static func _columns_repeat(cols: Array) -> bool:
    var seen := {}
    for col in cols:
        var key := str(col)
        if seen.has(key):
            return true
        seen[key] = true
    return false
