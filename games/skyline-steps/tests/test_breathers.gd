extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## legal partial placements a row-major backtracking search makes over the whole board
## (no early stop), the same count as tools/levelgen/skyline-steps.py `difficulty()`.
## Board 1 must be among the 3 easiest, and each window 8-10, 17-19, ..., 98-100 (around
## the breathers at 9, 18, ..., 99) must hold a breather: a board scoring below the mean of
## the four boards before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const N: int = 4
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
    [62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]

var checks: int = 0
var failures: int = 0
var grid: Array = []
var givens: Dictionary = {}
var done_at: Array = []
var nodes: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Visible buildings counted from the viewer's end of a sight line.
func _visible(cells: Array) -> int:
    var tallest: int = 0
    var count: int = 0
    for cell in cells:
        var height: int = int(grid[int(cell)])
        if height > tallest:
            tallest = height
            count += 1
    return count


func _place(i: int) -> void:
    if i == N * N:
        return
    var r: int = i / N
    var c: int = i % N
    for v in range(1, N + 1):
        var clash: bool = false
        for k in range(c):
            if grid[r * N + k] == v:
                clash = true
        for k in range(r):
            if grid[k * N + c] == v:
                clash = true
        if clash:
            continue
        if givens.has(i) and int(givens[i]) != v:
            continue
        grid[i] = v
        var ok: bool = true
        for ray in done_at[i]:
            if _visible(ray[0]) != int(ray[1]):
                ok = false
        if not ok:
            grid[i] = 0
            continue
        nodes += 1
        _place(i + 1)
        grid[i] = 0


func _board_nodes(board: Dictionary) -> int:
    var side: Array = board["side"]
    givens = {}
    for pair in board["givens"]:
        givens[int(pair[0])] = int(pair[1])
    # Sight lines as [cells from the viewer, clue], keyed by their last cell in row-major
    # order. Clue 0 is omitted.
    done_at = []
    for i in range(N * N):
        done_at.append([])
    for c in range(N):
        var column_rays: Array = [
            [[c, N + c, 2 * N + c, 3 * N + c], int(side[0][c])],
            [[3 * N + c, 2 * N + c, N + c, c], int(side[1][c])],
        ]
        for ray in column_rays:
            if int(ray[1]) != 0:
                done_at[_last_cell(ray[0])].append(ray)
    for r in range(N):
        var row_rays: Array = [
            [[r * N, r * N + 1, r * N + 2, r * N + 3], int(side[2][r])],
            [[r * N + 3, r * N + 2, r * N + 1, r * N], int(side[3][r])],
        ]
        for ray in row_rays:
            if int(ray[1]) != 0:
                done_at[_last_cell(ray[0])].append(ray)
    grid = []
    for i in range(N * N):
        grid.append(0)
    nodes = 0
    _place(0)
    return nodes


func _last_cell(cells: Array) -> int:
    var last: int = int(cells[0])
    for cell in cells:
        last = maxi(last, int(cell))
    return last


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        out.append(_board_nodes(board))
    return out


## A breather at 1-based board `number` (0-based index `b`): strictly below the mean of
## the four boards before it, and strictly below the board after. Compared as 4*s < sum.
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
    print("skyline-steps difficulty scores (board: nodes): " + ", ".join(listed))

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
    print("skyline-steps breathers found at boards: %s" % str(found))

    print("Breathers: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
