extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## nodes a backtracking search visits over the whole tube space (one node per call, no
## early stop), the same count as tools/levelgen/thermometer-studio.py `difficulty()`.
## Board 1 must be among the 3 easiest, and each window 8-10, 17-19, ..., 98-100 (around
## boards 9, 18, ..., 99) must hold a breather: a board scoring below the mean of the four
## boards before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const SIZE: int = 4
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
	[62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]

var count: int = 0
var errors: int = 0
var tubes: Array = []
var rows: Array = []
var cols: Array = []
var state: Array = []
var nodes: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _search(index: int) -> void:
    nodes += 1
    var r_now: Array = [0, 0, 0, 0]
    var c_now: Array = [0, 0, 0, 0]
    for t in range(index):
        for k in range(int(state[t])):
            var cell: int = int(tubes[t][k])
            r_now[cell / SIZE] += 1
            c_now[cell % SIZE] += 1
    for i in range(SIZE):
        if int(r_now[i]) > int(rows[i]) or int(c_now[i]) > int(cols[i]):
            return
    if index == tubes.size():
        return
    for fill in range(3):
        state[index] = fill
        _search(index + 1)
    state[index] = 0


func _board_nodes(board: Dictionary) -> int:
    tubes = board["tubes"]
    rows = board["rows"]
    cols = board["cols"]
    state = []
    for _t in range(tubes.size()):
        state.append(0)
    nodes = 0
    _search(0)
    return nodes


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        out.append(_board_nodes(board))
    return out


## A breather at 0-based index `b`: strictly below the mean of the four boards before it,
## and strictly below the board after it. Compared as 4*s < sum.
func _is_breather(scores: Array, b: int) -> bool:
    if b < 4 or b + 1 >= scores.size():
        return false
    var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
    return 4 * int(scores[b]) < before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = _scores()
    var listed: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listed.append("%d: %d" % [i + 1, scores[i]])
    print("thermometer-studio difficulty scores (board: nodes): " + ", ".join(listed))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var found: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("thermometer-studio breathers found at boards: %s" % str(found))

    # L4 ramp: no board is a spike. Board i (1-based) with five boards after it is a spike when
    # its score exceeds max(1.25 * next, next + 1), next = the max score of the five after it.
    var spikes: int = 0
    var worst_ratio: float = 0.0
    for i in range(scores.size() - 5):
        var next: int = 0
        for k in range(i + 1, i + 6):
            next = maxi(next, int(scores[k]))
        var score: int = int(scores[i])
        if float(score) > maxf(1.25 * next, float(next + 1)):
            spikes += 1
            push_error("FAIL: board %d is a spike (score %d, next five max %d)" % [i + 1, score, next])
        if next > 0:
            worst_ratio = maxf(worst_ratio, float(score) / float(next))
    expect(spikes == 0, "no difficulty spike: %d boards are much harder than the next five" % spikes)
    print("thermometer-studio ramp spikes=%d worst_ratio=%.2f" % [spikes, worst_ratio])

    print("thermometer-studio breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
