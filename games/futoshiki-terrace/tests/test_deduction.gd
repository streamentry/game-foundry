extends SceneTree
## Futoshiki Terrace deduction: every board can be finished by forced, human-style
## placements (no guessing); each step agrees with the reference answer; a solved board
## has no step left. Boards that need a trial step (one hypothesis followed only by
## forced steps until the board runs out of numbers) are listed by number.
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
    var totals: Dictionary = {"only_digit": 0, "only_place_row": 0, "only_place_column": 0, "trial": 0}
    var boards_using: Dictionary = {"only_digit": 0, "only_place_row": 0, "only_place_column": 0, "trial": 0}
    var trial_boards: PackedStringArray = []
    var solved_boards: int = 0
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var solution: Array = Factory.reference_answer(index)
        var result: Dictionary = Deduce.trace(level)
        var label: String = "board %d" % (index + 1)
        expect(result["solved"], label + " is solved by deduction alone")
        var entries: Array = result["entries"]
        var matches: bool = entries.size() == 16
        for i in range(entries.size()):
            if int(entries[i]) != int(solution[i]):
                matches = false
        expect(matches, label + " final entries equal the reference answer")
        for step in result["steps"]:
            expect(int(step["value"]) == int(solution[int(step["cell"])]),
                label + " step %s at cell %d agrees with the reference" % [step["technique"], int(step["cell"])])
        expect(Deduce.next_step(level, entries).is_empty(), label + " solved board has no step left")
        if result["solved"]:
            solved_boards += 1
        var counts: Dictionary = result["counts"]
        for technique in counts:
            totals[technique] = int(totals[technique]) + int(counts[technique])
            if int(counts[technique]) > 0:
                boards_using[technique] = int(boards_using[technique]) + 1
                if technique == "trial":
                    trial_boards.append(str(index + 1))
    # Pure: a solved board has nothing left to deduce.
    var level0: Dictionary = Factory.make(0)
    expect(Deduce.next_step(level0, Factory.reference_answer(0)).is_empty(), "reference board gives no deduction")
    print("futoshiki-terrace deduction: %d/%d boards solved by deduction; only_digit=%d (boards %d), only_place_row=%d (boards %d), only_place_column=%d (boards %d)" % [
        solved_boards, Factory.COUNT,
        int(totals["only_digit"]), int(boards_using["only_digit"]),
        int(totals["only_place_row"]), int(boards_using["only_place_row"]),
        int(totals["only_place_column"]), int(boards_using["only_place_column"])])
    print("trial steps=%d on boards: %s" % [int(totals["trial"]), ", ".join(trial_boards)])
    print("deduction checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
