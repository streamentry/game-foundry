extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

## The eight rotations and reflections of a square region map.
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

## Region labels renamed by first appearance, so label order alone cannot hide a copy.
func _relabel(regions: Array) -> String:
    var names: Dictionary = {}
    var parts: Array = []
    for value in regions:
        if not names.has(value):
            names[value] = names.size()
        parts.append(str(names[value]))
    return ",".join(parts)

func _initialize() -> void:
    expect(Factory.COUNT >= 50, "at least 50 levels")
    var titles: Dictionary = {}
    var shapes: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var n: int = int(board["size"])
        expect(n >= 5 and n <= 8, "level %d size is 5 to 8" % index)
        expect(board["regions"].size() == n * n, "level %d has a square board" % index)
        expect(Rules.valid_level(board), "level %d has %d connected regions" % [index, n])
        var stars: Array = Factory.reference_stars(index)
        var entries: Array = Rules.blank(board)
        for id in stars:
            entries[int(id)] = 1
        expect(Rules.complete(board, entries), "level %d reference solution is accepted" % index)
        expect(Rules.count_solutions(board, 2) == 1, "level %d has exactly one solution" % index)
        expect(not titles.has(board["name"]), "level %d name is unique" % index)
        titles[board["name"]] = true
        var duplicate: bool = false
        for t in range(8):
            if shapes.has(_relabel(_transform(board["regions"], n, t))):
                duplicate = true
        expect(not duplicate, "level %d is not a rotation, reflection or relabel of an earlier level" % index)
        shapes[_relabel(board["regions"])] = index
    print("star-atlas levels: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
