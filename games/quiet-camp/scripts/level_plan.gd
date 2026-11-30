extends RefCounted
## Idea tags for Quiet Camp boards (the level plan, checked by tests/test_level_plan.gd).
## An idea is a solving technique a board needs, or a property of the board: its size, its tree
## count, or a row or column that must hold two tents. Mirrors tags_of() and deduce() in
## tools/levelgen/quiet-camp.py: keep the two in step.
## A board's techniques are the ones its deduction solver cannot do without: remove one and the
## solver no longer decides every square. Every rule is sound, so a decided board has exactly
## the tents of its unique solution.

const TECHS := ["core", "fill", "reserve"]

const IDEA_NAMES := {
    "core": "the basic rule: tents never touch, a tree with one open neighbour takes its tent, and a finished row or column is all grass", # z4: not ui
    "fill": "a row or column needs as many tents as it has open squares, so every open square takes one", # z4: not ui
    "reserve": "a tree whose open squares all lie in one row or column that needs one more tent, so the rest of that line is grass", # z4: not ui
    "double": "a row or column that must hold two tents", # z4: not ui
    "size6": "a 6 by 6 clearing", # z4: not ui
    "size7": "a 7 by 7 clearing", # z4: not ui
    "trees4": "four or more trees", # z4: not ui
    "trees5": "five or more trees", # z4: not ui
    "trees6": "six or more trees", # z4: not ui
    "trees7": "seven trees", # z4: not ui
}


## Idea tags used by a board, as an Array of Strings (no duplicates).
static func ideas_in(level: Dictionary) -> Array:
    var n: int = int(level.get("size", 0))
    var trees: Array = level.get("trees", [])
    var rows: Array = level.get("rows", [])
    var cols: Array = level.get("cols", [])
    if n < 5 or n > 7 or rows.size() != n or cols.size() != n:
        return []
    if _solved(n, trees, rows, cols, TECHS) == null:
        return []
    var out: Dictionary = {}
    for tech in TECHS:
        var rest: Array = []
        for other in TECHS:
            if other != tech:
                rest.append(other)
        if _solved(n, trees, rows, cols, rest) == null:
            out[tech] = true
    for value in rows:
        if int(value) >= 2:
            out["double"] = true
    for value in cols:
        if int(value) >= 2:
            out["double"] = true
    if n >= 6:
        out["size%d" % n] = true
    for k in [4, 5, 6, 7]:
        if trees.size() >= k:
            out["trees%d" % k] = true
    return out.keys()


## Cell states after the rules (0 open, 1 tent, 2 grass, 3 tree), or null when the techniques
## reach a contradiction or leave a square open or a count unmet.
static func _solved(n: int, trees: Array, rows: Array, cols: Array, techs: Array) -> Variant:
    var st: Variant = _deduce(n, trees, rows, cols, techs)
    if st == null:
        return null
    for s in st:
        if int(s) == 0:
            return null
    return st


static func _deduce(n: int, trees: Array, rows: Array, cols: Array, techs: Array) -> Variant:
    var total: int = n * n
    var st: Array = []
    st.resize(total)
    st.fill(0)
    var sorted_trees: Array = []
    for t in trees:
        st[int(t)] = 3
        sorted_trees.append(int(t))
    sorted_trees.sort()
    var need_r: Array = []
    var need_c: Array = []
    for v in rows:
        need_r.append(int(v))
    for v in cols:
        need_c.append(int(v))
    var changed: bool = true
    while changed:
        changed = false
        if techs.has("core"):
            for i in range(total):
                if int(st[i]) == 1:
                    for q in _all_neighbors(n, i):
                        if int(st[q]) == 3:
                            continue
                        if int(st[q]) == 1:
                            return null
                        var r: int = _put(st, need_r, need_c, n, q, 2)
                        if r < 0:
                            return null
                        changed = changed or r == 1
            for t in sorted_trees:
                if _covered(st, n, t):
                    continue
                var cs: Array = _open_cands(st, need_r, need_c, n, t)
                if cs.is_empty():
                    return null
                if cs.size() == 1:
                    var r1: int = _put(st, need_r, need_c, n, int(cs[0]), 1)
                    if r1 < 0:
                        return null
                    changed = changed or r1 == 1
            for li in range(2 * n):
                var need: int = int(need_r[li]) if li < n else int(need_c[li - n])
                if need == 0:
                    for q in _line(n, li):
                        if int(st[q]) == 0:
                            changed = changed or _put(st, need_r, need_c, n, q, 2) == 1
        if techs.has("fill"):
            for li in range(2 * n):
                var need_f: int = int(need_r[li]) if li < n else int(need_c[li - n])
                var unknown: Array = []
                for q in _line(n, li):
                    if int(st[q]) == 0:
                        unknown.append(q)
                if need_f > 0 and need_f == unknown.size():
                    for q in unknown:
                        var r2: int = _put(st, need_r, need_c, n, q, 1)
                        if r2 < 0:
                            return null
                        changed = changed or r2 == 1
        if techs.has("reserve"):
            for t in sorted_trees:
                if _covered(st, n, t):
                    continue
                var cands: Array = _open_cands(st, need_r, need_c, n, t)
                if cands.is_empty():
                    continue
                var same_row: bool = true
                var same_col: bool = true
                for q in cands:
                    same_row = same_row and int(q) / n == int(cands[0]) / n
                    same_col = same_col and int(q) % n == int(cands[0]) % n
                if same_row and need_r[int(cands[0]) / n] == 1:
                    for q in _line(n, int(cands[0]) / n):
                        if int(st[q]) == 0 and not cands.has(q):
                            changed = changed or _put(st, need_r, need_c, n, q, 2) == 1
                if same_col and need_c[int(cands[0]) % n] == 1:
                    for q in _line(n, n + int(cands[0]) % n):
                        if int(st[q]) == 0 and not cands.has(q):
                            changed = changed or _put(st, need_r, need_c, n, q, 2) == 1
    for s in st:
        if int(s) == 0:
            return null
    for v in need_r:
        if int(v) != 0:
            return null
    for v in need_c:
        if int(v) != 0:
            return null
    return st


## 0 when the square already holds v, 1 when it was set, -1 on a contradiction.
static func _put(st: Array, need_r: Array, need_c: Array, n: int, p: int, v: int) -> int:
    if int(st[p]) == v:
        return 0
    if int(st[p]) != 0:
        return -1
    if v == 1:
        var r: int = p / n
        var c: int = p % n
        if int(need_r[r]) <= 0 or int(need_c[c]) <= 0:
            return -1
        need_r[r] = int(need_r[r]) - 1
        need_c[c] = int(need_c[c]) - 1
    st[p] = v
    return 1


static func _open_cands(st: Array, need_r: Array, need_c: Array, n: int, t: int) -> Array:
    var out: Array = []
    for q in _neighbors(n, t):
        if int(st[q]) == 0 and int(need_r[q / n]) > 0 and int(need_c[q % n]) > 0:
            out.append(q)
    return out


static func _covered(st: Array, n: int, t: int) -> bool:
    for q in _neighbors(n, t):
        if int(st[q]) == 1:
            return true
    return false


## Orthogonal neighbours, as in tent_rules.gd.
static func _neighbors(n: int, p: int) -> Array:
    var r: int = p / n
    var c: int = p % n
    var out: Array = []
    if r > 0:
        out.append(p - n)
    if r < n - 1:
        out.append(p + n)
    if c > 0:
        out.append(p - 1)
    if c < n - 1:
        out.append(p + 1)
    return out


## All eight neighbours of a square.
static func _all_neighbors(n: int, p: int) -> Array:
    var r: int = p / n
    var c: int = p % n
    var out: Array = []
    for dr in [-1, 0, 1]:
        for dc in [-1, 0, 1]:
            if (dr != 0 or dc != 0) and r + dr >= 0 and r + dr < n and c + dc >= 0 and c + dc < n:
                out.append((r + dr) * n + c + dc)
    return out


## Rows 0..n-1, then columns 0..n-1, each as an Array of square indices.
static func _line(n: int, li: int) -> Array:
    var out: Array = []
    if li < n:
        for c in range(n):
            out.append(li * n + c)
    else:
        var col: int = li - n
        for r in range(n):
            out.append(r * n + col)
    return out
