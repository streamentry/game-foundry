extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## legal partial placements a row-major backtracking search makes over the whole board
## (no early stop), the same count as tools/levelgen/cage-hearth.py `difficulty()`.
## Board 1 must be among the 3 easiest, and each window 9k-1 .. 9k+1 (k = 1 .. COUNT/9:
## 8-10, 17-19, ..., 125-127 for 130 boards) must hold a breather: a board scoring below
## the mean of the four boards before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const N: int = 4

var count: int = 0
var errors: int = 0
var grid: Array = []
var nodes: int = 0
var done_at: Array = []


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## True when a completed cage holds: its cells are read in list order, as in rules.gd.
func _cage_ok(cage: Dictionary) -> bool:
    var nums: Array = []
    for cell in cage["cells"]:
        nums.append(grid[int(cell)])
    var target: int = int(cage["target"])
    var op: String = str(cage["op"])
    if op == "=":
        return nums[0] == target
    if op == "+":
        var total: int = 0
        for v in nums:
            total += int(v)
        return total == target
    if op == "×":
        var product: int = 1
        for v in nums:
            product *= int(v)
        return product == target
    if op == "−":
        return absi(int(nums[0]) - int(nums[1])) == target
    var big: int = maxi(int(nums[0]), int(nums[1]))
    var small: int = mini(int(nums[0]), int(nums[1]))
    return big % small == 0 and big / small == target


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
        grid[i] = v
        var ok: bool = true
        for cage in done_at[i]:
            if not _cage_ok(cage):
                ok = false
        if not ok:
            grid[i] = 0
            continue
        nodes += 1
        _place(i + 1)
        grid[i] = 0


func _board_nodes(cages: Array) -> int:
    done_at = []
    for i in range(N * N):
        done_at.append([])
    for cage in cages:
        var last: int = 0
        for cell in cage["cells"]:
            last = maxi(last, int(cell))
        done_at[last].append(cage)
    grid = []
    for i in range(N * N):
        grid.append(0)
    nodes = 0
    _place(0)
    return nodes


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        out.append(_board_nodes(board["cages"]))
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
    print("cage-hearth difficulty scores (board: nodes): " + ", ".join(listed))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var windows: Array = []
    for k in range(1, floori(float(Factory.COUNT) / 9.0) + 1):
        windows.append([9 * k - 1, 9 * k + 1])
    var found: Array = []
    for window in windows:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("cage-hearth breathers found at boards: %s" % str(found))

    print("cage-hearth breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
