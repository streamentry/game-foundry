extends SceneTree
## Forced-deduction tracer: every square it decides matches the reference solution,
## and it never places two black squares side by side. The DEDUCE lines are a
## measurement of how far pure local rules get, not a pass threshold.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Deduce = preload("res://scripts/deduce.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("deduce test watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var fractions: Array = []
    var solved_total: int = 0
    var size_boards: Dictionary = {}
    var size_solved: Dictionary = {}
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var size: int = int(level["size"])
        var solution: Array = Factory.reference_solution(index)
        var blank: Array = Rules.blank(level)
        var result := Deduce.trace(level)
        var entries: Array = result["entries"]

        var sound: bool = true
        for i in range(blank.size()):
            if int(blank[i]) == 0 and int(entries[i]) != 0 and int(entries[i]) != int(solution[i]):
                sound = false
        expect(sound, "level %d: every decided square matches the solution" % (index + 1))
        expect(Rules.no_adjacent_black(entries), "level %d: trace never puts two blacks side by side" % (index + 1))

        var fraction: float = Deduce.decided_fraction(level, entries)
        expect(fraction >= 0.0 and fraction <= 1.0, "level %d: decided fraction is within 0..1" % (index + 1))
        fractions.append(fraction)

        size_boards[size] = int(size_boards.get(size, 0)) + 1
        if result["solved"]:
            solved_total += 1
            size_solved[size] = int(size_solved.get(size, 0)) + 1

    fractions.sort()
    var median: float = float(fractions[fractions.size() / 2])
    var minimum: float = float(fractions[0])
    print("DEDUCE boards=%d fully_solved=%d median_decided=%.2f min_decided=%.2f" % [Factory.COUNT, solved_total, median, minimum])
    for size in [4, 5, 6, 7]:
        print("DEDUCE size=%d boards=%d fully_solved=%d" % [size, int(size_boards.get(size, 0)), int(size_solved.get(size, 0))])
    print("test_deduce: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
