extends RefCounted
## Idea tags for Hitori Grove boards (the level plan, checked by tests/test_level_plan.gd).
## An idea is a solving technique a board needs, plus its size and density. Mirrors ideas_of()
## and deduce() in tools/levelgen/hitori-grove.py: keep the two in step.
## A board's techniques are the ones its deduction solver cannot do without: remove one and the
## solver no longer decides every square. Connectivity is part of "core".

const TECHS := ["core", "sandwich", "pair"]
const DENSE_PERCENT := 33
const SPARSE_PERCENT := 30

const IDEA_NAMES := {
    "core": "the basic rule: shaded squares never touch, a white number shades its other copies in its row and column, and the white squares stay connected", # z4: not ui
    "sandwich": "a number between two matching numbers in a line stays white", # z4: not ui
    "pair": "two matching numbers side by side in a line: every other copy in that line is shaded", # z4: not ui
    "size5": "a 5 by 5 board", # z4: not ui
    "size6": "a 6 by 6 board", # z4: not ui
    "size7": "a 7 by 7 board", # z4: not ui
    "dense": "the answer shades at least a third of the squares", # z4: not ui
    "sparse": "the answer shades at most three squares in ten", # z4: not ui
}


## Idea tags used by a board, as an Array of Strings (no duplicates).
static func ideas_in(level: Dictionary) -> Array:
    var n: int = int(level.get("size", 0))
    var nums: Array = level.get("numbers", [])
    if n < 4 or nums.size() != n * n:
        return []
    var full: Variant = _solved(n, nums, TECHS)
    if full == null:
        return []
    var out: Dictionary = {}
    for tech in TECHS:
        var rest: Array = []
        for other in TECHS:
            if other != tech:
                rest.append(other)
        if _solved(n, nums, rest) == null:
            out[tech] = true
    if n == 5 or n == 6 or n == 7:
        out["size%d" % n] = true
    var shaded: int = 0
    for s in full:
        if int(s) == 1:
            shaded += 1
    if shaded * 100 >= DENSE_PERCENT * n * n:
        out["dense"] = true
    if shaded * 100 <= SPARSE_PERCENT * n * n:
        out["sparse"] = true
    return out.keys()


## States after the deduction rules (0 unknown, 1 shaded, 2 white), or null when the
## techniques reach a contradiction or leave a square undecided.
static func _solved(n: int, nums: Array, techs: Array) -> Variant:
    var st: Variant = _deduce(n, nums, techs)
    if st == null:
        return null
    for s in st:
        if int(s) == 0:
            return null
    return st


static func _deduce(n: int, nums: Array, techs: Array) -> Variant:
    var total: int = n * n
    var st: Array = []
    st.resize(total)
    st.fill(0)
    var lines: Array = _lines(n)
    var changed: bool = true
    while changed:
        changed = false
        if techs.has("core"):
            for p in range(total):
                if st[p] == 1:
                    for q in _neighbors(p, n):
                        var r: int = _put(st, q, 2)
                        if r < 0:
                            return null
                        changed = changed or r == 1
                if st[p] == 2:
                    var row_col: Array = []
                    var r0: int = p / n
                    var c0: int = p % n
                    for k in range(n):
                        row_col.append(r0 * n + k)
                        row_col.append(k * n + c0)
                    for q in row_col:
                        if q != p and int(nums[q]) == int(nums[p]):
                            var s: int = _put(st, q, 1)
                            if s < 0:
                                return null
                            changed = changed or s == 1
        if techs.has("sandwich"):
            for line in lines:
                for i in range(line.size() - 2):
                    var a: int = line[i]
                    var b: int = line[i + 1]
                    var z: int = line[i + 2]
                    if int(nums[a]) == int(nums[z]) and int(nums[b]) != int(nums[a]):
                        var s2: int = _put(st, b, 2)
                        if s2 < 0:
                            return null
                        changed = changed or s2 == 1
        if techs.has("pair"):
            for line in lines:
                for i in range(line.size() - 1):
                    var p1: int = line[i]
                    var q1: int = line[i + 1]
                    if int(nums[p1]) == int(nums[q1]):
                        for x in line:
                            if x != p1 and x != q1 and int(nums[x]) == int(nums[p1]):
                                var s3: int = _put(st, x, 1)
                                if s3 < 0:
                                    return null
                                changed = changed or s3 == 1
        if techs.has("core"):
            var whites: Array = []
            for p in range(total):
                if st[p] == 2:
                    whites.append(p)
            if whites.size() >= 2:
                for p in range(total):
                    if st[p] != 0:
                        continue
                    var reach: Dictionary = _reach(n, st, whites[0], p)
                    var cut: bool = false
                    for w in whites:
                        if not reach.has(w):
                            cut = true
                    if cut:
                        var s5: int = _put(st, p, 2)
                        if s5 < 0:
                            return null
                        changed = changed or s5 == 1
                        whites.append(p)
    return st


## 0 when the square already holds v, 1 when it was set, -1 on a contradiction.
static func _put(st: Array, p: int, v: int) -> int:
    if int(st[p]) == v:
        return 0
    if int(st[p]) != 0:
        return -1
    st[p] = v
    return 1


## Squares reachable from `start` through squares that are not shaded and not `blocked`.
static func _reach(n: int, st: Array, start: int, blocked: int) -> Dictionary:
    var seen: Dictionary = {start: true}
    var stack: Array = [start]
    while not stack.is_empty():
        var p: int = stack.pop_back()
        for q in _neighbors(p, n):
            if q != blocked and int(st[q]) != 1 and not seen.has(q):
                seen[q] = true
                stack.append(q)
    return seen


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


## Rows then columns, each as an Array of square indices.
static func _lines(n: int) -> Array:
    var out: Array = []
    for r in range(n):
        var row: Array = []
        for c in range(n):
            row.append(r * n + c)
        out.append(row)
    for c in range(n):
        var col: Array = []
        for r in range(n):
            col.append(r * n + c)
        out.append(col)
    return out
