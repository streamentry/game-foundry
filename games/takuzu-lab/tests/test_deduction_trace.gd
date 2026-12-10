extends SceneTree
## Takuzu deduction trace: every level is finished square by square from the hint
## rules, each step is correct, and the levels that needed the fallback are listed.
const Factory = preload("res://scripts/puzzle_factory.gd")
const Rules = preload("res://scripts/binary_rules.gd")
const Hints = preload("res://scripts/hints.gd")
## Levels solved without the fallback (set to the measured count after the first run).
const NAMED_ONLY_FLOOR: int = 113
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


@warning_ignore("integer_division")
func _run() -> void:
    var boards := 0
    var named_only := 0
    var steps: Dictionary = {}
    var fallback_levels := PackedStringArray()
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make_level(index)
        expect(not level.is_empty(), "level %d loads" % (index + 1))
        if level.is_empty():
            continue
        boards += 1
        var solution: Array = level["solution"]
        var n: int = solution.size()
        var board: Array = level["givens"].duplicate(true)
        var cap: int = n * n
        var iterations := 0
        var used_fallback := false
        var finished := false
        while iterations < cap:
            var hint: Dictionary = Hints.next_hint(board, solution)
            if str(hint["kind"]) == "none":
                finished = true
                break
            iterations += 1
            var level_name: String = "level %d" % (index + 1)
            expect(str(hint["kind"]) != "mistake", "%s: the board never has a mistake" % level_name)
            var rule: String = str(hint.get("rule", ""))
            expect(not rule.is_empty(), "%s: every step names its rule" % level_name)
            var cell: int = int(hint["cells"][0])
            var value: int = int(hint["value"])
            expect(value == int(solution[cell / n][cell % n]),
                "%s: each step matches the solution (%s)" % [level_name, rule])
            steps[rule] = int(steps.get(rule, 0)) + 1
            if rule == "fewest":
                used_fallback = true
            board[cell / n][cell % n] = value
        expect(finished and Rules.is_solved(board) and board == solution,
            "level %d: the hints alone solve it" % (index + 1))
        if used_fallback:
            fallback_levels.append(str(index + 1))
        else:
            named_only += 1

    print("deduction trace: boards=%d named_only=%d fallback_boards=%d steps=%s" % [
        boards, named_only, fallback_levels.size(), str(steps)])
    var listing := "none"
    if not fallback_levels.is_empty():
        listing = ", ".join(fallback_levels)
    print("fallback levels (1-based): %s" % listing)
    expect(named_only >= NAMED_ONLY_FLOOR,
        "named-only levels (%d) fell below the floor (%d)" % [named_only, NAMED_ONLY_FLOOR])
    print("deduction trace checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
