extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## search nodes of the full exhaustive solver search (no early stop), the same count as
## tools/levelgen/nurikabe-bay.py `difficulty()`: row-major, land tried before sea, each
## partial board checked by the rules. Board 1 must be among the 3 easiest. Each window
## 9k-1..9k+1 up to board 100 (8-10, 17-19, ..., 98-100) must hold a breather: a board scoring below the
## mean of the up to four boards before it in the same size band, and below the board
## after it.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
    [62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]

var count: int = 0
var errors: int = 0
var side: int = 4
var total: int = 16
var area: int = 0
var sea_total: int = 0
var state: Array = []
var clue_value: Dictionary = {}
var nodes: int = 0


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


## Cells reachable from start through orthogonal steps onto states listed in ok
## (start is always included), as in the generator's flood().
func _flood(start: int, ok: Array) -> Dictionary:
    var seen: Dictionary = {start: true}
    var stack: Array = [start]
    while not stack.is_empty():
        var p: int = stack.pop_back()
        for q in _neighbours(p):
            if not seen.has(q) and ok.has(int(state[q])):
                seen[q] = true
                stack.append(q)
    return seen


## State 1 is sea, 2 is land, 0 is undecided. Mirrors the generator's consistent().
func _consistent(i: int, value: int, sea_count: int) -> bool:
    if value == 1:
        var r: int = i / side
        var c: int = i % side
        for r0 in [r - 1, r]:
            for c0 in [c - 1, c]:
                if r0 >= 0 and r0 < side - 1 and c0 >= 0 and c0 < side - 1:
                    var a: int = r0 * side + c0
                    if state[a] == 1 and state[a + 1] == 1 and state[a + side] == 1 and state[a + side + 1] == 1:
                        return false
        var sea_seen: int = 0
        for q in _flood(i, [0, 1]).keys():
            if int(state[q]) == 1:
                sea_seen += 1
        if sea_seen != sea_count:
            return false
        for clue_cell in clue_value.keys():
            if _flood(int(clue_cell), [0, 2]).size() < int(clue_value[clue_cell]):
                return false
        return true
    var comp: Dictionary = _flood(i, [2])
    var hits: Array = []
    for q in comp.keys():
        if clue_value.has(q):
            hits.append(q)
    if hits.size() > 1:
        return false
    var closed: bool = true
    for cell in comp.keys():
        for q in _neighbours(int(cell)):
            if int(state[q]) == 0:
                closed = false
    if hits.size() == 1:
        var number: int = int(clue_value[hits[0]])
        if comp.size() > number:
            return false
        if closed and comp.size() != number:
            return false
    elif closed:
        return false
    return true


func _search(start: int, sea_count: int, land_count: int) -> void:
    nodes += 1
    var i: int = start
    while i < total and int(state[i]) != 0:
        i += 1
    if i == total:
        return
    for value in [2, 1]:
        if value == 2 and land_count + 1 > area:
            continue
        if value == 1 and sea_count + 1 > sea_total:
            continue
        state[i] = value
        var sea_next: int = sea_count + (1 if value == 1 else 0)
        var land_next: int = land_count + (1 if value == 2 else 0)
        if _consistent(i, value, sea_next):
            _search(i + 1, sea_next, land_next)
        state[i] = 0


func _board_nodes(board: Dictionary) -> int:
    side = int(board["size"])
    total = side * side
    state = []
    for i in range(total):
        state.append(0)
    clue_value = {}
    area = 0
    for entry in board["clues"]:
        var p: int = int(entry[0])
        state[p] = 2
        clue_value[p] = int(entry[1])
        area += int(entry[1])
    sea_total = total - area
    nodes = 0
    _search(0, 0, board["clues"].size())
    return nodes


## A breather at 0-based index b: below the mean of the up to four same-band boards
## before it (4 * score < sum), and below the board after it in the same band.
func _is_breather(scores: Array, sizes: Array, b: int) -> bool:
    if b + 1 >= scores.size() or int(sizes[b + 1]) != int(sizes[b]):
        return false
    var first: int = b
    while first > 0 and int(sizes[first - 1]) == int(sizes[b]) and b - first < 4:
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
    var sizes: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        scores.append(_board_nodes(board))
        sizes.append(int(board["size"]))
    var listed: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listed.append("%d: %d" % [i + 1, scores[i]])
    print("nurikabe-bay difficulty scores (board: nodes): " + ", ".join(listed))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    for i in range(1, sizes.size()):
        expect(int(sizes[i]) >= int(sizes[i - 1]), "board sizes ascend at board %d" % (i + 1))

    var found: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("nurikabe-bay breathers found at boards: %s" % str(found))

    # Ramp (QA checklist L4): no board is a spike against the five boards after it.
    var spikes: int = 0
    var worst: float = 0.0
    for i in range(scores.size() - 5):
        var next: int = 0
        for k in range(i + 1, i + 6):
            next = maxi(next, int(scores[k]))
        var limit: float = maxf(1.25 * float(next), float(next + 1))
        if float(scores[i]) > limit:
            spikes += 1
            print("ramp spike at board %d: %d vs next max %d" % [i + 1, scores[i], next])
        worst = maxf(worst, float(scores[i]) / float(next))
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes, worst])
    expect(spikes == 0, "no ramp spikes (found %d)" % spikes)

    print("nurikabe-bay breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
