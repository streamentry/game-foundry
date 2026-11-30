extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## legal partial placements a row-major backtracking search makes over the whole board
## (no early stop), the same count as tools/levelgen/kuromasu-windows.py `difficulty()`.
## Board 1 must be among the 3 easiest. Each window 8-10, 17-19, ..., 107-109 (breathers at
## 9, 18, ..., 108) must hold a breather: a board scoring below the mean of the up to four
## boards before it in the same size band, and below the board after it.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
    [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109]]
const DIRS: Array = [[1, 0], [-1, 0], [0, 1], [0, -1]]

var count: int = 0
var errors: int = 0
var side: int = 4
var state: Array = []
var clue_value: Dictionary = {}
var nodes: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Lowest and highest white count a sight line from p can still reach (state 1 is black,
## 2 is white, 0 is open), as in the generator's _line_bounds.
func _line_bounds(p: int, dr: int, dc: int) -> Vector2i:
    var r: int = p / side + dr
    var c: int = p % side + dc
    var low: int = 0
    var high: int = 0
    var open_low: bool = true
    while r >= 0 and r < side and c >= 0 and c < side:
        var s: int = int(state[r * side + c])
        if s == 1:
            break
        high += 1
        if s == 2:
            if open_low:
                low += 1
        else:
            open_low = false
        r += dr
        c += dc
    return Vector2i(low, high)


func _clue_possible(p: int) -> bool:
    var low: int = 1
    var high: int = 1
    for d in DIRS:
        var b: Vector2i = _line_bounds(p, int(d[0]), int(d[1]))
        low += b.x
        high += b.y
    var target: int = int(clue_value[p])
    return low <= target and target <= high


func _has_black_neighbour(i: int) -> bool:
    var r: int = i / side
    var c: int = i % side
    for d in DIRS:
        var rr: int = r + int(d[0])
        var cc: int = c + int(d[1])
        if rr >= 0 and rr < side and cc >= 0 and cc < side and int(state[rr * side + cc]) == 1:
            return true
    return false


func _place(i: int) -> void:
    var j: int = i
    while j < side * side and int(state[j]) != 0:
        j += 1
    if j == side * side:
        return
    for value in [2, 1]:
        if value == 1 and _has_black_neighbour(j):
            continue
        state[j] = value
        var ok: bool = true
        for q in clue_value.keys():
            if (int(q) / side == j / side or int(q) % side == j % side) and not _clue_possible(int(q)):
                ok = false
                break
        if ok:
            nodes += 1
            _place(j + 1)
        state[j] = 0


func _board_nodes(board: Dictionary) -> int:
    side = int(board["size"])
    state = []
    for i in range(side * side):
        state.append(0)
    clue_value = {}
    for entry in board["clues"]:
        var p: int = int(entry[0])
        state[p] = 2
        clue_value[p] = int(entry[1])
    nodes = 0
    var feasible: bool = true
    for q in clue_value.keys():
        if not _clue_possible(int(q)):
            feasible = false
    if feasible:
        _place(0)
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
    var total: int = 0
    for k in range(first, b):
        total += int(scores[k])
    return int(scores[b]) * before_count < total and int(scores[b]) < int(scores[b + 1])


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
    print("kuromasu-windows difficulty scores (board: nodes): " + ", ".join(listed))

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
    print("kuromasu-windows breathers found at boards: %s" % str(found))

    # Ramp (QA checklist L4): board i is a spike when its score exceeds max(1.25 * next,
    # next + 1), where next is the largest score among the five boards after it.
    var ramp_spikes: int = 0
    var worst_ratio: float = 0.0
    for i in range(scores.size() - 5):
        var next_max: int = 0
        for k in range(i + 1, i + 6):
            next_max = maxi(next_max, int(scores[k]))
        var score_i: int = int(scores[i])
        if float(score_i) > maxf(1.25 * float(next_max), float(next_max + 1)):
            ramp_spikes += 1
            worst_ratio = maxf(worst_ratio, float(score_i) / float(maxi(next_max, 1)))
            print("kuromasu-windows ramp spike at board %d: %d vs next max %d" % [i + 1, score_i, next_max])
    print("ramp spikes=%d worst_ratio=%.2f" % [ramp_spikes, worst_ratio])
    expect(ramp_spikes == 0, "no ramp spikes (%d found)" % ramp_spikes)

    print("kuromasu-windows breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
