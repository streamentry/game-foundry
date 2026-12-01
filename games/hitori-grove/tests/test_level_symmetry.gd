extends SceneTree
## No duplicate boards (QA checklist L3). Two Hitori boards are the same puzzle when one
## can be turned into the other by a rotation or reflection of the square, followed by
## renaming the numbers. Numbers are interchangeable labels here: a Hitori rule only
## asks whether two cells hold the same number, so 1 and 3 may swap. Each board gets a
## canonical key: the smallest relabelled key over all eight symmetries. Relabelling
## counts numbers by order of first appearance. Every board's key must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## The eight rotations and reflections of a square board, as a permutation of cells.
func _transform(numbers: Array, n: int, t: int) -> Array:
    var out: Array = []
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = int(i / n)
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = numbers[i]
    return out


## Numbers renamed by order of first appearance, so the digit names cannot hide a copy.
func _relabel(numbers: Array) -> String:
    var names: Dictionary = {}
    var parts: Array = []
    for value in numbers:
        if not names.has(value):
            names[value] = names.size()
        parts.append(str(names[value]))
    return ",".join(parts)


func _canonical(numbers: Array, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _relabel(_transform(numbers, n, t))
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var key: String = _canonical(board["numbers"], n)
        expect(not keys.has(key), "level %d duplicates level %d under rotation, reflection or relabel"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Sanity: a rotated copy maps to the same key, so the symmetry check is real.
    var sample: Dictionary = Factory.make(0)
    var rotated: Array = _transform(sample["numbers"], int(sample["size"]), 1)
    expect(_canonical(rotated, int(sample["size"])) == _canonical(sample["numbers"], int(sample["size"])),
        "a rotated board has the same canonical key")
    print("hitori-grove level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
