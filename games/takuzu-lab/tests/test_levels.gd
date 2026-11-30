extends SceneTree
## Fixed-level checks: count, per-level rules and exact uniqueness (game solver),
## unique names, no symmetry duplicates, out-of-range rejection, and level save/restore.

const Rules = preload("res://scripts/binary_rules.gd")
const Factory = preload("res://scripts/puzzle_factory.gd")
const LevelData = preload("res://scripts/level_data.gd")
const Store = preload("res://scripts/progress_store.gd")

var checks: int = 0
var failures: int = 0


func _expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _rotate(grid: Array) -> Array:
    var n: int = grid.size()
    var out: Array = []
    for r in range(n):
        var row: Array = []
        for c in range(n):
            row.append(grid[n - 1 - c][r])
        out.append(row)
    return out


func _reflect(grid: Array) -> Array:
    var out: Array = []
    for row in grid:
        var reversed_row: Array = row.duplicate()
        reversed_row.reverse()
        out.append(reversed_row)
    return out


## Smallest string over the eight square symmetries, so symmetric copies collide.
func _canonical(grid: Array) -> String:
    var keys: Array = []
    var current: Array = grid
    for step in range(4):
        keys.append(str(current))
        keys.append(str(_reflect(current)))
        current = _rotate(current)
    keys.sort()
    return keys[0]


func _initialize() -> void:
    _expect(Factory.COUNT >= 50, "at least 50 levels")
    _expect(Factory.COUNT == 120, "level count is 120")
    _expect(LevelData.LEVELS.size() == Factory.COUNT, "data table matches COUNT")

    var names: Dictionary = {}
    var keys: Dictionary = {}
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make_level(i)
        _expect(not level.is_empty(), "level %d loads" % (i + 1))
        if level.is_empty():
            continue
        var size: int = int(level["size"])
        var givens: Array = level["givens"]
        var solution: Array = level["solution"]
        _expect(int(level["level"]) == i + 1, "level %d numbered" % (i + 1))
        _expect(Factory.SUPPORTED_SIZES.has(size), "level %d uses a supported size" % (i + 1))
        _expect(Rules.is_solved(solution), "level %d reference solution accepted" % (i + 1))
        _expect(Rules.is_valid(givens), "level %d clues are rule-valid" % (i + 1))
        _expect(Factory.count_solutions(givens, 2) == 1, "level %d has exactly one solution" % (i + 1))

        var given_total: int = 0
        for r in range(size):
            for c in range(size):
                if givens[r][c] != -1:
                    given_total += 1
                    _expect(givens[r][c] == solution[r][c], "level %d clue matches solution" % (i + 1))
        _expect(given_total == int(level["given_count"]), "level %d clue count accurate" % (i + 1))

        var name: String = str(level["name"])
        _expect(not name.is_empty(), "level %d has a name" % (i + 1))
        _expect(not names.has(name), "level %d name is unique" % (i + 1))
        names[name] = true

        var key: String = _canonical(givens)
        _expect(not keys.has(key), "level %d is not a symmetric copy of level %d" % [i + 1, int(keys.get(key, 0))])
        keys[key] = i + 1

    _expect(Factory.make_level(-1).is_empty(), "negative index rejected")
    _expect(Factory.make_level(Factory.COUNT).is_empty(), "index past the end rejected")

    var path: String = "user://_takuzu_levels_test.json"
    var level_twenty: Dictionary = Factory.make_level(20)
    var board: Array = level_twenty["givens"].duplicate(true)
    _expect(Store.write("level", "", level_twenty, board, path), "level progress saved")
    var restored: Dictionary = Store.restore(path)
    _expect(not restored.is_empty(), "level progress restored")
    if not restored.is_empty():
        _expect(restored["mode"] == "level", "restored mode is level")
        _expect(int(restored["puzzle"]["level"]) == 21, "restored level number preserved")
        _expect(restored["board"] == board, "restored cells preserved")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

    if failures == 0:
        print("PASS: checks=%d failures=%d (120 fixed levels)" % [checks, failures])
        quit(0)
    else:
        print("FAIL: checks=%d failures=%d" % [checks, failures])
        quit(1)
