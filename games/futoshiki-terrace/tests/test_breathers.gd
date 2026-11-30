extends SceneTree
## Breather guard: the journey order must match tools/levelgen/futoshiki-terrace.py.
## Difficulty = backtracking search nodes over the whole board (row-major cells,
## digits 1..4 in order, every node counted). Board 1 must be among the 3 easiest,
## and each window 8-10, 17-19, ..., 98-100 needs a breather: a board whose score is
## below the average of the 4 boards before it and below the next board.
const Factory = preload("res://scripts/level_factory.gd")
const BREATHER_BOARDS: Array = [9, 18, 27, 36, 45, 54, 63, 72, 81, 90, 99]  # 1-based
const N: int = 4
var count: int = 0
var errors: int = 0

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

func effort(level: Dictionary) -> int:
    var givens: Dictionary = {}
    for g in level["givens"]:
        givens[int(g[0])] = int(g[1])
    # each inequality is checked when its later cell is placed
    var later: Dictionary = {}
    for q in level["inequalities"]:
        var a: int = int(q[0])
        var b: int = int(q[1])
        var hi: int = max(a, b)
        if not later.has(hi):
            later[hi] = []
        later[hi].append([a, b, str(q[2])])
    var grid: Array = []
    grid.resize(N * N)
    grid.fill(0)
    var stats: Dictionary = {"count": 0}
    _place(0, grid, givens, later, stats)
    return int(stats["count"])

func _place(pos: int, grid: Array, givens: Dictionary, later: Dictionary, stats: Dictionary) -> void:
    if pos == N * N:
        return
    var r: int = pos / N
    var c: int = pos % N
    for d in range(1, N + 1):
        stats["count"] += 1
        if givens.has(pos) and int(givens[pos]) != d:
            continue
        var clash := false
        for k in range(c):
            if grid[r * N + k] == d:
                clash = true
        for k in range(r):
            if grid[k * N + c] == d:
                clash = true
        if clash:
            continue
        grid[pos] = d
        var ok := true
        if later.has(pos):
            for q in later[pos]:
                var lt: bool = grid[q[0]] < grid[q[1]]
                if lt != (q[2] == "<"):
                    ok = false
                    break
        if ok:
            _place(pos + 1, grid, givens, later, stats)
        grid[pos] = 0

func _initialize() -> void:
    var scores: Array = []
    for index in range(Factory.COUNT):
        scores.append(effort(Factory.make(index)))
    print("futoshiki-terrace effort scores (board: score):")
    var line := ""
    for i in range(scores.size()):
        line += "%d:%d " % [i + 1, scores[i]]
    print(line.strip_edges())

    var sorted_scores: Array = scores.duplicate()
    sorted_scores.sort()
    expect(scores[0] <= sorted_scores[2], "board 1 is among the 3 easiest (score %d)" % scores[0])

    for p in BREATHER_BOARDS:
        var i: int = p - 1
        var before: float = 0.0
        for k in range(i - 4, i):
            before += float(scores[k])
        before /= 4.0
        expect(i + 1 < scores.size(), "breather %d has a following board" % p)
        if i + 1 >= scores.size():
            continue
        expect(float(scores[i]) < before and scores[i] < scores[i + 1],
            "breather at board %d (score %d) below the 4 before (avg %.0f) and board %d (score %d)"
            % [p, scores[i], before, p + 1, scores[i + 1]])

    # each window needs a breather that satisfies the rule at the board itself
    for center in BREATHER_BOARDS:
        var found := false
        for p in [center - 1, center, center + 1]:
            var i: int = p - 1
            if i < 4 or i + 1 >= scores.size():
                continue
            var before: float = 0.0
            for k in range(i - 4, i):
                before += float(scores[k])
            before /= 4.0
            if float(scores[i]) < before and scores[i] < scores[i + 1]:
                found = true
        expect(found, "window around board %d has a breather" % center)

    print("futoshiki-terrace breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
