extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _same_ints(a: Array, b: Array) -> bool:
    if a.size() != b.size():
        return false
    for i in range(a.size()):
        if int(a[i]) != int(b[i]):
            return false
    return true

func _initialize() -> void:
    var deduced_fully: int = 0
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var label: String = "board %d" % (i + 1)
        var answer: Array = Factory.reference_solution(i)
        expect(Solver.count_solutions(level, 2) == 1, "%s has exactly one solution" % label)
        expect(_same_ints(Solver.first_solution(level), answer), "%s first solution matches reference" % label)
        var result: Dictionary = Solver.deduce(level)
        for step in result["trace"]:
            var cell: int = int(step["cell"])
            expect(int(step["value"]) == int(answer[cell]), "%s %s deduction at cell %d matches reference" % [label, step["why"], cell])
        if bool(result["complete"]):
            deduced_fully += 1
            expect(Rules.complete(level, result["entries"]), "%s fully deduced entries are accepted by the rules" % label)
    var open_level: Dictionary = Factory.make(0)
    open_level["givens"] = []
    var open_count: int = Solver.count_solutions(open_level, 2)
    expect(open_count >= 1 and open_count <= 2, "givens-free board 1 counts 1..2 under cap 2 (found %d)" % open_count)
    expect(Solver.count_solutions(open_level, 1) == 1, "cap 1 stops counting after the first solution")
    print("Solver: checks=%d failures=%d deduced_fully=%d/%d" % [checks, failures, deduced_fully, Factory.COUNT])
    quit(0 if failures == 0 else 1)
