extends RefCounted
## Multi-pair Numberlink, full coverage. Each pair of matching endpoints (colour 1..k)
## is joined by one route of orthogonal steps; every square is covered; a route is
## induced (it touches itself only along its own steps); routes never share squares.
## Boards are square, MIN_SIZE to MAX_SIZE cells on a side, indexed row * n + col.
## Between 2 and MAX_PAIRS pairs.

const MIN_SIZE: int = 4
const MAX_SIZE: int = 7
const MAX_PAIRS: int = 5

static func side(level: Dictionary) -> int:
    return int(level.get("size", -1))

static func pair_count(level: Dictionary) -> int:
    return int(level["endpoints"].size()) / 2

static func endpoint_map(level: Dictionary) -> Dictionary:
    var map: Dictionary = {}
    for pair in level["endpoints"]:
        map[int(pair[0])] = int(pair[1])
    return map

static func blank(level: Dictionary) -> Array:
    var out: Array = []
    out.resize(side(level) * side(level))
    out.fill(0)
    for pair in level["endpoints"]:
        out[int(pair[0])] = int(pair[1])
    return out

static func valid_level(level: Dictionary) -> bool:
    var n: int = side(level)
    if n < MIN_SIZE or n > MAX_SIZE or typeof(level.get("endpoints")) != TYPE_ARRAY:
        return false
    var endpoints: Array = level["endpoints"]
    var k: int = endpoints.size() / 2
    if endpoints.size() % 2 != 0 or k < 2 or k > MAX_PAIRS:
        return false
    var used: Dictionary = {}
    var totals: Dictionary = {}
    for colour in range(1, k + 1):
        totals[colour] = 0
    for pair in endpoints:
        if typeof(pair) != TYPE_ARRAY or pair.size() != 2:
            return false
        var p: int = int(pair[0])
        var colour: int = int(pair[1])
        if p < 0 or p >= n * n or not totals.has(colour) or used.has(p):
            return false
        used[p] = true
        totals[colour] += 1
    for colour in totals:
        if totals[colour] != 2:
            return false
    return true

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var n: int = side(level)
    if typeof(raw) != TYPE_ARRAY or raw.size() != n * n:
        return false
    var top: float = float(pair_count(level))
    for item in raw:
        if typeof(item) not in [TYPE_INT, TYPE_FLOAT]:
            return false
        var v: float = float(item)
        if not is_finite(v) or floorf(v) != v or v < 0.0 or v > top:
            return false
    for p in endpoint_map(level):
        if int(raw[p]) != int(endpoint_map(level)[p]):
            return false
    return true

static func neighbors(index: int, n: int) -> Array:
    var out: Array = []
    if index >= n: out.append(index - n)
    if index < n * (n - 1): out.append(index + n)
    if index % n > 0: out.append(index - 1)
    if index % n < n - 1: out.append(index + 1)
    return out

static func _side_of(entries: Array) -> int:
    return int(round(sqrt(float(entries.size()))))

static func _degree(entries: Array, index: int) -> int:
    var degree: int = 0
    for other in neighbors(index, _side_of(entries)):
        if int(entries[other]) == int(entries[index]):
            degree += 1
    return degree

## One colour is a single induced route from its own two endpoints.
static func _is_single_route(entries: Array, fixed: Dictionary, color: int) -> bool:
    var n: int = _side_of(entries)
    var source: int = -1
    var expected_count: int = 0
    for index in range(entries.size()):
        if int(entries[index]) != color:
            continue
        expected_count += 1
        var required: int = 1 if int(fixed.get(index, 0)) == color else 2
        if _degree(entries, index) != required:
            return false
        if source < 0:
            source = index
    if source < 0:
        return false
    var seen: Dictionary = {}
    var stack: Array = [source]
    while not stack.is_empty():
        var here: int = int(stack.pop_back())
        if seen.has(here): continue
        seen[here] = true
        for next in neighbors(here, n):
            if int(entries[next]) == color and not seen.has(next):
                stack.append(next)
    return seen.size() == expected_count

static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries):
        return false
    for value in entries:
        if int(value) == 0:
            return false
    var fixed: Dictionary = endpoint_map(level)
    for colour in range(1, pair_count(level) + 1):
        if not _is_single_route(entries, fixed, colour):
            return false
    return true

## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))

static func status(level: Dictionary, entries: Array) -> String:
    if complete(level, entries):
        return _t("All %d pairs joined, every square covered. Solved!") % pair_count(level)
    var known: Dictionary = endpoint_map(level)
    for index in range(entries.size()):
        if int(entries[index]) == 0:
            continue
        if _degree(entries, index) > (1 if known.has(index) else 2):
            return _t("A route branches or loops back into an endpoint. Clear a square.")
    return _t("Join each pair with one route. Cover every square without branches.")

## Read-only queries for feedback (motion and conflict colour). They never change
## what counts as a solution; `complete` and `status` remain the only verdicts.
static func branches_at(level: Dictionary, entries: Array, index: int) -> bool:
    if index < 0 or index >= entries.size() or int(entries[index]) == 0:
        return false
    return _degree(entries, index) > (1 if endpoint_map(level).has(index) else 2)

static func route_complete(level: Dictionary, entries: Array, color: int) -> bool:
    if not valid_entries(level, entries):
        return false
    return _is_single_route(entries, endpoint_map(level), color)

## How many pairs are currently joined by a complete single route (0 to pair_count).
static func joined_count(level: Dictionary, entries: Array) -> int:
    var count: int = 0
    for colour in range(1, pair_count(level) + 1):
        if route_complete(level, entries, colour):
            count += 1
    return count

## Exhaustive count of full-coverage solutions, stopping at `limit`.
## Routes are placed pair by pair. Every endpoint is occupied from the start, so no
## route passes another pair's endpoint. A placement continues only when every free
## square is still reachable from an unrouted endpoint (so it can be covered) and
## every unrouted pair can still reach its partner through free squares.
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var n: int = side(level)
    var pairs: Array = []
    var endpoints: Array = level["endpoints"]
    for i in range(0, endpoints.size(), 2):
        pairs.append([int(endpoints[i][0]), int(endpoints[i + 1][0])])
    var used: Array = []
    used.resize(n * n)
    used.fill(false)
    for pair in pairs:
        used[pair[0]] = true
        used[pair[1]] = true
    var search: Dictionary = {"n": n, "pairs": pairs, "used": used,
        "found": 0, "limit": limit}
    if not _prune_ok(search, 0):
        return 0
    _start(search, 0)
    return int(search["found"])

static func _prune_ok(search: Dictionary, next_i: int) -> bool:
    var n: int = int(search["n"])
    var pairs: Array = search["pairs"]
    var used: Array = search["used"]
    var total: int = n * n
    var free_count: int = 0
    for p in range(total):
        if not used[p]:
            free_count += 1
    if free_count == 0:
        return next_i == pairs.size()
    var seen: Dictionary = {}
    var stack: Array = []
    for j in range(next_i, pairs.size()):
        for s in pairs[j]:
            for q in neighbors(int(s), n):
                if not used[q] and not seen.has(q):
                    seen[q] = true
                    stack.append(q)
    while not stack.is_empty():
        var p: int = int(stack.pop_back())
        for q in neighbors(p, n):
            if not used[q] and not seen.has(q):
                seen[q] = true
                stack.append(q)
    if seen.size() != free_count:
        return false
    for j in range(next_i, pairs.size()):
        var a: int = int(pairs[j][0])
        var b: int = int(pairs[j][1])
        var reachable: bool = false
        for q in neighbors(a, n):
            if q == b or (not used[q] and seen.has(q)):
                reachable = true
                break
        if not reachable:
            return false
    return true

static func _start(search: Dictionary, i: int) -> void:
    var a: int = int(search["pairs"][i][0])
    _route(search, i, a, [a], {a: true})

static func _route(search: Dictionary, i: int, head: int, path: Array, inpath: Dictionary) -> void:
    if int(search["found"]) >= int(search["limit"]):
        return
    var n: int = int(search["n"])
    var pairs: Array = search["pairs"]
    var used: Array = search["used"]
    var b: int = int(pairs[i][1])
    for q in neighbors(head, n):
        if int(search["found"]) >= int(search["limit"]):
            return
        if q == b:
            if _touches_other(q, head, inpath, n):
                continue
            path.append(q)
            if i + 1 == pairs.size():
                if _all_used(used):
                    search["found"] = int(search["found"]) + 1
            elif _prune_ok(search, i + 1):
                _start(search, i + 1)
            path.pop_back()
            continue
        if used[q] or _touches_other(q, head, inpath, n):
            continue
        path.append(q)
        inpath[q] = true
        used[q] = true
        _route(search, i, q, path, inpath)
        path.pop_back()
        inpath.erase(q)
        used[q] = false

## True when square q touches a square of this route other than its head.
static func _touches_other(q: int, head: int, inpath: Dictionary, n: int) -> bool:
    for x in neighbors(q, n):
        if x != head and inpath.has(x):
            return true
    return false

## Orthogonally adjacent squares painted with the same non-zero pen, as [a, b, colour]
## with a < b. Each pair appears once, in row-major order (right neighbour, then below).
static func links(level: Dictionary, entries: Array) -> Array:
    var n: int = side(level)
    var out: Array = []
    if n <= 0 or entries.size() != n * n:
        return out
    for a in range(entries.size()):
        var value: int = int(entries[a])
        if value == 0:
            continue
        if a % n < n - 1 and int(entries[a + 1]) == value:
            out.append([a, a + 1, value])
        if a + n < entries.size() and int(entries[a + n]) == value:
            out.append([a, a + n, value])
    return out

static func _all_used(used: Array) -> bool:
    for value in used:
        if not value:
            return false
    return true
