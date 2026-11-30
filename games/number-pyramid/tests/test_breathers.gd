extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## legal partial placements a bottom-up backtracking search makes over the whole tree
## (no early stop), the same count as tools/levelgen/number-pyramid.py `difficulty()`.
## Board 1 must be among the 3 easiest, and each window 9k-1 .. 9k+1 (k = 1..22, up to
## board 200) must hold a breather: a board scoring below the mean of the four boards
## before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109], [116, 118], [125, 127], [134, 136], [143, 145], [152, 154], [161, 163], [170, 172], [179, 181], [188, 190], [197, 199]]
## Last bottom stone (0..3) each stone's value depends on.
const DEPTH_OF: Array = [0, 1, 2, 3, 1, 2, 3, 2, 3, 3]

var count: int = 0
var errors: int = 0
var nodes: int = 0
var x: Array = [0, 0, 0, 0]
var by_depth: Array = []


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## The ten stones of the pyramid, in the same order as rules.gd values().
func _stones(b: Array) -> Array:
    var x0: int = int(b[0])
    var x1: int = int(b[1])
    var x2: int = int(b[2])
    var x3: int = int(b[3])
    var r1: Array = [x0 + x1, x1 + x2, x2 + x3]
    var r2: Array = [r1[0] + r1[1], r1[1] + r1[2]]
    return [x0, x1, x2, x3, r1[0], r1[1], r1[2], r2[0], r2[1], r2[0] + r2[1]]


func _place(i: int) -> void:
    if i == 4:
        return
    for v in range(1, 10):
        x[i] = v
        var row: Array = _stones(x)
        var ok: bool = true
        for pair in by_depth[i]:
            if row[int(pair[0])] != int(pair[1]):
                ok = false
        if ok:
            nodes += 1
            _place(i + 1)
    x[i] = 0


func _board_nodes(clues: Array) -> int:
    by_depth = []
    for i in range(4):
        by_depth.append([])
    for pair in clues:
        by_depth[DEPTH_OF[int(pair[0])]].append(pair)
    x = [0, 0, 0, 0]
    nodes = 0
    _place(0)
    return nodes


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        out.append(_board_nodes(board["clues"]))
    return out


## A breather at 1-based board `number` (0-based index `b`): 4*score < sum of the four
## boards before it, and score < the board after it.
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
    print("number-pyramid difficulty scores (board: nodes): " + ", ".join(listed))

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
    # Ramp (QA L4): no board is a spike, i.e. harder than max(1.25 * next, next + 1),
    # where next is the maximum score of the five boards after it.
    var spikes: int = 0
    var worst: float = 0.0
    for z in range(Factory.COUNT - 5):
        var next_max: int = 0
        for k in range(z + 1, z + 6):
            next_max = maxi(next_max, int(scores[k]))
        var here: int = int(scores[z])
        if float(here) > maxf(1.25 * next_max, next_max + 1.0):
            spikes += 1
            print("spike: board %d (score %d) before next max %d" % [z + 1, here, next_max])
        if next_max > 0:
            worst = maxf(worst, float(here) / next_max)
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes, worst])
    expect(spikes == 0, "ramp: no board is much harder than the five after it (%d spikes)" % spikes)
    print("number-pyramid breathers found at boards: %s" % str(found))

    print("number-pyramid breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
