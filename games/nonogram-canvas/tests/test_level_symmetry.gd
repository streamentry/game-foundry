extends SceneTree
## No duplicate levels (QA checklist L3). Each board's solution picture is reduced to
## one key under the eight rotations and reflections of the square. Filled and empty
## are not interchangeable, so an inverted picture is a different level. The test
## lists every duplicate pair and expects every key to be distinct (one per board).
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _grid(mask: Array, n: int) -> Array:
    var out: Array = []
    for r in range(n):
        out.append(mask.slice(r * n, (r + 1) * n))
    return out


func _rotate(g: Array, n: int) -> Array:
    var out: Array = []
    for r in range(n):
        var row: Array = []
        for c in range(n):
            row.append(g[n - 1 - c][r])
        out.append(row)
    return out


func _reflect(g: Array, n: int) -> Array:
    var out: Array = []
    for r in range(n):
        out.append(g[r].duplicate())
        out[r].reverse()
    return out


## The smallest text over the eight symmetries of the picture.
func _key(mask: Array, n: int) -> String:
    var g := _grid(mask, n)
    var best := ""
    for turn in range(4):
        for form in [g, _reflect(g, n)]:
            var text := str(form)
            if best == "" or text < best:
                best = text
        g = _rotate(g, n)
    return best


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var first_index: Dictionary = {}
    var duplicates: Array[String] = []
    for index in range(Factory.COUNT):
        var board := Factory.make(index)
        var key := _key(Factory.reference_solution(index), int(board["size"]))
        if first_index.has(key):
            duplicates.append("level %d = level %d" % [int(first_index[key]) + 1, index + 1])
        else:
            first_index[key] = index
    expect(duplicates.is_empty(), "no two levels share a picture under the 8 symmetries: %s" % ", ".join(duplicates))
    expect(first_index.size() == Factory.COUNT, "all %d keys are distinct (%d)" % [Factory.COUNT, first_index.size()])
    print("level symmetry: %d levels, %d distinct pictures, %d duplicate pairs" % [
        Factory.COUNT, first_index.size(), duplicates.size()])
    quit(1 if failures > 0 else 0)
