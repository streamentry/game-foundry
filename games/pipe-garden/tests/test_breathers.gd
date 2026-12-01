extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the rotations to
## solve from its start orientations, plus corner (L) tiles on the route, plus ambiguous
## tiles (two or more orientations that keep every port on the board). It is the same
## formula as tools/levelgen/pipe-garden.py `difficulty()`. Board 1 must be among the 3
## easiest. Board sizes ascend (3x3, then 4x4, then 5x5). Each window 8-10, 17-19, 26-28,
## 35-37, 44-46, 53-55 must hold a breather: a board scoring below the mean of the up to
## four boards before it in the same size band, and below the board after it.
const Factory = preload("res://scripts/level_factory.gd")

const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
	[62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]
const DIRS: Array = [[-1, 0], [0, 1], [1, 0], [0, -1]]

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Port set of a tile in 1-based orientation: U=0, R=1, D=2, L=3, as in rules.gd.
static func _ports(kind: String, orientation: int) -> Array:
    var i: int = orientation - 1
    if kind == "E":
        return [i]
    if kind == "I":
        return [0, 2] if i == 0 else [1, 3]
    return [i, (i + 1) % 4]


static func _on_grid(p: int, d: int, n: int) -> bool:
    var r: int = p / n + int(DIRS[d][0])
    var c: int = p % n + int(DIRS[d][1])
    return r >= 0 and r < n and c >= 0 and c < n


## Difficulty score: rotations + corner tiles + ambiguous tiles, as in pipe-garden.py.
static func _score(board: Dictionary, solution: Array) -> int:
    var n: int = int(board["size"])
    var types: Array = board["types"]
    var initial: Array = board["initial"]
    var score: int = 0
    for p in range(n * n):
        var kind: String = str(types[p])
        if kind == "L":
            score += 1
        var k: int = 2 if kind == "I" else 4
        var turns: int = absi(int(initial[p]) - int(solution[p])) % k
        score += mini(turns, k - turns)
        var legal: int = 0
        for o in range(1, k + 1):
            var fits: bool = true
            for d in _ports(kind, o):
                if not _on_grid(p, int(d), n):
                    fits = false
            if fits:
                legal += 1
        if legal >= 2:
            score += 1
    return score


## A breather at 0-based index b: below the mean of the up to four same-band boards
## before it (4 * score < sum), and below the board after it in the same band.
static func _is_breather(scores: Array, sizes: Array, b: int) -> bool:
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
        scores.append(_score(board, Factory.reference_solution(index)))
        sizes.append(int(board["size"]))
    var listed: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listed.append("%d: %d" % [i + 1, scores[i]])
    print("pipe-garden difficulty scores (board: score): " + ", ".join(listed))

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
    print("pipe-garden breathers found at boards: %s" % str(found))

    print("pipe-garden breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
