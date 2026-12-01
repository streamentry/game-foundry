extends SceneTree
## No duplicate gardens (QA checklist L3). A garden is its numbers at their positions.
## Two gardens are the same puzzle when one becomes the other under a rotation or a
## reflection of the square. Numbers are not interchangeable (a 6 is not a 4), so the
## key keeps every number. All 60 canonical keys must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Cell (r, c) of an n-by-n square after one of its eight rotations or reflections.
func _map(r: int, c: int, n: int, t: int) -> Vector2i:
    var last: int = n - 1
    match t:
        0:
            return Vector2i(r, c)
        1:
            return Vector2i(c, last - r)
        2:
            return Vector2i(last - r, last - c)
        3:
            return Vector2i(last - c, r)
        4:
            return Vector2i(r, last - c)
        5:
            return Vector2i(last - r, c)
        6:
            return Vector2i(c, r)
    return Vector2i(last - c, last - r)


## The smallest key over all eight symmetries.
func _canonical(n: int, clues: Array) -> String:
    var best: String = ""
    for t in range(8):
        var parts: Array = []
        for clue in clues:
            var p: Vector2i = _map(int(clue[0]), int(clue[1]), n, t)
            parts.append("%d,%d,%d" % [p.x, p.y, int(clue[2])])
        parts.sort()
        var key: String = str(n) + "|" + ";".join(parts)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(int(board["size"]), board["clues"])
        expect(not keys.has(key), "garden %d duplicates garden %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical gardens" % keys.size())

    # Sanity: a rotated copy of a garden has the same key, and a changed number does not.
    var sample: Dictionary = Factory.make(0)
    var n: int = int(sample["size"])
    var rotated: Array = []
    for clue in sample["clues"]:
        var p: Vector2i = _map(int(clue[0]), int(clue[1]), n, 1)
        rotated.append([p.x, p.y, int(clue[2])])
    expect(_canonical(n, rotated) == _canonical(n, sample["clues"]), "a rotated garden has the same key")
    var changed: Array = sample["clues"].duplicate(true)
    changed[0][2] = int(changed[0][2]) + 1
    expect(_canonical(n, changed) != _canonical(n, sample["clues"]), "a changed number is a different garden")

    print("Shikaku Garden level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
