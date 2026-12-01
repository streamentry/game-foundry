extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number
## of search nodes a row-by-row solver visits on the whole board, the same count as
## tools/levelgen/star-atlas.py `difficulty()`. Board 1 must be among the 3 easiest,
## and each window around a breather position (9, 18, ..., up to the board count, +-1)
## must hold a breather: a board scoring below the mean of the four boards before it and
## below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const STEP: int = 9

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Search nodes for the rest of the board from `row`, counting each legal star
## placement the solver tries (one star per row, column and region, no touching).
func _nodes(regions: Array, n: int, row: int, cols: int, regs: int, prev: int) -> int:
    if row == n:
        return 0
    var total: int = 0
    for c in range(n):
        if (cols >> c) & 1:
            continue
        if prev >= 0 and absi(prev - c) <= 1:
            continue
        var reg: int = int(regions[row * n + c])
        if (regs >> reg) & 1:
            continue
        total += 1
        total += _nodes(regions, n, row + 1, cols | (1 << c), regs | (1 << reg), c)
    return total


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        out.append(_nodes(board["regions"], int(board["size"]), 0, 0, 0, -1))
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
    print("star-atlas difficulty scores (board: nodes): " + ", ".join(
        PackedStringArray(range(scores.size()).map(func(i): return "%d: %d" % [i + 1, scores[i]]))))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var windows: Array = []
    var centre: int = STEP
    while centre <= scores.size():
        windows.append([centre - 1, mini(centre + 1, scores.size())])
        centre += STEP
    expect(windows.size() == scores.size() / STEP, "%d breather windows for %d boards" % [windows.size(), scores.size()])
    var found: Array = []
    for window in windows:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("star-atlas breathers found at boards: %s" % str(found))

    print("star-atlas breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
