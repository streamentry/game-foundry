extends SceneTree
## No duplicate boards (QA checklist L3). A Pipe Garden board is its tile kinds at each
## position (E end, I straight, L corner); the starting rotations do not count. Two
## boards are the same puzzle when one can be turned into the other by a rotation or a
## reflection of the square. Each board gets a canonical key: the smallest kinds string
## over all eight symmetries. Kinds are fixed labels (a straight stays straight when it
## turns), so no relabelling is needed. All COUNT keys must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## The eight rotations and reflections of a square board, as a permutation of cells.
@warning_ignore("integer_division")
func _transform(kinds: Array, n: int, t: int) -> PackedStringArray:
    var out := PackedStringArray()
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = i / n
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = str(kinds[i])
    return out


func _canonical(kinds: Array, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = "".join(_transform(kinds, n, t))
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var key: String = _canonical(board["types"], n)
        expect(not keys.has(key), "level %d duplicates level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Sanity: a rotated copy of a board has the same canonical key.
    var sample: Dictionary = Factory.make(0)
    var rotated: PackedStringArray = _transform(sample["types"], int(sample["size"]), 1)
    expect(_canonical(Array(rotated), int(sample["size"])) == _canonical(sample["types"], int(sample["size"])),
        "a rotated board has the same canonical key")
    print("pipe-garden level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
