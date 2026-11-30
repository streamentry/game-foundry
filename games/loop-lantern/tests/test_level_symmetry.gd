extends SceneTree
## No duplicate boards (QA checklist L3). A Loop Lantern level is its clue grid. Two
## levels are the same puzzle when one clue grid is a rotation or reflection of the
## other. Each level gets a canonical key: the smallest clue string over all eight
## symmetries of the square. Clue digits are counts, not labels, so they are never
## renamed. All keys must be distinct, one per board.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## The eight rotations and reflections of a square grid, as a permutation of cells.
func _transform(clues: Array, n: int, t: int) -> Array:
    var out: Array = []
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = int(i / n)
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = clues[i]
    return out


func _text(clues: Array) -> String:
    var parts: Array = []
    for value in clues:
        parts.append(str(int(value)))
    return ",".join(parts)


func _canonical(clues: Array, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _text(_transform(clues, n, t))
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var key: String = "%d|%s" % [n, _canonical(board["clues"], n)]
        expect(not keys.has(key), "level %d duplicates level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Sanity: a rotated copy maps to the same key as the original.
    var sample: Dictionary = Factory.make(0)
    var rotated: Array = _transform(sample["clues"], int(sample["size"]), 1)
    expect(_canonical(rotated, int(sample["size"])) == _canonical(sample["clues"], int(sample["size"])),
        "a rotated board has the same canonical key")
    print("loop-lantern level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
