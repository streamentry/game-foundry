extends SceneTree
## Breather boards (QA checklist L6). The difficulty of a board is the number of nodes
## of the uniqueness search (tools/levelgen/loop-lantern.py `difficulty()`): a DFS over
## edges in row-major order, one node per call (root and leaf included), stopping after
## two loops. Each band of equal board size is judged alone. Board 1 must be among the 3
## easiest boards. Each window 8-10, 17-19, ..., 98-100 (one board either side of 9, 18, ...,
## 99) must hold a breather: a board below the mean of up to four earlier boards of its band
## (at least one), and below the next board of its band when there is one.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")

const LIMIT: int = 2
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55],
	[62, 64], [71, 73], [80, 82], [89, 91], [98, 100]]

var count: int = 0
var errors: int = 0

var _clues: Array = []
var _edges: Array = []
var _cells_of_edge: Array = []
var _closing: Array = []
var _marked: Array = []
var _unknown: Array = []
var _deg: Array = []
var _val: Array = []
var _found: int = 0
var _nodes: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _zeros(size: int) -> Array:
    var values: Array = []
    values.resize(size)
    values.fill(0)
    return values


## Mirrors count_loops in the generator, with the same node count.
func _board_nodes(board: Dictionary) -> int:
    _clues = board["clues"]
    _edges = Rules.edge_vertices(board)
    var edge_total: int = _edges.size()
    var cells: int = Rules.cell_count(board)
    var vertices: int = Rules.vertex_count(board)
    _cells_of_edge = []
    for e in range(edge_total):
        _cells_of_edge.append([])
    for cell in range(cells):
        for e in Rules.cell_edges(board, cell):
            _cells_of_edge[int(e)].append(cell)
    var last: Array = []
    last.resize(vertices)
    last.fill(-1)
    for e in range(edge_total):
        for v in _edges[e]:
            last[int(v)] = e
    _closing = []
    for e in range(edge_total):
        _closing.append([])
    for v in range(vertices):
        if int(last[v]) >= 0:
            _closing[int(last[v])].append(v)
    _marked = _zeros(cells)
    _unknown = []
    _unknown.resize(cells)
    _unknown.fill(4)
    _deg = _zeros(vertices)
    _val = _zeros(edge_total)
    _found = 0
    _nodes = 0
    _search(0)
    return _nodes


func _search(e: int) -> void:
    if _found >= LIMIT:
        return
    _nodes += 1
    if e == _edges.size():
        if _single_loop():
            _found += 1
        return
    var a: int = int(_edges[e][0])
    var b: int = int(_edges[e][1])
    var touching: Array = _cells_of_edge[e]
    for x in [0, 1]:
        _val[e] = x
        for c in touching:
            _unknown[c] -= 1
            _marked[c] += x
        if x == 1:
            _deg[a] += 1
            _deg[b] += 1
        if _consistent(e, a, b, touching):
            _search(e + 1)
        if x == 1:
            _deg[a] -= 1
            _deg[b] -= 1
        for c in touching:
            _unknown[c] += 1
            _marked[c] -= x
        _val[e] = 0
        if _found >= LIMIT:
            return


func _consistent(e: int, a: int, b: int, touching: Array) -> bool:
    for c in touching:
        var clue: int = int(_clues[c])
        if clue >= 0 and (int(_marked[c]) > clue or int(_marked[c]) + int(_unknown[c]) < clue):
            return false
    if int(_deg[a]) > 2 or int(_deg[b]) > 2:
        return false
    for v in _closing[e]:
        var d: int = int(_deg[v])
        if d != 0 and d != 2:
            return false
    return true


## All chosen sides form one connected piece (the generator's loop_is_single).
func _single_loop() -> bool:
    var used: Array = []
    for i in range(_edges.size()):
        if int(_val[i]) == 1:
            used.append(i)
    if used.is_empty():
        return false
    var reached: Dictionary = {int(_edges[used[0]][0]): true}
    var grew: bool = true
    while grew:
        grew = false
        for i in used:
            var a: int = int(_edges[i][0])
            var b: int = int(_edges[i][1])
            if reached.has(a) != reached.has(b):
                reached[a] = true
                reached[b] = true
                grew = true
    for i in used:
        if not reached.has(int(_edges[i][0])):
            return false
    return true


## A breather at 0-based board `b`, judged inside its size band only.
func _is_breather(scores: Array, sizes: Array, b: int) -> bool:
    var lo: int = b
    while lo > 0 and int(sizes[lo - 1]) == int(sizes[b]):
        lo -= 1
    var hi: int = b
    while hi + 1 < sizes.size() and int(sizes[hi + 1]) == int(sizes[b]):
        hi += 1
    var first_before: int = maxi(lo, b - 4)
    var before_count: int = b - first_before
    if before_count < 1:
        return false
    var total: int = 0
    for k in range(first_before, b):
        total += int(scores[k])
    if before_count * int(scores[b]) >= total:
        return false
    if b < hi and int(scores[b]) >= int(scores[b + 1]):
        return false
    return true


func _initialize() -> void:
    var scores: Array = []
    var sizes: Array = []
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        sizes.append(int(board["size"]))
        scores.append(_board_nodes(board))

    var listed: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listed.append("%d: %d" % [i + 1, scores[i]])
    print("loop-lantern difficulty scores (board: nodes): " + ", ".join(listed))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    for i in range(1, sizes.size()):
        expect(int(sizes[i]) >= int(sizes[i - 1]), "board %d is not in a smaller size band than board %d" % [i + 1, i])

    var found: Array = []
    for window in WINDOWS:
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, sizes, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("loop-lantern breathers found at boards: %s" % str(found))

    # Ramp (QA checklist L4): no board is a spike against the five boards after it.
    var spikes: int = 0
    var worst: float = 0.0
    for i in range(scores.size() - 5):
        var next: int = 0
        for k in range(i + 1, i + 6):
            next = maxi(next, int(scores[k]))
        var limit: float = maxf(1.25 * float(next), float(next + 1))
        if float(scores[i]) > limit:
            spikes += 1
            print("ramp spike at board %d: %d vs next max %d" % [i + 1, scores[i], next])
        worst = maxf(worst, float(scores[i]) / float(next))
    print("ramp spikes=%d worst_ratio=%.2f" % [spikes, worst])
    expect(spikes == 0, "no ramp spikes (found %d)" % spikes)

    print("loop-lantern breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
