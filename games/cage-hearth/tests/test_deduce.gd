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

func _initialize() -> void:
    var started: int = Time.get_ticks_msec()
    var known_rules: Array = ["single", "hidden row", "hidden column"]
    var solved_count: int = 0
    var stalled: Array = []
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        var reference: Array = Factory.reference_solution(i)
        var result: Dictionary = Deduce.trace(board)
        var steps: Array = result["steps"]
        for step in steps:
            var cell: int = int(step["cell"])
            expect(int(step["value"]) == int(reference[cell]), "board %d deduction at cell %d matches the reference digit" % [i + 1, cell])
            expect(known_rules.has(str(step["rule"])), "board %d deduction rule is a known name" % (i + 1))
        if result["solved"]:
            solved_count += 1
            expect(steps.size() == 16, "board %d solved board has 16 steps" % (i + 1))
            expect(result["grid"] == reference, "board %d deduced grid equals reference" % (i + 1))
        else:
            stalled.append(i + 1)
    var first_steps: Array = Deduce.trace(Factory.make(0))["steps"]
    var first_ref: Array = Factory.reference_solution(0)
    expect(not first_steps.is_empty(), "board 1 yields at least one deduction")
    if not first_steps.is_empty():
        var first_cell: int = int(first_steps[0]["cell"])
        expect(int(first_steps[0]["value"]) == int(first_ref[first_cell]), "board 1 first deduction equals reference digit")
    # Regression floor (run 20261130-2003): 120 of 130 boards solve with singles and
    # cage checks alone. The other ten need a stronger technique (see DESIGN.md).
    expect(solved_count >= 120, "at least 120 boards solve by deduction (got %d)" % solved_count)
    var elapsed: int = Time.get_ticks_msec() - started
    print("cage-hearth deduce: %d checks, %d failures, %d of %d boards solved by deduction" % [checks, failures, solved_count, Factory.COUNT])
    print("stalled: %s" % str(stalled))
    print("deduce elapsed: %d ms" % elapsed)
    quit(0 if failures == 0 else 1)
