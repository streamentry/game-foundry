extends SceneTree
## No duplicate levels (QA checklist L3). Each fixed level gets a canonical key that is
## the same for all eight square symmetries (4 rotations, with and without a mirror)
## and for swapping the two token values, because 0 and 1 are interchangeable in
## Takuzu. Every one of the 120 keys must be distinct. Digits are not relabelled
## anywhere else: the clue grid is compared exactly, blanks included.
const Factory = preload("res://scripts/puzzle_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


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


## Swaps 0 and 1; blanks (-1) stay blank.
func _swap_tokens(grid: Array) -> Array:
    var out: Array = []
    for row in grid:
        var swapped: Array = []
        for value in row:
            swapped.append(value if int(value) == -1 else 1 - int(value))
        out.append(swapped)
    return out


## Smallest string over the eight symmetries, each with and without the 0/1 swap.
func _canonical(grid: Array) -> String:
    var keys: Array = []
    var current: Array = grid
    for step in range(4):
        for base in [current, _reflect(current)]:
            keys.append(str(base))
            keys.append(str(_swap_tokens(base)))
        current = _rotate(current)
    keys.sort()
    return keys[0]


func _initialize() -> void:
    var watchdog := create_timer(20.0)
    watchdog.timeout.connect(func() -> void:
        push_error("level symmetry watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var keys: Dictionary = {}
    var duplicates: Array[String] = []
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make_level(i)
        expect(not level.is_empty(), "level %d loads" % (i + 1))
        if level.is_empty():
            continue
        var key: String = _canonical(level["givens"])
        if keys.has(key):
            duplicates.append("level %d and level %d" % [int(keys[key]), i + 1])
        else:
            keys[key] = i + 1
    expect(duplicates.is_empty(), "no two levels match under symmetry or 0/1 relabelling; pairs: %s" % ", ".join(duplicates))
    expect(keys.size() == Factory.COUNT, "%d distinct level keys for %d levels" % [keys.size(), Factory.COUNT])

    # The key itself must treat the two token values as one symbol.
    var sample: Array = [[0, -1], [1, 1]]
    expect(_canonical(sample) == _canonical(_swap_tokens(sample)), "swapping 0 and 1 gives the same key")
    expect(_canonical(sample) != _canonical([[0, 0], [1, 1]]), "different clue patterns keep different keys")

    print("level symmetry checks=%d failures=%d distinct=%d" % [checks, failures, keys.size()])
    quit(1 if failures > 0 else 0)
