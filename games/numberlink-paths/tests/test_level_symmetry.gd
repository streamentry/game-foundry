extends SceneTree
## No duplicate boards (QA checklist L3). A board is its endpoint pairs. Two boards are the
## same puzzle when one becomes the other under one of the 8 square symmetries (4 rotations,
## 4 reflections) and any relabelling of pen numbers. Pen numbers are interchangeable, so each
## transformed board is relabelled by order of first appearance (reading order) before its key
## is built; the smallest key over the 8 symmetries is the board's canonical key.
## All 110 keys must be distinct. Any duplicate pair is printed, and the levels are not changed.
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## Cell index after one of the 8 symmetries of an n x n grid.
## Bit 4 swaps rows and columns; bit 1 mirrors columns; bit 2 mirrors rows.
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


## Key of one transformed board: the cell labels in reading order, with each pen number
## replaced by its rank of first appearance, so pen numbers never change the key.
func _key_for(n: int, endpoints: Array, transform: int) -> String:
    var labels: Dictionary = {}
    for pair in endpoints:
        labels[_cell_map(n, transform, int(pair[0]))] = int(pair[1])
    var rank: Dictionary = {}
    var out: PackedStringArray = []
    for p in range(n * n):
        if not labels.has(p):
            out.append(".")
            continue
        var pen: int = int(labels[p])
        if not rank.has(pen):
            rank[pen] = rank.size() + 1
        out.append(str(rank[pen]))
    return "".join(out)


func _canonical(board: Dictionary) -> String:
    var n: int = int(board["size"])
    var best: String = ""
    for transform in range(8):
        var key: String = _key_for(n, board["endpoints"], transform)
        if best == "" or key < best:
            best = key
    return "%d:%s" % [n, best]


func _initialize() -> void:
    var count: int = Factory.COUNT
    var seen: Dictionary = {}
    var duplicates: PackedStringArray = []
    for i in range(count):
        var board: Dictionary = Factory.make(i)
        var key: String = _canonical(board)
        if seen.has(key):
            duplicates.append("level %d (%s) = level %d (%s)" % [
                i + 1, board["name"], int(seen[key]) + 1, Factory.make(int(seen[key]))["name"]])
        else:
            seen[key] = i
    for line in duplicates:
        print("DUPLICATE: " + line)
    expect(count == 110, "target is 110 levels, got %d" % count)
    expect(duplicates.is_empty(), "no board repeats under symmetry and pen relabelling (%d repeats)" % duplicates.size())
    expect(seen.size() == count, "all %d boards have distinct canonical keys (got %d)" % [count, seen.size()])
    print("Level symmetry: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
