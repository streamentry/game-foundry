extends SceneTree
## No duplicate boards (QA checklist L3). Two boards are the same puzzle when one can
## be turned into the other by a rotation or reflection of the square, followed by
## renaming the region letters (they are interchangeable labels). Each board gets a
## canonical key: the smallest relabelled key over all eight symmetries. All 60 keys
## must be distinct. Digits are not relevant here: Star Atlas has no digits.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## The eight rotations and reflections of a square board, as a permutation of cells.
func _transform(regions: Array, n: int, t: int) -> Array:
    var out: Array = []
    out.resize(n * n)
    var last: int = n - 1
    for i in range(n * n):
        var r: int = int(i / n)
        var c: int = i % n
        var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
            [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
        out[int(maps[t][0]) * n + int(maps[t][1])] = regions[i]
    return out


## Region labels renamed by order of first appearance, so label names cannot hide a copy.
func _relabel(regions: Array) -> String:
    var names: Dictionary = {}
    var parts: Array = []
    for value in regions:
        if not names.has(value):
            names[value] = names.size()
        parts.append(str(names[value]))
    return ",".join(parts)


func _canonical(regions: Array, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _relabel(_transform(regions, n, t))
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var key: String = _canonical(board["regions"], n)
        expect(not keys.has(key), "level %d duplicates level %d under rotation, reflection or relabel"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())
    # Sanity: the transform is a true symmetry, so a rotated copy maps to the same key.
    var sample: Dictionary = Factory.make(0)
    var rotated: Array = _transform(sample["regions"], int(sample["size"]), 1)
    expect(_canonical(rotated, int(sample["size"])) == _canonical(sample["regions"], int(sample["size"])),
        "a rotated board has the same canonical key")
    print("star-atlas level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
