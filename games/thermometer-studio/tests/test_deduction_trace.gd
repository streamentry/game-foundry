extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Deduce = preload("res://scripts/deduce.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _undecided(entries: Array) -> int:
    var count: int = 0
    for value in entries:
        if int(value) == -1:
            count += 1
    return count

func _initialize() -> void:
    for i in range(Factory.COUNT):
        var result: Dictionary = Deduce.trace(Factory.make(i))
        var reference: Array = Factory.reference_solution(i)
        expect(result["solved"], "board %d deduction trace solves (undecided tubes: %d)" % [i + 1, _undecided(result["entries"])])
        expect(result["entries"] == reference, "board %d deduction entries match reference" % (i + 1))
        var violations: int = 0
        for step in result["steps"]:
            if int(step["removed"]) == int(reference[int(step["tube"])]):
                violations += 1
        expect(violations == 0, "board %d trace never rules out the reference value" % (i + 1))

    var first: Dictionary = Deduce.trace(Factory.make(0))
    var second: Dictionary = Deduce.trace(Factory.make(0))
    expect(first["steps"] == second["steps"], "trace of board 1 is deterministic")

    var first_steps: Array = first["steps"]
    expect(not first_steps.is_empty(), "board 1 has at least one deduction step")
    var reason_text: String = Deduce.reason(first_steps[0]) if not first_steps.is_empty() else ""
    expect(reason_text != "" and reason_text.contains("thermometer"), "reason text names the thermometer")

    var zero_board: int = -1
    var zero_row: int = -1
    for i in range(Factory.COUNT):
        var rows: Array = Factory.make(i)["rows"]
        if rows.has(0):
            zero_board = i
            zero_row = rows.find(0)
            break
    expect(zero_board >= 0, "fixture set includes a zero row total")
    if zero_board >= 0:
        var found: bool = false
        for step in Deduce.trace(Factory.make(zero_board))["steps"]:
            if step["kind"] == "row" and int(step["index"]) == zero_row:
                found = true
        expect(found, "board %d zero row %d rules out liquid through a row step" % [zero_board + 1, zero_row + 1])

    print("Deduction trace: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
