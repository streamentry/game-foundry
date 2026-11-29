extends SceneTree
## Breather rule for the 60-board order. The score is the same number as
## tools/levelgen/hidato-walk.py difficulty(): the search nodes of the full Hamiltonian
## search, counted with the same pruning and candidate order as rules.gd _count().
## A breather is a board whose score is below the average of up to 4 earlier boards of
## its own size band, and below the next board of that band. Board 1 must be among the 3
## easiest boards. Each window 8-10, 17-19, 26-28, 35-37, 44-46, 53-55 needs a breather.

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


## Band of a 1-based board number: first and last board of its size band.
func _band(sizes: Array, board: int) -> Array:
    var side: int = int(sizes[board - 1])
    var lo: int = board
    var hi: int = board
    while lo > 1 and int(sizes[lo - 2]) == side:
        lo -= 1
    while hi < sizes.size() and int(sizes[hi]) == side:
        hi += 1
    return [lo, hi]


func _is_breather(scores: Array, sizes: Array, board: int) -> bool:
    var band: Array = _band(sizes, board)
    var own: int = int(scores[board - 1])
    var prior_count: int = 0
    var prior_sum: int = 0
    for j in range(maxi(band[0], board - 4), board):
        prior_count += 1
        prior_sum += int(scores[j - 1])
    if prior_count > 0 and own * prior_count >= prior_sum:
        return false
    if board + 1 <= band[1] and own >= int(scores[board]):
        return false
    return true


func _initialize() -> void:
    var scores: Array = []
    var sizes: Array = []
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        sizes.append(int(board["size"]))
        scores.append(_nodes(board))
    expect(scores.size() == 60, "60 boards are scored")

    for i in range(scores.size()):
        print("board %2d  %-16s size %d  score %d" % [i + 1, str(Factory.make(i)["name"]), sizes[i], scores[i]])

    var easier: int = 0
    for s in scores:
        if int(s) < int(scores[0]):
            easier += 1
    expect(easier <= 2, "board 1 is among the 3 easiest boards (%d boards are easier)" % easier)

    var breather_positions: Array = [9, 18, 27, 36, 45, 54]
    for board in breather_positions:
        expect(_is_breather(scores, sizes, board), "board %d is a breather" % board)

    var windows: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55]]
    for window in windows:
        var found: Array = []
        for board in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, board):
                found.append(board)
        expect(found.size() > 0,
            "a breather exists in boards %d-%d" % [window[0], window[1]])
        print("window %d-%d breathers: %s" % [window[0], window[1], str(found)])

    print("Hidato breathers: %d boards, %d checks, %d failures" % [Factory.COUNT, checks, failures])
    quit(0 if failures == 0 else 1)
