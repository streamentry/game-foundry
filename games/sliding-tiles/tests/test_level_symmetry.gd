extends SceneTree
## No duplicate levels (QA checklist L3). A level is its start arrangement plus the
## goal it is solved toward. Tile numbers are not interchangeable, so no relabelling
## is applied. A board symmetry (rotation or reflection) moves the start and the goal
## together, so two levels count as the same puzzle only when one is a symmetric copy
## of the other with the goal carried along. The goal 1-8 with the gap in the bottom
## right corner is fixed by the identity only, which the test also checks.
## Expect all 180 starts to be distinct and all 180 canonical keys to be distinct.
const Factory = preload("res://scripts/level_factory.gd")
const GOAL: Array = [1, 2, 3, 4, 5, 6, 7, 8, 0]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(20.0)
    watchdog.timeout.connect(func() -> void:
        push_error("level symmetry watchdog")
        quit(1))
    call_deferred("_run")


## Where position p of the 3x3 board goes under symmetry k (0-3 rotations, 4-7 mirror then rotate).
func _map(k: int, p: int) -> int:
    var r: int = p / 3
    var c: int = p % 3
    if k >= 4:
        var swap: int = r
        r = c
        c = swap
    for turn in range(k % 4):
        var next_r: int = c
        var next_c: int = 2 - r
        r = next_r
        c = next_c
    return r * 3 + c


func _transform(k: int, board: Array) -> Array:
    var out: Array = []
    out.resize(9)
    for p in range(9):
        out[_map(k, p)] = board[p]
    return out


## Smallest key over all eight symmetries of (start, goal) together.
func _canonical(start: Array, goal: Array) -> String:
    var best: String = ""
    for k in range(8):
        var key: String = str(_transform(k, start)) + " | " + str(_transform(k, goal))
        if best == "" or key < best:
            best = key
    return best


func _run() -> void:
    var starts: Dictionary = {}
    var keys: Dictionary = {}
    var exact_pairs: Array[String] = []
    var canonical_pairs: Array[String] = []
    var count: int = Factory.COUNT
    expect(count == 180, "there are 180 levels (found %d)" % count)

    for index in range(count):
        var start: Array = Factory.make(index)["initial"]
        var exact_key: String = str(start)
        if starts.has(exact_key):
            exact_pairs.append("%d and %d" % [int(starts[exact_key]) + 1, index + 1])
        else:
            starts[exact_key] = index
        var key: String = _canonical(start, GOAL)
        if keys.has(key):
            canonical_pairs.append("%d and %d" % [int(keys[key]) + 1, index + 1])
        else:
            keys[key] = index

    var fixed: int = 0
    for k in range(8):
        if _transform(k, GOAL) == GOAL:
            fixed += 1
    expect(fixed == 1, "only the identity symmetry fixes the goal (found %d)" % fixed)
    expect(starts.size() == count, "all %d start arrangements are distinct; pairs: %s" % [count, ", ".join(exact_pairs)])
    expect(keys.size() == count, "all %d canonical keys are distinct; pairs: %s" % [count, ", ".join(canonical_pairs)])

    print("Level symmetry: %d levels, %d distinct starts, %d distinct canonical keys, goal fixed by %d symmetry" %
        [count, starts.size(), keys.size(), fixed])
    print("Level symmetry: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
