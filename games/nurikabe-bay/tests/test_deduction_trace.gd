extends SceneTree
## Named deductions alone: every shipped board is finished by _forced() without the
## fallback nudge. Each deduction must agree with the board's reference solution, and
## must only ever settle a blank square.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const RULE_8_MARK := "cut the sea in two"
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
        push_error("deduction trace watchdog")
        quit(1))
    call_deferred("_run")


func _run() -> void:
    var solved := 0
    var rule_8 := 0
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var n: int = int(level["size"])
        var solution := Factory.reference_solution(index)
        var entries := Rules.blank(level)
        var ok := true
        while true:
            var open := 0
            for value in entries:
                if int(value) == 0:
                    open += 1
            if open == 0:
                break
            var found := Hints._forced(level, entries, n, Hints._islands(level, entries, n))
            if found.is_empty():
                break
            var cell: int = int(found["cell"])
            var value: int = int(found["value"])
            var text := str(found["text"])
            expect(int(entries[cell]) == 0, "bay %d: a deduction settles a blank square (cell %d)" % [index + 1, cell])
            expect(value == int(solution[cell]), "bay %d: deduction at cell %d agrees with the solution" % [index + 1, cell])
            expect(not text.is_empty(), "bay %d: deduction at cell %d has text" % [index + 1, cell])
            if text.contains(RULE_8_MARK):
                rule_8 += 1
            if int(entries[cell]) != 0 or value != int(solution[cell]):
                ok = false
                break
            entries[cell] = value
        var finished := Rules.complete(level, entries)
        if finished:
            solved += 1
        expect(ok and finished, "bay %d: named deductions alone solve it" % (index + 1))
    print("TRACE solved=%d of %d" % [solved, Factory.COUNT])
    print("TRACE rule8=%d deductions" % rule_8)
    print("deduction trace checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
