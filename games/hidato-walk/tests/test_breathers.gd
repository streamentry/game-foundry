extends SceneTree
## Breather rule for the COUNT-board order. The score is the same number as
## tools/levelgen/hidato-walk.py difficulty(): the search nodes of the full Hamiltonian
## search, counted with the same pruning and candidate order as rules.gd _count().
## Breathers are boards 9, 18, 27, ... up to COUNT. A breather scores below the average of
## up to 4 earlier boards of its own size (the most recent ones), and below the next board.
## Board 1 must be among the 3 easiest boards. Each window b-1..b+1 needs a breather.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Search nodes for one board (1 = search root). Mirrors Rules._count without the limit.
func _nodes(level: Dictionary) -> int:
    var size: int = Rules.side(level)
    var pinned: Dictionary = {}
    var pinned_cells: int = 0
    for clue in level["givens"]:
        pinned[int(clue[0])] = int(clue[1])
        pinned_cells |= 1 << int(clue[1])
    var state: Dictionary = {"nodes": 0}
    _walk(size, pinned, pinned_cells, 1, -1, 0, state)
    return int(state["nodes"])


func _walk(size: int, pinned: Dictionary, pinned_cells: int, n: int, last: int,
        mask: int, state: Dictionary) -> void:
    state["nodes"] = int(state["nodes"]) + 1
    var total: int = size * size
    if n > total:
        return
    var choices: Array = []
    if pinned.has(n):
        choices = [int(pinned[n])]
    else:
        for cell in range(total):
            if (pinned_cells & (1 << cell)) == 0 and (n == 1 or Rules.adjacent(last, cell, size)):
                choices.append(cell)
    var upcoming: int = total + 1
    for fixed in pinned:
        if int(fixed) > n and int(fixed) < upcoming:
            upcoming = int(fixed)
    for cell in choices:
        var p: int = int(cell)
        if (mask & (1 << p)) != 0 or (n > 1 and not Rules.adjacent(last, p, size)):
            continue
        if upcoming <= total:
            var goal: int = int(pinned[upcoming])
            var distance: int = maxi(absi(int(p / size) - int(goal / size)),
                absi(p % size - goal % size))
            if distance > upcoming - n:
                continue
        var next_mask: int = mask | (1 << p)
        if not Rules._can_finish(size, p, next_mask):
            continue
        _walk(size, pinned, pinned_cells, n + 1, p, next_mask, state)


## Up to 4 most recent earlier boards of the same size as the 1-based board number.
func _is_breather(scores: Array, sizes: Array, board: int) -> bool:
    var own: int = int(scores[board - 1])
    var prior_count: int = 0
    var prior_sum: int = 0
    var j: int = board - 1
    while j >= 1 and prior_count < 4:
        if int(sizes[j - 1]) == int(sizes[board - 1]):
            prior_count += 1
            prior_sum += int(scores[j - 1])
        j -= 1
    if prior_count > 0 and own * prior_count >= prior_sum:
        return false
    if board + 1 <= scores.size() and own >= int(scores[board]):
        return false
    return true


func _initialize() -> void:
    var scores: Array = []
    var sizes: Array = []
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        sizes.append(int(board["size"]))
        scores.append(_nodes(board))
    expect(scores.size() == Factory.COUNT, "%d boards are scored" % Factory.COUNT)

    for i in range(scores.size()):
        print("board %2d  %-16s size %d  score %d" % [i + 1, str(Factory.make(i)["name"]), sizes[i], scores[i]])

    var easier: int = 0
    for s in scores:
        if int(s) < int(scores[0]):
            easier += 1
    expect(easier <= 2, "board 1 is among the 3 easiest boards (%d boards are easier)" % easier)

    var breather_positions: Array = []
    for board in range(9, Factory.COUNT + 1, 9):
        breather_positions.append(board)
    for board in breather_positions:
        expect(_is_breather(scores, sizes, board), "board %d is a breather" % board)

    var windows: Array = []
    for board in breather_positions:
        windows.append([maxi(1, board - 1), mini(Factory.COUNT, board + 1)])
    for window in windows:
        var found: Array = []
        for board in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, board):
                found.append(board)
        expect(found.size() > 0,
            "a breather exists in boards %d-%d" % [window[0], window[1]])
        print("window %d-%d breathers: %s" % [window[0], window[1], str(found)])

    # L4 ramp: no board may be a spike. Board i (1-based, with five boards after it) is a
    # spike when score[i] > max(1.25 * next, next + 1), next = max(score[i+1..i+5]).
    var spikes: Array = []
    var worst_ratio: float = 0.0
    for i in range(scores.size() - 5):
        var next_max: int = 0
        for k in range(1, 6):
            next_max = maxi(next_max, int(scores[i + k]))
        var bound: float = maxf(1.25 * next_max, float(next_max + 1))
        if float(scores[i]) > bound:
            spikes.append(i + 1)
        worst_ratio = maxf(worst_ratio, float(scores[i]) / maxf(1.0, float(next_max)))
    expect(spikes.is_empty(), "no ramp spikes (boards %s)" % str(spikes))
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes.size(), worst_ratio])

    print("Hidato breathers: %d boards, %d checks, %d failures" % [Factory.COUNT, checks, failures])
    quit(0 if failures == 0 else 1)
