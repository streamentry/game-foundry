extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

## Canonical key of a board under the 8 grid symmetries (4 rotations, with and
## without reflection). Two boards with the same key are the same puzzle.
func _canonical(level: Dictionary) -> String:
    var n: int = int(level["size"])
    var mask: Array = level["mask"]
    var best: String = ""
    for transform in range(8):
        var swap: bool = (transform & 1) != 0
        var flip_r: bool = (transform & 2) != 0
        var flip_c: bool = (transform & 4) != 0
        var blacks: Array = []
        for r in range(n):
            for c in range(n):
                if mask[r][c] == "#":
                    var cell: int = _map_cell(r, c, n, swap, flip_r, flip_c)
                    blacks.append(cell)
        blacks.sort()
        var runs: Array = []
        for run in level["runs"]:
            var cells: Array = []
            for index in run["cells"]:
                var r2: int = int(index) / n
                var c2: int = int(index) % n
                cells.append(_map_cell(r2, c2, n, swap, flip_r, flip_c))
            cells.sort()
            runs.append("%d:%s" % [int(run["target"]), str(cells)])
        runs.sort()
        var key: String = "%s|%s" % [str(blacks), str(runs)]
        if best == "" or key < best:
            best = key
    return best

func _map_cell(r: int, c: int, n: int, swap: bool, flip_r: bool, flip_c: bool) -> int:
    if flip_r:
        r = n - 1 - r
    if flip_c:
        c = n - 1 - c
    if swap:
        var t: int = r
        r = c
        c = t
    return r * n + c

func _initialize() -> void:
    expect(Factory.COUNT >= 50, "at least 50 levels (found %d)" % Factory.COUNT)
    expect(Factory.COUNT == 120, "exactly 120 levels (found %d)" % Factory.COUNT)
    expect(Factory.FIXTURES.size() == Factory.COUNT, "fixture list matches COUNT")
    var names: Dictionary = {}
    var exact: Dictionary = {}
    var symmetric: Dictionary = {}
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var size: int = int(level["size"])
        expect(size >= 5 and size <= 7, "level %d uses a 5x5 to 7x7 board" % i)
        expect(level["runs"].size() > 0, "level %d has runs" % i)
        expect(Rules.valid_level(level), "level %d has well-defined runs" % i)
        var answer: Array = Rules.empty_entries(level)
        for record in Factory.reference_answer(i):
            answer[int(record[0]) * size + int(record[1])] = int(record[2])
        expect(Rules.complete(level, answer), "level %d reference solution is accepted as solved" % i)
        var name: String = str(level["name"])
        expect(not names.has(name), "level %d name is unique (%s)" % [i, name])
        names[name] = true
        var fingerprint: String = str(level["mask"]) + str(level["runs"])
        expect(not exact.has(fingerprint), "level %d data is not identical to another level" % i)
        exact[fingerprint] = true
        var key: String = _canonical(level)
        expect(not symmetric.has(key),
            "level %d is not a rotated or reflected copy of level %d" % [i + 1, int(symmetric.get(key, -1)) + 1])
        symmetric[key] = i
    print("Kakuro levels: %d levels, %d checks, %d failures" % [Factory.COUNT, checks, failures])
    quit(0 if failures == 0 else 1)
