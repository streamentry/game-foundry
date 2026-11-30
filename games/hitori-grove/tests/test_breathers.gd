extends SceneTree
## Breather rule for the 84-board order. The score is the solver effort of the
## uniqueness proof, the same number as tools/levelgen/hitori-grove.py difficulty():
## the search node count of a row-major backtracking solver that stops after 2
## answers. It is recomputed here from each board's numbers only.
## A breather is a board whose score is below the average of up to 4 earlier boards
## of the same size band and below the board right after it (same band).
## Each window 8-10, 17-19, ..., 80-82 needs one breather (breathers at 9, 18, ..., 81).

const Factory = preload("res://scripts/level_factory.gd")

var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _side(numbers: Array) -> int:
    return int(round(sqrt(float(numbers.size()))))

## Search nodes of the exact same search as tools/levelgen/hitori-grove.py solve(n, nums, 2).
func _effort(numbers: Array) -> int:
    var n: int = _side(numbers)
    var marks: Array = []
    marks.resize(n * n)
    marks.fill(0)
    var state := {"found": 0, "nodes": 0}
    _place(n, numbers, marks, 0, state)
    return int(state["nodes"])

func _place(n: int, numbers: Array, marks: Array, i: int, state: Dictionary) -> void:
    if int(state["found"]) >= 2:
        return
    state["nodes"] = int(state["nodes"]) + 1
    if i == n * n:
        if _whites_connected(n, marks):
            state["found"] = int(state["found"]) + 1
        return
    var r: int = i / n
    var c: int = i % n
    if not (c > 0 and int(marks[i - 1]) == 1) and not (r > 0 and int(marks[i - n]) == 1):
        marks[i] = 1
        _place(n, numbers, marks, i + 1, state)
        marks[i] = 0
    var value: int = int(numbers[i])
    var clash := false
    for cc in range(c):
        if int(marks[r * n + cc]) == 0 and int(numbers[r * n + cc]) == value:
            clash = true
    for rr in range(r):
        if int(marks[rr * n + c]) == 0 and int(numbers[rr * n + c]) == value:
            clash = true
    if not clash:
        _place(n, numbers, marks, i + 1, state)

func _whites_connected(n: int, marks: Array) -> bool:
    var whites: Array = []
    for p in range(n * n):
        if int(marks[p]) == 0:
            whites.append(p)
    if whites.is_empty():
        return false
    var seen := {whites[0]: true}
    var stack: Array = [whites[0]]
    while not stack.is_empty():
        var p: int = stack.pop_back()
        var r: int = p / n
        var c: int = p % n
        var around: Array = []
        if r > 0:
            around.append(p - n)
        if r < n - 1:
            around.append(p + n)
        if c > 0:
            around.append(p - 1)
        if c < n - 1:
            around.append(p + 1)
        for q in around:
            if int(marks[q]) == 0 and not seen.has(q):
                seen[q] = true
                stack.append(q)
    return seen.size() == whites.size()

## Breather at 1-based board b: below the average of up to 4 earlier boards of its band
## and below the next board (which must be in the same band).
func _is_breather(scores: Array, sizes: Array, b: int) -> bool:
    var own: int = int(scores[b - 1])
    var first: int = b - 1
    while first > 0 and int(sizes[first - 1]) == int(sizes[b - 1]) and b - first < 4:
        first -= 1
    var prior_sum := 0
    var prior_count := 0
    for k in range(first, b - 1):
        prior_sum += int(scores[k])
        prior_count += 1
    if prior_count == 0 or own * prior_count >= prior_sum:
        return false
    if b >= scores.size() or int(sizes[b]) != int(sizes[b - 1]):
        return false
    return own < int(scores[b])

func _initialize() -> void:
    var scores: Array = []
    var sizes: Array = []
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.FIXTURES[i]
        scores.append(_effort(board["numbers"]))
        sizes.append(_side(board["numbers"]))
    expect(scores.size() == Factory.COUNT, "%d boards are scored" % Factory.COUNT)

    for i in range(scores.size()):
        print("board %2d  %-16s side %d  effort %6d" % [i + 1, str(Factory.FIXTURES[i]["name"]), sizes[i], scores[i]])

    var easier: int = 0
    for s in scores:
        if int(s) < int(scores[0]):
            easier += 1
    expect(easier <= 2, "board 1 is among the 3 easiest boards (%d boards are easier)" % easier)

    var windows: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73], [80, 82]]
    for window in windows:
        var found: Array = []
        for board in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, board):
                found.append(board)
        expect(found.size() > 0,
            "a breather exists in boards %d-%d" % [window[0], window[1]])
        print("window %d-%d breathers: %s" % [window[0], window[1], str(found)])

    # Ramp (QA L4): no board is much harder than the hardest of the five boards after it.
    # Board i is a spike when score[i] > max(1.25 * next, next + 1), next = max(score[i+1..i+5]).
    var spikes: int = 0
    var worst_ratio: float = 0.0
    for i in range(scores.size() - 5):
        var next: int = 0
        for k in range(i + 1, i + 6):
            next = maxi(next, int(scores[k]))
        var own: int = int(scores[i])
        if float(own) > maxf(1.25 * float(next), float(next + 1)):
            spikes += 1
            print("spike: board %d effort %d vs next-five max %d" % [i + 1, own, next])
        worst_ratio = maxf(worst_ratio, float(own) / float(maxi(next, 1)))
    expect(spikes == 0, "no board is a ramp spike (%d spikes)" % spikes)
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes, worst_ratio])

    print("Hitori breathers: %d boards, %d checks, %d failures" % [Factory.COUNT, checks, failures])
    quit(0 if failures == 0 else 1)
