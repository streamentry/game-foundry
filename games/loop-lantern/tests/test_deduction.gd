extends SceneTree
## Deduction soundness: every decided side must match the reference solution on
## all 100 boards, and every recorded step must match it too. Only board 1 is
## required to solve completely; the others are reported, not asserted.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Deduce = preload("res://scripts/deduce.gd")

var count: int = 0
var errors: int = 0

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

func _steps_match(steps: Array, reference: Array) -> bool:
    for step in steps:
        var member: bool = reference.has(int(step["edge"]))
        if member != (int(step["value"]) == Deduce.ON):
            return false
    return true

func _initialize() -> void:
    var solved_total: int = 0
    var solved_by_size: Dictionary = {}
    var total_by_size: Dictionary = {}
    var first_solved: bool = false
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var size: int = Rules.size_of(board)
        var reference: Array = Factory.reference_edges(index)
        var result: Dictionary = Deduce.solve(board)
        var solved: bool = bool(result["solved"])
        var steps: Array = result["steps"]
        expect(Deduce.agrees(board, result["edges"], reference), "board %d deduction agrees with solution" % index)
        expect(_steps_match(steps, reference), "board %d every step matches solution" % index)
        total_by_size[size] = int(total_by_size.get(size, 0)) + 1
        if solved:
            solved_total += 1
            solved_by_size[size] = int(solved_by_size.get(size, 0)) + 1
        if index == 0:
            first_solved = solved
        var label: String = "true" if solved else "false"
        print("deduction board=%d size=%d solved=%s steps=%d" % [index + 1, size, label, steps.size()])
    expect(first_solved, "board 1 fully solved by deduction")
    print("deduction summary solved=%d/%d size3=%d/%d size4=%d/%d size5=%d/%d size6=%d/%d size7=%d/%d" % [
        solved_total, Factory.COUNT,
        int(solved_by_size.get(3, 0)), int(total_by_size.get(3, 0)),
        int(solved_by_size.get(4, 0)), int(total_by_size.get(4, 0)),
        int(solved_by_size.get(5, 0)), int(total_by_size.get(5, 0)),
        int(solved_by_size.get(6, 0)), int(total_by_size.get(6, 0)),
        int(solved_by_size.get(7, 0)), int(total_by_size.get(7, 0)),
    ])
    print("deduction checks=%d failures=%d" % [count, errors])
    quit(1 if errors > 0 else 0)
