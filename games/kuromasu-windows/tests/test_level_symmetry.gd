extends SceneTree
## No duplicate boards (QA checklist L3). Two Kuromasu boards are the same puzzle when
## one can be turned into the other by a rotation or reflection of the square. The
## numbers are NOT interchangeable (a 3 is not a 5), and the only symmetry that moves
## them is the square's own. A level's identity is its numbered clue cells, so each
## board gets a canonical key: the smallest sorted list of "cell:number" pairs over all
## eight symmetries. All 110 keys must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Where one (row, column) lands under symmetry t of an n x n square.
func _map(r: int, c: int, n: int, t: int) -> Array:
    var last: int = n - 1
    var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
        [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
    return maps[t]


## The clue set after symmetry t, as sorted "cell:number" pairs joined into one key.
func _key_under(clues: Array, n: int, t: int) -> String:
    var parts: Array = []
    for pair in clues:
        var p: int = int(pair[0])
        var rc: Array = _map(int(p / n), p % n, n, t)
        parts.append("%03d:%02d" % [int(rc[0]) * n + int(rc[1]), int(pair[1])])
    parts.sort()
    return "%d|%s" % [n, ",".join(parts)]


func _canonical(clues: Array, n: int) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _key_under(clues, n, t)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        var key: String = _canonical(board["clues"], n)
        expect(not keys.has(key), "level %d is the same board as level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())

    # Sanity: a rotated copy of a board maps to the same key, and a changed number does not.
    var sample: Dictionary = Factory.make(0)
    var n0: int = int(sample["size"])
    var rotated: Array = []
    for pair in sample["clues"]:
        var p: int = int(pair[0])
        var rc: Array = _map(int(p / n0), p % n0, n0, 1)
        rotated.append([int(rc[0]) * n0 + int(rc[1]), int(pair[1])])
    expect(_canonical(rotated, n0) == _canonical(sample["clues"], n0),
        "a rotated board has the same canonical key")
    var renumbered: Array = sample["clues"].duplicate(true)
    renumbered[0] = [int(renumbered[0][0]), int(renumbered[0][1]) + 1]
    expect(_canonical(renumbered, n0) != _canonical(sample["clues"], n0),
        "a board with one clue changed is a different key (numbers are not interchangeable)")

    print("kuromasu level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
