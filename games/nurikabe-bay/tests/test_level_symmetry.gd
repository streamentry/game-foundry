extends SceneTree
## No duplicate levels (QA checklist L3). A board is the same puzzle as another when
## one is a rotation or reflection of it. Clue numbers are island sizes, so they are
## never relabelled: a clue of 3 is not interchangeable with a clue of 2. Every level
## must therefore have its own canonical key, the smallest over the 8 symmetries.
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    call_deferred("_run")


## The eight symmetries of a square, as (row, col) -> (row, col).
func _map(side: int, t: int, row: int, col: int) -> Array:
    var m: int = side - 1
    match t:
        0: return [row, col]
        1: return [col, m - row]
        2: return [m - row, m - col]
        3: return [m - col, row]
        4: return [row, m - col]
        5: return [m - row, col]
        6: return [col, row]
    return [m - col, m - row]


## Board as a string of its clues after symmetry `t`.
func _image(board: Dictionary, t: int) -> String:
    var side: int = int(board["size"])
    var parts: Array[String] = []
    for clue in board["clues"]:
        var id: int = int(clue[0])
        var rc: Array = _map(side, t, id / side, id % side)
        parts.append("%d:%d" % [int(rc[0]) * side + int(rc[1]), int(clue[1])])
    parts.sort()
    return "%dx%d|%s" % [side, side, ",".join(parts)]


func canonical_key(board: Dictionary) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _image(board, t)
        if best == "" or key < best:
            best = key
    return best


func _run() -> void:
    # The 8 maps really are different: one square has 8 distinct images on a 5x5 board.
    var images: Dictionary = {}
    for t in range(8):
        var rc: Array = _map(5, t, 0, 1)
        images[str(rc)] = true
    expect(images.size() == 8, "the 8 symmetries give 8 distinct images (%d)" % images.size())

    # The key does not change under any symmetry (checks the mapping itself).
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = canonical_key(board)
        for t in range(8):
            var moved: Dictionary = {"size": board["size"], "clues": []}
            var side: int = int(board["size"])
            for clue in board["clues"]:
                var id: int = int(clue[0])
                var rc: Array = _map(side, t, id / side, id % side)
                moved["clues"].append([int(rc[0]) * side + int(rc[1]), int(clue[1])])
            expect(canonical_key(moved) == key, "level %d key is the same under symmetry %d" % [index + 1, t])

    # Every level is distinct under the symmetries.
    var seen: Dictionary = {}
    for index in range(Factory.COUNT):
        var key: String = canonical_key(Factory.make(index))
        if seen.has(key):
            expect(false, "level %d duplicates level %d under rotation or reflection" % [index + 1, int(seen[key]) + 1])
        else:
            seen[key] = index
    expect(seen.size() == Factory.COUNT, "all %d levels have distinct keys (%d)" % [Factory.COUNT, seen.size()])
    print("Level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, seen.size()])
    quit(0 if failures == 0 else 1)
