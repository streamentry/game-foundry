extends SceneTree
## No duplicate boards (QA checklist L3). A Battleship Harbor level is its row and
## column ship totals, its given squares (ship or water) and its fleet solution. Two
## levels are the same puzzle when one becomes the other under a rotation or a
## reflection of the 5x5 square. Ship lengths (3, 2, 1) are part of the shape of the
## ships, so no relabelling is needed. Each level gets the smallest key over all eight
## symmetries; every level's key must be distinct (all Factory.COUNT of them).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const N: int = 5

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Where cell i (row r, column c) goes under symmetry t, 0 to 7. The eight pairs are
## the identity, three rotations, two mirror flips and the two diagonal reflections.
func _map(i: int, t: int) -> int:
    var r: int = i / N
    var c: int = i % N
    var last: int = N - 1
    var pairs: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
        [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
    return int(pairs[t][0]) * N + int(pairs[t][1])


## Entries are 1 for a ship (given or solved), 2 for a given water square, 0 otherwise.
## The key is the moved entries plus the row and column totals counted from them.
func _key(entries: Array, t: int) -> String:
    var moved: Array = []
    moved.resize(N * N)
    moved.fill(0)
    for i in range(N * N):
        moved[_map(i, t)] = int(entries[i])
    var rows: Array = [0, 0, 0, 0, 0]
    var cols: Array = [0, 0, 0, 0, 0]
    for i in range(N * N):
        if int(moved[i]) == 1:
            rows[i / N] += 1
            cols[i % N] += 1
    return str(moved) + str(rows) + str(cols)


func _canonical(entries: Array) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _key(entries, t)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var entries: Array = Factory.reference_solution(index)
        var board: Dictionary = Factory.make(index)
        expect(Rules.complete(board, entries), "level %d reference solution is a complete fleet" % (index + 1))
        var key: String = _canonical(entries)
        expect(not keys.has(key), "level %d duplicates level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())

    # Sanity: a rotated copy of a board has the same canonical key.
    var sample: Array = Factory.reference_solution(0)
    var rotated: Array = []
    rotated.resize(N * N)
    rotated.fill(0)
    for i in range(N * N):
        rotated[_map(i, 1)] = sample[i]
    expect(_canonical(rotated) == _canonical(sample), "a rotated board has the same canonical key")

    print("Battleship Harbor level symmetry: %d checks, %d failures, %d distinct keys"
        % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
