extends SceneTree
## No duplicate boards (QA checklist L3). Two boards are the same puzzle when one can
## be turned into the other by a rotation or reflection of the square. Digits are NOT
## interchangeable here: they are ordered by the inequalities, so they are never
## renamed. Each board gets a canonical key: the smallest key over all eight
## symmetries, built from the sorted givens and the sorted directed inequalities
## (smaller square -> larger square). Every board's key must be distinct.
const Factory = preload("res://scripts/level_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Where cell `p` (row-major, 4x4) moves under symmetry `t` (0-7).
func _map(p: int, t: int) -> int:
    var last: int = 3
    var r: int = int(p / 4)
    var c: int = p % 4
    var maps: Array = [[r, c], [c, last - r], [last - r, last - c], [last - c, r],
        [r, last - c], [last - r, c], [c, r], [last - c, last - r]]
    return int(maps[t][0]) * 4 + int(maps[t][1])


func _canonical(board: Dictionary, t: int) -> String:
    var givens: Array = []
    for pair in board["givens"]:
        givens.append("%02d=%d" % [_map(int(pair[0]), t), int(pair[1])])
    givens.sort()
    var edges: Array = []
    for relation in board["inequalities"]:
        var a: int = int(relation[0])
        var b: int = int(relation[1])
        # "<" means the first square is smaller; ">" means the second is.
        var small: int = a if str(relation[2]) == "<" else b
        var large: int = b if str(relation[2]) == "<" else a
        edges.append("%02d<%02d" % [_map(small, t), _map(large, t)])
    edges.sort()
    return ",".join(givens) + "|" + ",".join(edges)


func _best_key(board: Dictionary) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _canonical(board, t)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var key: String = _best_key(Factory.make(index))
        expect(not keys.has(key), "level %d duplicates level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())

    # Sanity: a rotated copy of a board maps to the same key, and the chevrons move
    # with the board: a horizontal "<" between neighbours becomes a vertical relation.
    var sample: Dictionary = Factory.make(0)
    var turned: Dictionary = sample.duplicate(true)
    turned["givens"] = []
    for pair in sample["givens"]:
        turned["givens"].append([_map(int(pair[0]), 1), int(pair[1])])
    turned["inequalities"] = []
    for relation in sample["inequalities"]:
        turned["inequalities"].append([_map(int(relation[0]), 1), _map(int(relation[1]), 1), relation[2]])
    expect(_best_key(turned) == _best_key(sample), "a rotated board has the same canonical key")
    var pair_a: int = _map(0, 1)
    var pair_b: int = _map(1, 1)
    expect(absi(pair_a - pair_b) == 4, "a horizontal neighbour pair becomes a vertical one under rotation")

    print("futoshiki-terrace level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
