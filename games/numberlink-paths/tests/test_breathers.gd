extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## search nodes of the exhaustive route solver in tools/levelgen/numberlink-paths.py
## (`difficulty()`); this test runs the same search. Board 1 must be among the 3 easiest.
## Each window 8-10, 16-18, 26-28, 35-37, 44-46, 53-55, 62-64, 71-73, 80-82, 89-91,
## 98-100, 107-109 must hold a breather: a board
## scoring below the mean of the up to four boards before it in the same plan step
## (board size and pair count), and below the board after it. Every board must have
## exactly one solution.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [16, 18], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109]]

var count: int = 0
var errors: int = 0
var side: int = 0
var total: int = 0
var pair_count: int = 0
var pair_a: Array = []
var pair_b: Array = []
var used: Array = []
var nodes: int = 0
var found: int = 0
const LIMIT: int = 2


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _neighbours(p: int) -> Array:
    var out: Array = []
    var r: int = p / side
    var c: int = p % side
    if r > 0:
        out.append(p - side)
    if r < side - 1:
        out.append(p + side)
    if c > 0:
        out.append(p - 1)
    if c < side - 1:
        out.append(p + 1)
    return out


func _prune_ok(next_i: int) -> bool:
    var free_count: int = 0
    for p in range(total):
        if not used[p]:
            free_count += 1
    if free_count == 0:
        return next_i == pair_count
    var seen: Dictionary = {}
    var stack: Array = []
    for j in range(next_i, pair_count):
        for s in [pair_a[j], pair_b[j]]:
            for q in _neighbours(s):
                if not used[q] and not seen.has(q):
                    seen[q] = true
                    stack.append(q)
    while not stack.is_empty():
        var p: int = stack.pop_back()
        for q in _neighbours(p):
            if not used[q] and not seen.has(q):
                seen[q] = true
                stack.append(q)
    if seen.size() != free_count:
        return false
    for j in range(next_i, pair_count):
        var a: int = pair_a[j]
        var b: int = pair_b[j]
        var ok: bool = false
        for q in _neighbours(a):
            if q == b or (not used[q] and seen.has(q)):
                ok = true
                break
        if not ok:
            return false
    return true


## True when a neighbour of q other than head is already on the current route.
func _touches_other(q: int, head: int, in_path: Array) -> bool:
    for x in _neighbours(q):
        if x != head and in_path[x]:
            return true
    return false


func _route(i: int, head: int, in_path: Array) -> void:
    nodes += 1
    if found >= LIMIT:
        return
    var b: int = pair_b[i]
    for q in _neighbours(head):
        if found >= LIMIT:
            return
        if q == b:
            if _touches_other(q, head, in_path):
                continue
            if i + 1 == pair_count:
                if used.count(false) == 0:
                    found += 1
            elif _prune_ok(i + 1):
                var start: int = pair_a[i + 1]
                var fresh: Array = []
                for p in range(total):
                    fresh.append(false)
                fresh[start] = true
                _route(i + 1, start, fresh)
            continue
        if used[q]:
            continue
        if _touches_other(q, head, in_path):
            continue
        in_path[q] = true
        used[q] = true
        _route(i, q, in_path)
        in_path[q] = false
        used[q] = false


## Search nodes and solution count of one board, as tools/levelgen/numberlink-paths.py
## `solve(n, pairs, 2)` returns them.
func _solve(n: int, pairs: Array) -> Vector2i:
    side = n
    total = n * n
    pair_count = pairs.size()
    pair_a = []
    pair_b = []
    used = []
    for p in range(total):
        used.append(false)
    for pr in pairs:
        pair_a.append(int(pr[0]))
        pair_b.append(int(pr[1]))
        used[int(pr[0])] = true
        used[int(pr[1])] = true
    nodes = 0
    found = 0
    if not _prune_ok(0):
        return Vector2i(0, 0)
    var fresh: Array = []
    for p in range(total):
        fresh.append(false)
    fresh[pair_a[0]] = true
    _route(0, pair_a[0], fresh)
    return Vector2i(nodes, found)


func _pairs_of(endpoints: Array) -> Array:
    var pairs: Array = []
    for j in range(endpoints.size() / 2):
        pairs.append([int(endpoints[2 * j][0]), int(endpoints[2 * j + 1][0])])
    return pairs


## A breather at 0-based index b: below the mean of the up to four same-step boards
## before it (4 * score < sum), and below the board after it in the same step.
func _is_breather(scores: Array, keys: Array, b: int) -> bool:
    if b + 1 >= scores.size() or keys[b + 1] != keys[b]:
        return false
    var first: int = b
    while first > 0 and keys[first - 1] == keys[b] and b - first < 4:
        first -= 1
    var before_count: int = b - first
    if before_count <= 0:
        return false
    var sum_before: int = 0
    for k in range(first, b):
        sum_before += int(scores[k])
    return int(scores[b]) * before_count < sum_before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = []
    var keys: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var pairs: Array = _pairs_of(board["endpoints"])
        var result: Vector2i = _solve(n, pairs)
        scores.append(result.x)
        keys.append([n, pairs.size()])
        expect(result.y == 1, "board %d has exactly one solution (found %d)" % [index + 1, result.y])
    var listed: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listed.append("%d: %d" % [i + 1, scores[i]])
    print("numberlink-paths difficulty scores (board: nodes): " + ", ".join(listed))

    for i in range(1, keys.size()):
        var prev: Array = keys[i - 1]
        var cur: Array = keys[i]
        var ascending: bool = int(cur[0]) > int(prev[0]) or (int(cur[0]) == int(prev[0]) and int(cur[1]) >= int(prev[1]))
        expect(ascending, "plan steps ascend at board %d" % (i + 1))

    var ranked: Array = scores.duplicate()
    ranked.sort()
    expect(int(scores[0]) <= int(ranked[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var found_at: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, keys, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found_at.append(hit)
    print("numberlink-paths breathers found at boards: %s" % str(found_at))

    # L4 ramp: no board may be a spike. Board i (1-based, with five boards after it) is a
    # spike when score[i] > max(1.25 * next, next + 1), next = max(score[i+1..i+5]).
    var spikes: Array = []
    var worst_ratio: float = 0.0
    for i in range(scores.size() - 5):
        var next_max: int = 0
        for k in range(1, 6):
            next_max = maxi(next_max, int(scores[i + k]))
        var bound: float = maxf(1.25 * next_max, float(next_max + 1))
        if float(scores[i]) > bound:
            spikes.append(i + 1)
        worst_ratio = maxf(worst_ratio, float(scores[i]) / maxf(1.0, float(next_max)))
    expect(spikes.is_empty(), "no ramp spikes (boards %s)" % str(spikes))
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes.size(), worst_ratio])

    print("numberlink-paths breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
