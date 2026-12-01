extends SceneTree
## No duplicate levels (QA checklist L3). A level is its island positions and
## numbers on the 5 x 5 grid. Two levels are the same if one maps onto the other by
## one of the 8 grid symmetries (4 rotations, and reflections). Island letters are
## only labels, so the order of the islands does not matter. Numbers are NOT
## interchangeable: a 3 and a 4 are never swapped.
const Factory = preload("res://scripts/level_factory.gd")
const SIZE: int = 5
var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)


func _initialize() -> void:
    expect(Factory.COUNT == 180, "the catalogue has 180 boards (got %d)" % Factory.COUNT)
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(board["nodes"], board["clues"])
        if keys.has(key):
            expect(false, "board %d (%s) duplicates board %d (%s)" % [
                index + 1, board["name"], int(keys[key]) + 1, Factory.make(int(keys[key]))["name"]])
        keys[key] = index

    # Sanity checks on the key itself, so a passing run means something.
    var sample: Dictionary = Factory.make(0)
    var base: String = _canonical(sample["nodes"], sample["clues"])
    var rotated: Array = []
    var mirrored: Array = []
    for node in sample["nodes"]:
        rotated.append([SIZE - 1 - int(node[1]), int(node[0])])
        mirrored.append([int(node[0]), SIZE - 1 - int(node[1])])
    expect(_canonical(rotated, sample["clues"]) == base, "a rotated board has the same key")
    expect(_canonical(mirrored, sample["clues"]) == base, "a mirrored board has the same key")
    var swapped: Array = sample["clues"].duplicate()
    swapped[0] = (int(swapped[0]) % 8) + 1
    expect(_canonical(sample["nodes"], swapped) != base, "changing one number changes the key")
    var reordered_nodes: Array = sample["nodes"].duplicate()
    var reordered_clues: Array = sample["clues"].duplicate()
    reordered_nodes.reverse()
    reordered_clues.reverse()
    expect(_canonical(reordered_nodes, reordered_clues) == base, "island letters do not change the key")

    print("Bridge Isles level symmetry: %d checks, %d failures, %d distinct keys" % [count, errors, keys.size()])
    quit(0 if errors == 0 else 1)


## The smallest sorted (row, col, number) list over the 8 symmetries of the grid.
func _canonical(nodes: Array, clues: Array) -> String:
    var best: String = ""
    for transform in range(8):
        var points: Array = []
        for i in range(nodes.size()):
            var row: int = int(nodes[i][0])
            var col: int = int(nodes[i][1])
            if transform >= 4:
                var t: int = row
                row = col
                col = t
            for turn in range(transform % 4):
                var r: int = row
                row = col
                col = SIZE - 1 - r
            points.append("%d,%d,%d" % [row, col, int(clues[i])])
        points.sort()
        var text: String = ";".join(points)
        if best == "" or text < best:
            best = text
    return best
