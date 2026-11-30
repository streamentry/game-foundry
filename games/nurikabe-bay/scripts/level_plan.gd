extends RefCounted
## Idea tags for Nurikabe Bay boards (the level plan, checked by tests/test_level_plan.gd).
## An idea is a solving technique a board needs, or its size and density. Mirrors deduce()
## and ideas_of() in tools/levelgen/nurikabe-bay.py: keep the two in step.
## A board's techniques are the ones its deduction solver cannot do without: remove one and
## the solver no longer decides every square. The rules are sound, so a decided board has
## exactly one solution.

const TECHS := ["core", "between", "reach"]
const BIG_CLUE := 6
const MANY_CLUES := 5
const DENSE_PERCENT := 42
const LINE_LENGTH := 4

const IDEA_NAMES := {
    "core": "the basic island rule: a finished island's neighbours are sea, an island with one open neighbour grows into it, an island whose open squares are exactly the squares it still needs is completed, a 2 by 2 block is never all sea, the sea stays connected, and when every island is finished the rest is sea",  # z4: not ui
    "between": "a square touching two different numbered islands is sea",  # z4: not ui
    "reach": "a square no numbered island can reach within its size is sea",  # z4: not ui
    "ones": "a clue of 1: a one-square island",  # z4: not ui
    "size5": "a 5 by 5 bay",  # z4: not ui
    "size6": "a 6 by 6 bay",  # z4: not ui
    "big": "a clue of 6 or more",  # z4: not ui
    "many": "five or more numbered islands on the bay",  # z4: not ui
    "dense": "the answer is at least 42% island",  # z4: not ui
    "line4": "an island of four or more squares in one straight row or column",  # z4: not ui
}


## Idea tags used by a board, as an Array of Strings (no duplicates).
static func ideas_in(level: Dictionary) -> Array:
    var n: int = int(level.get("size", 0))
    var clues: Dictionary = {}
    for clue in level.get("clues", []):
        clues[int(clue[0])] = int(clue[1])
    if n < 4 or clues.is_empty():
        return []
    var full: Variant = _deduce(n, clues, TECHS)
    if full == null:
        return []
    var out: Dictionary = {}
    for tech in TECHS:
        var rest: Array = []
        for other in TECHS:
            if other != tech:
                rest.append(other)
        if _deduce(n, clues, rest) == null:
            out[tech] = true
    if n >= 5:
        out["size%d" % n] = true
    var biggest: int = 0
    var smallest: int = 1 << 30
    for number in clues.values():
        biggest = maxi(biggest, int(number))
        smallest = mini(smallest, int(number))
    if smallest == 1:
        out["ones"] = true
    if biggest >= BIG_CLUE:
        out["big"] = true
    if clues.size() >= MANY_CLUES:
        out["many"] = true
    var land: int = 0
    for s in full:
        if int(s) == 2:
            land += 1
    if land * 100 >= DENSE_PERCENT * n * n:
        out["dense"] = true
    if _has_long_line(n, full, LINE_LENGTH):
        out["line%d" % LINE_LENGTH] = true
    return out.keys()


## True when an island of at least length squares lies in one row or one column of the
## fully decided board st.
static func _has_long_line(n: int, st: Array, length: int) -> bool:
    for cells in _land_groups(n, st)["groups"]:
        if cells.size() < length:
            continue
        var rows: Dictionary = {}
        var cols: Dictionary = {}
        for c in cells:
            rows[int(c) / n] = true
            cols[int(c) % n] = true
        if rows.size() == 1 or cols.size() == 1:
            return true
    return false


## States after the rules in techs (0 unknown, 1 sea, 2 land), or null when the rules
## reach a contradiction or leave a square undecided.
static func _deduce(n: int, clues: Dictionary, techs: Array) -> Variant:
    var st: Array = []
    st.resize(n * n)
    st.fill(0)
    for p in clues.keys():
        st[int(p)] = 2
    var changed: bool = true
    while changed:
        var before: Array = st.duplicate()
        for tech in TECHS:
            if techs.has(tech) and not _apply(tech, n, clues, st):
                return null
        changed = st != before
    for s in st:
        if int(s) == 0:
            return null
    return st


static func _apply(tech: String, n: int, clues: Dictionary, st: Array) -> bool:
    match tech:
        "core":
            return _rule_core(n, clues, st)
        "between":
            return _rule_between(n, clues, st)
        "reach":
            return _rule_reach(n, clues, st)
    return true


## Sets square p to v. False when it already holds the other value (a contradiction).
static func _put(st: Array, p: int, v: int) -> bool:
    if int(st[p]) == 0:
        st[p] = v
        return true
    return int(st[p]) == v


## The basic island rule: finished islands, single exits, size completion.
static func _rule_core(n: int, clues: Dictionary, st: Array) -> bool:
    return _core_edges(n, clues, st) and _rule_oneway(n, clues, st) and _rule_fill(n, clues, st) \
        and _rule_pool(n, clues, st) and _rule_connect(n, clues, st)


static func _core_edges(n: int, clues: Dictionary, st: Array) -> bool:
    var groups: Array = _land_groups(n, st)["groups"]
    var complete: bool = groups.size() == clues.size()
    for cells in groups:
        var hits: Array = _hits(cells, clues)
        if hits.size() != 1 or cells.size() != int(clues[hits[0]]):
            complete = false
            continue
        for c in cells:
            for q in _neighbors(int(c), n):
                if int(st[q]) == 0 and not _put(st, q, 1):
                    return false
    if complete:
        for p in range(n * n):
            if int(st[p]) == 0 and not _put(st, p, 1):
                return false
    return true


static func _rule_between(n: int, clues: Dictionary, st: Array) -> bool:
    var gid: Array = _land_groups(n, st)["gid"]
    var numbered: Dictionary = {}
    for c in clues.keys():
        numbered[int(gid[int(c)])] = true
    for q in range(n * n):
        if int(st[q]) != 0:
            continue
        var ids: Dictionary = {}
        for x in _neighbors(q, n):
            if int(st[x]) == 2 and numbered.has(int(gid[x])):
                ids[int(gid[x])] = true
        if ids.size() >= 2 and not _put(st, q, 1):
            return false
    return true


static func _rule_oneway(n: int, clues: Dictionary, st: Array) -> bool:
    for cells in _land_groups(n, st)["groups"]:
        var hits: Array = _hits(cells, clues)
        if hits.size() != 1 or cells.size() >= int(clues[hits[0]]):
            continue
        var edge: Dictionary = {}
        for c in cells:
            for q in _neighbors(int(c), n):
                if int(st[q]) == 0:
                    edge[q] = true
        if edge.size() == 1 and not _put(st, int(edge.keys()[0]), 2):
            return false
    return true


static func _rule_pool(n: int, clues: Dictionary, st: Array) -> bool:
    for r in range(n - 1):
        for c in range(n - 1):
            var a: int = r * n + c
            var block: Array = [a, a + 1, a + n, a + n + 1]
            var sea: int = 0
            var blanks: int = 0
            var blank: int = -1
            for x in block:
                var v: int = int(st[x])
                if v == 1:
                    sea += 1
                elif v == 0:
                    blanks += 1
                    blank = x
            if sea == 3 and blanks == 1 and not _put(st, blank, 2):
                return false
    return true


static func _rule_reach(n: int, clues: Dictionary, st: Array) -> bool:
    var reach: Dictionary = {}
    for cell in clues.keys():
        var number: int = int(clues[cell])
        var seen: Dictionary = {int(cell): true}
        var frontier: Array = [int(cell)]
        for _step in range(number - 1):
            var nxt: Array = []
            for x in frontier:
                for q in _neighbors(int(x), n):
                    if not seen.has(q) and int(st[q]) != 1:
                        seen[q] = true
                        nxt.append(q)
            frontier = nxt
        for k in seen.keys():
            reach[k] = true
    for p in range(n * n):
        if int(st[p]) == 0 and not reach.has(p) and not _put(st, p, 1):
            return false
    return true


static func _rule_connect(n: int, clues: Dictionary, st: Array) -> bool:
    var total: int = n * n
    var sea: Array = []
    for p in range(total):
        if int(st[p]) == 1:
            sea.append(p)
    if sea.is_empty():
        return true
    for c in range(total):
        if int(st[c]) != 0:
            continue
        var seen: Dictionary = {int(sea[0]): true}
        var stack: Array = [int(sea[0])]
        while not stack.is_empty():
            var x: int = stack.pop_back()
            for q in _neighbors(x, n):
                if q != c and int(st[q]) != 2 and not seen.has(q):
                    seen[q] = true
                    stack.append(q)
        for p in sea:
            if not seen.has(p):
                if not _put(st, c, 1):
                    return false
                break
    return true


static func _rule_fill(n: int, clues: Dictionary, st: Array) -> bool:
    for cells in _land_groups(n, st)["groups"]:
        var hits: Array = _hits(cells, clues)
        if hits.size() != 1:
            continue
        var need: int = int(clues[hits[0]]) - cells.size()
        if need <= 0:
            continue
        var seen: Dictionary = {}
        var stack: Array = []
        for c in cells:
            for q in _neighbors(int(c), n):
                if int(st[q]) == 0 and not seen.has(q):
                    seen[q] = true
                    stack.append(q)
        while not stack.is_empty():
            var x: int = stack.pop_back()
            for q in _neighbors(x, n):
                if int(st[q]) == 0 and not seen.has(q):
                    seen[q] = true
                    stack.append(q)
        if seen.size() == need:
            for q in seen.keys():
                if not _put(st, int(q), 2):
                    return false
    return true


## Clue cells among cells, as an Array of ints.
static func _hits(cells: Array, clues: Dictionary) -> Array:
    var out: Array = []
    for c in cells:
        if clues.has(int(c)):
            out.append(int(c))
    return out


## Land groups (connected land squares): {"groups": Array of cell arrays, "gid": group id
## per square, -1 for sea and open squares}.
static func _land_groups(n: int, st: Array) -> Dictionary:
    var total: int = n * n
    var gid: Array = []
    gid.resize(total)
    gid.fill(-1)
    var groups: Array = []
    for p in range(total):
        if int(st[p]) != 2 or int(gid[p]) != -1:
            continue
        var cells: Array = []
        var stack: Array = [p]
        gid[p] = groups.size()
        while not stack.is_empty():
            var x: int = stack.pop_back()
            cells.append(x)
            for q in _neighbors(x, n):
                if int(st[q]) == 2 and int(gid[q]) == -1:
                    gid[q] = groups.size()
                    stack.append(q)
        groups.append(cells)
    return {"groups": groups, "gid": gid}


static func _neighbors(p: int, n: int) -> Array:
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
