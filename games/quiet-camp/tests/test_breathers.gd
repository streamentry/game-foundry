extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## tent placements a tree-by-tree backtracking search makes over the whole board (no early
## stop), the same count as tools/levelgen/quiet-camp.py `difficulty()`. Trees are searched in
## the order the board lists them. Board 1 must be among the 3 easiest. Each window 8-10,
## 17-19, ..., 107-109 (the windows around 9, 18, ..., 108) must hold a breather: a board
## scoring below the mean of the up to four boards before it in the same size band (fewer when
## the band is shorter), and below the board after it.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
    [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109]]
const DIRS: Array = [[-1, 0], [1, 0], [0, -1], [0, 1]]

var count: int = 0
var errors: int = 0
var side: int = 5
var board_rows: Array = []
var board_cols: Array = []
var options: Array = []
var placed: Array = []
var row_used: Array = []
var col_used: Array = []
var nodes: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _touching(a: int, b: int) -> bool:
    return absi(int(a / side) - int(b / side)) <= 1 and absi(a % side - b % side) <= 1


func _search(i: int) -> void:
    if i == options.size():
        return
    for cand in options[i]:
        var blocked: bool = false
        for p in placed:
            if _touching(int(cand), int(p)):
                blocked = true
                break
        if blocked:
            continue
        var r: int = int(cand) / side
        var c: int = int(cand) % side
        if int(row_used[r]) >= int(board_rows[r]) or int(col_used[c]) >= int(board_cols[c]):
            continue
        nodes += 1
        row_used[r] += 1
        col_used[c] += 1
        placed.append(cand)
        _search(i + 1)
        placed.pop_back()
        row_used[r] -= 1
        col_used[c] -= 1


func _board_nodes(board: Dictionary) -> int:
    side = int(board["size"])
    board_rows = board["rows"]
    board_cols = board["cols"]
    var trees: Array = []
    for tree in board["trees"]:
        trees.append(int(tree))
    options = []
    for tree in trees:
        var candidates: Array = []
        var r: int = int(tree) / side
        var c: int = int(tree) % side
        for d in DIRS:
            var rr: int = r + int(d[0])
            var cc: int = c + int(d[1])
            if rr >= 0 and rr < side and cc >= 0 and cc < side:
                var cell: int = rr * side + cc
                if not trees.has(cell):
                    candidates.append(cell)
        if candidates.is_empty():
            return 0
        options.append(candidates)
    row_used = []
    col_used = []
    for i in range(side):
        row_used.append(0)
        col_used.append(0)
    placed = []
    nodes = 0
    _search(0)
    return nodes


## A breather at 0-based index b: below the mean of the up to four same-band boards before it,
## and below the board after it (which must be in the same band).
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
    print("quiet-camp difficulty scores (board: nodes): " + ", ".join(listed))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var found: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("quiet-camp breathers found at boards: %s" % str(found))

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
    print("quiet-camp ramp spikes=%d worst_ratio=%.2f" % [spikes, worst_ratio])

    print("quiet-camp breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
