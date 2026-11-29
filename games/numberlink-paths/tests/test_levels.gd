extends SceneTree
## Level-set checks: count, every level loads and its reference solution is accepted
## by the game's own rules, names are unique, and no two boards are identical or
## equal under the eight square symmetries and pair relabelling (checked for all levels).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _cell_map(n: int, transform: int, p: int) -> int:
    var r: int = p / n
    var c: int = p % n
    if transform & 4:
        var t: int = r
        r = c
        c = t
    if transform & 1:
        c = n - 1 - c
    if transform & 2:
        r = n - 1 - r
    return r * n + c

## Smallest key over the eight symmetries; pairs are unordered, so colour labels do not matter.
func _canonical(level: Dictionary) -> String:
    var n: int = int(level["size"])
    var pairs: Array = []
    for i in range(0, level["endpoints"].size(), 2):
        pairs.append([int(level["endpoints"][i][0]), int(level["endpoints"][i + 1][0])])
    var best: String = ""
    for transform in range(8):
        var keys: Array = []
        for pair in pairs:
            var a: int = _cell_map(n, transform, int(pair[0]))
            var b: int = _cell_map(n, transform, int(pair[1]))
            keys.append(str(mini(a, b)) + "-" + str(maxi(a, b)))
        keys.sort()
        var key: String = ",".join(keys)
        if best == "" or key < best:
            best = key
    return "%d:%s" % [n, best]

func _initialize() -> void:
    var count: int = Factory.COUNT
    expect(count >= 50, "at least 50 levels, got %d" % count)
    expect(count == 110, "target is 110 levels, got %d" % count)
    var names: Dictionary = {}
    var data: Dictionary = {}
    var canonical: Dictionary = {}
    for i in range(count):
        var board: Dictionary = Factory.make(i)
        expect(Rules.valid_level(board), "level %d has valid board structure" % (i + 1))
        var answer: Array = Factory.reference_solution(i)
        expect(Rules.complete(board, answer), "level %d reference solution is accepted by the rules" % (i + 1))
        expect(not Rules.complete(board, Rules.blank(board)), "level %d does not start solved" % (i + 1))
        expect(not names.has(board["name"]), "level %d name is unique: %s" % [i + 1, board["name"]])
        names[board["name"]] = true
        var fingerprint: String = str(board["size"]) + str(board["endpoints"]) + str(answer)
        expect(not data.has(fingerprint), "level %d is not identical to an earlier level" % (i + 1))
        data[fingerprint] = true
        var key: String = _canonical(board)
        expect(not canonical.has(key), "level %d is not a symmetric or relabelled copy of an earlier level" % (i + 1))
        canonical[key] = true
    expect(canonical.size() == count, "all %d boards are distinct under the 8 symmetries and pair relabelling" % count)
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
