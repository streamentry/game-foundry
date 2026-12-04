extends SceneTree
## Pipe Garden records: par is deterministic and matches the fewest forward presses,
## best turns only improve, invalid saved data is dropped, and the result lines are exact.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Records = preload("res://scripts/records.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog: SceneTreeTimer = create_timer(60.0)
    watchdog.timeout.connect(_watchdog)
    call_deferred("_run")


func _watchdog() -> void:
    push_error("records test watchdog")
    quit(1)


## Presses needed when each tile is only ever turned forward until it matches the route.
func _forward_presses(index: int) -> int:
    var board: Dictionary = Factory.make(index)
    var solution: Array = Factory.reference_solution(index)
    var types: Array = board["types"]
    var initial: Array = board["initial"]
    var total: int = 0
    for i in range(types.size()):
        var steps: int = Rules.orientation_count(str(types[i]))
        var value: int = int(initial[i])
        var target: int = int(solution[i])
        var guard: int = 0
        while value != target and guard <= steps:
            value = (value % steps) + 1
            total += 1
            guard += 1
        expect(value == target, "board %d: tile %d reaches its route" % [index + 1, i])
    return total


func _write_raw(text: String) -> void:
    var file := FileAccess.open(Records.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _run() -> void:
    Records.clear_all()

    # Par: non-negative, deterministic, and equal to the forward presses for the first boards.
    for index in range(Factory.COUNT):
        var first: int = Records.par(index)
        expect(first >= 0, "board %d: par is not negative" % (index + 1))
        expect(first == Records.par(index), "board %d: par is deterministic" % (index + 1))
    for index in range(10):
        expect(Records.par(index) == _forward_presses(index),
            "board %d: par equals the minimal presses" % (index + 1))

    # Best and record.
    expect(Records.best("1") == 0, "no best before anything is recorded")
    expect(Records.record("1", 14), "first turn count becomes the best")
    expect(not Records.record("1", 16), "a worse count does not replace the best")
    expect(Records.best("1") == 14, "best stays at 14")
    expect(Records.record("1", 12), "a better count replaces the best")
    expect(Records.best("1") == 12, "best is now 12")
    expect(not Records.record("1", 0), "zero turns is never recorded")

    # Invalid saved data: only string keys with whole turns 1..9999 survive.
    _write_raw('{"best":{"1":"x","2":-3,"3":5}}')
    expect(Records.load_best() == {"3": 5}, "invalid saved entries are dropped")

    # Result lines.
    expect(Records.solved_line(12, 12) == "Solved in 12 turns, the neatest route.",
        "solved line at par")
    expect(Records.solved_line(11, 12) == "Solved in 11 turns, the neatest route.",
        "solved line under par")
    expect(Records.solved_line(14, 12) == "Solved in 14 turns. The neatest route takes 12.",
        "solved line over par")
    expect(Records.best_line(0) == "", "no best line without a best")
    expect(Records.best_line(14) == "Your best here: 14 turns.", "best line with a best")

    Records.clear_all()
    expect(not FileAccess.file_exists(Records.FILE_PATH), "clear_all removes the records file")
    print("records checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
