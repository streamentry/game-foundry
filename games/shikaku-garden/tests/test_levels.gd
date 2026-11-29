extends SceneTree
## Level set checks: count, playability of every reference solution, unique names,
## and no two boards identical under rotation or reflection.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + description)


func _canonical(n: int, clues: Array) -> String:
    var maps: Array = [
        func(r: int, c: int) -> Vector2i: return Vector2i(r, c),
        func(r: int, c: int) -> Vector2i: return Vector2i(c, n - 1 - r),
        func(r: int, c: int) -> Vector2i: return Vector2i(n - 1 - r, n - 1 - c),
        func(r: int, c: int) -> Vector2i: return Vector2i(n - 1 - c, r),
        func(r: int, c: int) -> Vector2i: return Vector2i(r, n - 1 - c),
        func(r: int, c: int) -> Vector2i: return Vector2i(n - 1 - r, c),
        func(r: int, c: int) -> Vector2i: return Vector2i(c, r),
        func(r: int, c: int) -> Vector2i: return Vector2i(n - 1 - c, n - 1 - r),
    ]
    var best: String = ""
    for map in maps:
        var parts: Array = []
        for clue in clues:
            var p: Vector2i = map.call(int(clue[0]), int(clue[1]))
            parts.append("%d,%d,%d" % [p.x, p.y, int(clue[2])])
        parts.sort()
        var key: String = str(n) + "|" + ";".join(parts)
        if best.is_empty() or key < best:
            best = key
    return best


func _initialize() -> void:
    expect(Factory.COUNT >= 50, "at least 50 levels, got %d" % Factory.COUNT)
    var names: Dictionary = {}
    var shapes: Dictionary = {}
    for i in range(Factory.COUNT):
        var puzzle: Dictionary = Factory.make(i)
        expect(puzzle["size"] >= 4 and puzzle["size"] <= 7, "level %d side within 4..7" % (i + 1))
        expect(not names.has(puzzle["name"]), "level %d name unique" % (i + 1))
        names[puzzle["name"]] = true
        var placed: Array = []
        for rect in Factory.solution(i):
            expect(Rules.place(puzzle, placed, rect)["ok"], "level %d reference rectangle legal" % (i + 1))
        expect(Rules.complete(puzzle, placed), "level %d reference solution completes the board" % (i + 1))
        var key: String = _canonical(int(puzzle["size"]), puzzle["clues"])
        expect(not shapes.has(key), "level %d is not a rotated or reflected copy of an earlier level" % (i + 1))
        shapes[key] = true
    print("Shikaku levels: checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
