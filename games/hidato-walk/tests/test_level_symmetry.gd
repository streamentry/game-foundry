extends SceneTree
## No duplicate boards (QA checklist L3). Two Hidato Walk boards are the same puzzle when
## one becomes the other under a rotation or reflection of the square, or when the number
## order is read backwards (k becomes N+1-k: a path walked in reverse is the same trail).
## A board is its grid of givens: cell -> number, 0 for an empty square. Numbers are not
## interchangeable labels here (1 and 2 mean different things), so no relabelling is applied.
## Each board gets the smallest key over all 16 variants; all COUNT keys must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Grid of givens: index = square, value = the number fixed there (0 when empty).
func _grid(board: Dictionary) -> Array:
    var n: int = int(board["size"])
    var out: Array = []
    out.resize(n * n)
    out.fill(0)
    for clue in board["givens"]:
        out[int(clue[1])] = int(clue[0])
    return out


## The eight rotations and reflections of a square board, as a permutation of squares.
func _transform(values: Array, n: int, t: int) -> Array:
    var out: Array = []
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = int(i / n)
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = values[i]
    return out


## Numbers read backwards: k becomes N+1-k; empty squares stay empty.
func _reverse(values: Array, total: int) -> Array:
    var out: Array = []
    for value in values:
        out.append(0 if int(value) == 0 else total + 1 - int(value))
    return out


func _text(values: Array) -> String:
    var parts: Array = []
    for value in values:
        parts.append(str(value))
    return ",".join(parts)


func _canonical(board: Dictionary) -> String:
    var n: int = int(board["size"])
    var total: int = n * n
    var base: Array = _grid(board)
    var best: String = ""
    for reversed in [false, true]:
        var numbers: Array = _reverse(base, total) if reversed else base
        for t in range(8):
            var key: String = "%d:%s" % [n, _text(_transform(numbers, n, t))]
            if best == "" or key < best:
                best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(board)
        expect(not keys.has(key), "level %d duplicates level %d under rotation, reflection or reversed numbers"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Sanity: a rotated and a reversed copy of level 1 map to the same key.
    var sample: Dictionary = Factory.make(0)
    var n: int = int(sample["size"])
    var rotated: Array = _transform(_reverse(_grid(sample), n * n), n, 1)
    var copy: Dictionary = {"size": n, "givens": []}
    for i in range(rotated.size()):
        if int(rotated[i]) != 0:
            copy["givens"].append([int(rotated[i]), i])
    expect(_canonical(copy) == _canonical(sample), "a rotated, reversed copy has the same canonical key")
    print("hidato-walk level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
