extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is 100 times the
## number of search nodes an exhaustive solver visits on the whole board, plus the total
## bridges in the reference answer as a tie-break. The same score is computed by
## tools/levelgen/bridge-isles.py `breather_score()`. Board 1 must be among the 3 easiest,
## and each window 9k-1 to 9k+1 (k = 1..19, so 8-10 up to 170-172) must hold a breather:
## a board scoring below the mean of the four boards before it and below the board after it.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")

## Breathers sit at boards 9, 18, ..., 171 (every 9th board up to COUNT - 9).
static func _windows(total: int) -> Array:
    var out: Array = []
    for k in range(1, total / 9):
        out.append([9 * k - 1, 9 * k + 1])
    return out

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


## Search nodes visited, same recursion as Rules._search with no early stop.
func _visit(board: Dictionary, entries: Array, k: int, state: Dictionary) -> void:
    state["visited"] = int(state["visited"]) + 1
    var deg: Array = _degrees(board, entries)
    for node in range(board["nodes"].size()):
        if int(deg[node]) > int(board["clues"][node]):
            return
        var remaining: int = 0
        for j in range(k, entries.size()):
            if board["edges"][j].has(node):
                remaining += 2
        if int(deg[node]) + remaining < int(board["clues"][node]):
            return
    if k == entries.size():
        return
    for strength in range(3):
        entries[k] = strength
        if strength == 0 or _no_crossing(board, entries):
            _visit(board, entries, k + 1, state)
    entries[k] = 0


func _degrees(board: Dictionary, entries: Array) -> Array:
    var deg: Array = []
    deg.resize(board["nodes"].size())
    deg.fill(0)
    for i in range(entries.size()):
        var edge: Array = board["edges"][i]
        deg[int(edge[0])] += int(entries[i])
        deg[int(edge[1])] += int(entries[i])
    return deg


func _no_crossing(board: Dictionary, entries: Array) -> bool:
    for i in range(entries.size()):
        if int(entries[i]) == 0:
            continue
        for j in range(i + 1, entries.size()):
            if int(entries[j]) > 0 and Rules.edge_crosses(board, i, j):
                return false
    return true


func _score(index: int) -> int:
    var board: Dictionary = Factory.make(index)
    var entries: Array = []
    entries.resize(board["edges"].size())
    entries.fill(0)
    var state: Dictionary = {"visited": 0}
    _visit(board, entries, 0, state)
    var bridges: int = 0
    for value in Factory.reference_bridges(index):
        bridges += int(value)
    return 100 * int(state["visited"]) + bridges


func _scores() -> Array:
    var out: Array = []
    for index in range(Factory.COUNT):
        out.append(_score(index))
    return out


## A breather at 1-based board `number` (0-based index `b`): 4 * score < sum of the four
## boards before it, and score < the board after it.
func _is_breather(scores: Array, b: int) -> bool:
    if b < 4 or b + 1 >= scores.size():
        return false
    var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
    return 4 * int(scores[b]) < before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
    var scores: Array = _scores()
    var listing: PackedStringArray = PackedStringArray()
    for i in range(scores.size()):
        listing.append("%d: %d" % [i + 1, scores[i]])
    print("bridge-isles difficulty scores (board: score): " + ", ".join(listing))

    var ascending: Array = scores.duplicate()
    ascending.sort()
    expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

    var found: Array = []
    for window in _windows(scores.size()):
        var hit: int = -1
        for number in range(window[0], window[1] + 1):
            if _is_breather(scores, number - 1):
                hit = number
                break
        expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
        found.append(hit)
    print("bridge-isles breathers found at boards: %s" % str(found))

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

    print("bridge-isles breathers: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
