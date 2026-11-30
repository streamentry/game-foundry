extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## legal partial placements a row-major backtracking search makes over the whole board,
## capped at CAP nodes (the same count and cap as tools/levelgen/ripple-rooms.py `difficulty()`).
## Board 1 must be among the 3 easiest, and each window 8-10, 17-19, ..., 98-100 (around
## the breathers at 9, 18, ..., 99) must hold a breather: a board scoring below the mean of
## the four boards before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const N: int = 4
const CAP: int = 5000
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
    [62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]

var count: int = 0
var errors: int = 0
var grid: Array = []
var givens: Dictionary = {}
var room_of: Array = []
var size_of: Array = []
var nodes: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Two equal digits in one row or column conflict when their distance is at most the digit.
func _ripple_clash(p: int, q: int, v: int) -> bool:
    var pr: int = p / N
    var pc: int = p % N
    var qr: int = q / N
    var qc: int = q % N
    if pr == qr:
        return absi(pc - qc) <= v
    if pc == qc:
        return absi(pr - qr) <= v
    return false


func _clash(i: int, v: int) -> bool:
    for q in range(i):
        if int(grid[q]) == v and (int(room_of[q]) == int(room_of[i]) or _ripple_clash(q, i, v)):
            return true
    return false


func _place(i: int) -> void:
    if i == N * N or nodes >= CAP:
        return
    for v in range(1, int(size_of[i]) + 1):
        if _clash(i, v):
            continue
        if givens.has(i) and int(givens[i]) != v:
            continue
        grid[i] = v
        nodes += 1
        _place(i + 1)
        grid[i] = 0
        if nodes >= CAP:
            return


func _board_nodes(board: Dictionary) -> int:
    givens = {}
    for pair in board["givens"]:
        givens[int(pair[0])] = int(pair[1])
    room_of = []
    size_of = []
    for i in range(N * N):
        room_of.append(-1)
        size_of.append(0)
    var rooms: Array = board["rooms"]
    for ri in range(rooms.size()):
        for p in rooms[ri]:
            room_of[int(p)] = ri
            size_of[int(p)] = rooms[ri].size()
    grid = []
    for i in range(N * N):
        grid.append(0)
    nodes = 0
    _place(0)
    return mini(nodes, CAP)


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        out.append(_board_nodes(board))
    return out


## A breather at 0-based index `b`: strictly below the mean of the four boards before it,
## and strictly below the board after. Compared as 4*s < sum.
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
    print("ripple-rooms difficulty scores (board: nodes): " + ", ".join(listed))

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
    print("ripple-rooms breathers found at boards: %s" % str(found))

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
            print("ripple-rooms ramp spike at board %d: %d vs next max %d" % [i + 1, score_i, next_max])
    print("ramp spikes=%d worst_ratio=%.2f" % [ramp_spikes, worst_ratio])
    expect(ramp_spikes == 0, "no ramp spikes (%d found)" % ramp_spikes)

    print("ripple-rooms breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
